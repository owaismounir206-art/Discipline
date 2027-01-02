// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui';

import 'skeleton.dart';

// I movimenti della scheda Ali visti di lato, calcolati istante per istante:
// i punti d'appoggio sono fissi e il resto del corpo si ricava da lì, con le
// ossa sempre della stessa lunghezza. Quelli con profondità (boxe, rotazioni,
// braccia a Y/T/W) sono in motions_ali_3d.dart.
//
// Convenzioni di motions.dart: la figurina guarda a destra, angoli in gradi
// (0 = destra, 90 = giù). Il pavimento è a y = 0 e il tratto è spesso 0.045:
// un arto appoggiato ha il centro a mezzo tratto da terra.

/// Centro di un arto, di una mano e del busto appoggiati a terra.
const groundLimb = -0.0225;
const groundHand = -0.028;
const groundTorso = -0.033;

/// Caviglia con il piede piatto a terra.
const groundAnkle = -0.032;

/// Caviglia con il ginocchio a terra in x = 0 e lo stinco steso all'indietro.
final kneelingAnkle = Offset(
  -math.sqrt(Bones.shin * Bones.shin - 0.0055 * 0.0055),
  groundLimb - 0.0055,
);

const _thigh = Bones.thigh;
const _shin = Bones.shin;
const _leg = _thigh + _shin - 0.0001;
const _spine = Bones.spineLow + Bones.spineHigh;
const _arm = Bones.upperArm + Bones.forearm - 0.0002;
const _foot = Bones.foot;

double _rad(double d) => d * math.pi / 180;
double _sin(double d) => math.sin(_rad(d));
double _cos(double d) => math.cos(_rad(d));
double _mix(double a, double b, double t) => a + (b - a) * t;

// ---- Tempo -----------------------------------------------------------------

/// Parte e arriva dolcemente (accelerazione nulla agli estremi).
double ease(double u) {
  final x = u.clamp(0.0, 1.0);
  return x * x * x * (x * (x * 6 - 15) + 10);
}

/// Una ripetizione: va da 0 a 1 tra [a] e [b], si ferma, torna tra [c] e [d].
double rep(double t, double a, double b, double c, double d) =>
    t < (b + c) / 2 ? ease((t - a) / (b - a)) : 1 - ease((t - c) / (d - c));

// ---- Geometria -------------------------------------------------------------

/// Trova x tra [lo] e [hi] con f(x) = 0 (f cambia segno una volta sola).
double solveFor(double lo, double hi, double Function(double) f) {
  var a = lo;
  var b = hi;
  final up = f(b) > f(a);
  for (var i = 0; i < 50; i++) {
    final m = (a + b) / 2;
    if ((f(m) > 0) == up) {
      b = m;
    } else {
      a = m;
    }
  }
  return (a + b) / 2;
}

/// Incontro di due cerchi: il punto più in alto sullo schermo.
Offset _apex(Offset a, double ra, Offset b, double rb) {
  final d = math.min((b - a).distance, ra + rb - 1e-6);
  final x = (ra * ra - rb * rb + d * d) / (2 * d);
  final h = math.sqrt(math.max(0, ra * ra - x * x));
  final u = (b - a) / (b - a).distance;
  final m = a + u * x;
  final p = Offset(-u.dy, u.dx) * h;
  return (m + p).dy < (m - p).dy ? m + p : m - p;
}

/// Angoli dei due tratti di schiena tra bacino e spalle; [bend] +1 o -1
/// sceglie da che parte curva.
(double, double) _spineTo(Offset hip, Offset chest, double bend) {
  final (mid, end) = reachTo(hip, chest, Bones.spineLow, Bones.spineHigh, bend);
  return (angleOf(mid - hip), angleOf(end - mid));
}

/// Angolo del piede perché la punta tocchi terra ([floor]), in avanti o
/// all'indietro rispetto alla caviglia.
double _toeDown(Offset ankle, {bool back = false, double floor = groundLimb}) {
  final a =
      math.asin(((floor - ankle.dy) / _foot).clamp(-1.0, 1.0)) * 180 / math.pi;
  return back ? 180 - a : a;
}

To _to(Offset o) => To(o.dx, o.dy);

// ---- In piedi --------------------------------------------------------------

/// Polpacci: avampiede sul gradino, il tallone scende sotto il bordo e poi
/// sale più in alto che può. Gambe tese, corpo verticale.
Joints _calfRaise(double t) {
  final s = rep(t, 0.06, 0.40, 0.50, 0.90);
  const ball = Offset(0.03, -0.10 + groundLimb);
  final heel = _mix(-20, 52, s);
  final ankle = ball - Offset(_cos(heel), -_sin(-heel)) * _foot;
  // Il corpo è una linea sola, con il peso sopra l'avampiede.
  final lean =
      -90 + math.atan((ball.dx - 0.012 - ankle.dx) / 0.56) * 180 / math.pi;
  return solve(
    Pose(
      hip: ankle + dir(lean) * _leg,
      low: lean,
      neck: -89,
      arm: const Ang(95, 86),
      leg: _to(ankle),
      toe: angleOf(ball - ankle),
    ),
  );
}

/// Rimbalzi bassi: ginocchia quasi tese, lavorano solo le caviglie. Parabola
/// in volo, molla a terra.
Joints _pogo(double t) {
  const contact = 0.44;
  const high = 0.05;
  const flight = 1 - contact;
  const dip = high * 4 * contact / (flight * math.pi);
  final double y;
  final double legLength;
  final double? air;
  if (t < contact) {
    final u = t / contact;
    y = -dip * math.sin(math.pi * u);
    legLength = _leg - 0.005 * math.sin(math.pi * u);
    air = null;
  } else {
    final u = (t - contact) / flight;
    y = 4 * high * u * (1 - u);
    legLength = _leg;
    air = u;
  }
  const ballX = 0.045;
  const takeoff = 46.0;
  // Altezza del bacino allo stacco, con la punta ancora a terra.
  Offset ankleFor(double heel) =>
      Offset(ballX - _foot * _cos(heel), groundLimb - _foot * _sin(heel));
  double hipFor(double heel, double length) {
    final a = ankleFor(heel);
    return a.dy - math.sqrt(length * length - a.dx * a.dx);
  }

  final hip = Offset(0, hipFor(takeoff, _leg) - y);
  final Offset ankle;
  final double toe;
  if (air == null) {
    final heel = solveFor(5, 60, (h) => hip.dy - hipFor(h, legLength));
    ankle = ankleFor(heel);
    toe = heel;
  } else {
    // In volo il piede si distende e poi si prepara ad atterrare.
    toe = takeoff + 14 * math.sin(math.pi * air);
    final x = ballX - _foot * _cos(toe);
    ankle = Offset(x, hip.dy + math.sqrt(_leg * _leg - x * x));
  }
  final swing = 5 * math.cos(2 * math.pi * (t - contact / 2));
  return solve(
    Pose(
      hip: hip,
      low: -88,
      arm: Ang(112 - swing, 12 + swing * 2),
      leg: _to(ankle),
      toe: toe,
    ),
  );
}

/// Squat: il bacino va indietro e in basso, ginocchia sopra i piedi, piedi
/// piatti, braccia avanti per bilanciare.
Joints _squat(double t) {
  final s = rep(t, 0.06, 0.44, 0.54, 0.92);
  const ankle = Offset(0, groundAnkle);
  final shin = _mix(1, 31, s);
  final thigh = _mix(1, 95, s);
  final knee = ankle + Offset(_sin(shin), -_cos(shin)) * _shin;
  final hip = knee + Offset(-_sin(thigh), -_cos(thigh)) * _thigh;
  final lean = _mix(1, 37, math.pow(s, 0.85).toDouble());
  return solve(
    Pose(
      hip: hip,
      low: -90 + lean,
      high: -90 + lean * 0.96,
      neck: -90 + lean * 0.55,
      arm: Ang(_mix(95, 4, s), _mix(84, -6, s)),
      leg: _to(ankle),
      toe: _toeDown(ankle),
    ),
  );
}

/// Affondo all'indietro: il piede davanti non si muove, quello dietro fa un
/// passo, il ginocchio scende vicino a terra e si torna su.
Joints _reverseLunge(double t) {
  final step = rep(t, 0.04, 0.30, 0.66, 0.94);
  final down = rep(t, 0.07, 0.44, 0.54, 0.90);
  const front = Offset(0, groundAnkle);
  const back = Offset(-0.48, -0.085);
  final hip = Offset.lerp(
    const Offset(0.0, groundAnkle - _leg),
    const Offset(-0.20, -0.256),
    down,
  )!;
  final lift = 0.05 * math.sin(math.pi * step);
  final foot = Offset.lerp(front, back, step)! - Offset(0, lift);
  final toe = _mix(_toeDown(front), _toeDown(back), step);
  return solve(
    Pose(
      hip: hip,
      low: -90 + 5 * down,
      neck: -90 + 2 * down,
      arm: _to(hip + const Offset(0.01, -0.055)),
      leg: _to(front),
      leg2: _to(foot),
      toe: _toeDown(front),
      toe2: toe,
    ),
  );
}

/// Good morning: mani dietro la testa, i fianchi vanno indietro e il busto
/// scende tutto d'un pezzo; le ginocchia restano appena piegate.
Joints _goodMorning(double t) {
  final s = rep(t, 0.06, 0.44, 0.54, 0.92);
  const ankle = Offset(0, groundAnkle);
  final shin = _mix(1, -5, s);
  final thigh = _mix(2, 27, s);
  final knee = ankle + Offset(_sin(shin), -_cos(shin)) * _shin;
  final hip = knee + Offset(-_sin(thigh), -_cos(thigh)) * _thigh;
  final lean = _mix(1, 68, s);
  final back = -90 + lean;
  final neck = back - 6 * s;
  final chest = hip + dir(back) * _spine;
  final head = chest + dir(neck) * Bones.neck;
  // Mani sulla nuca, gomiti larghi.
  final hand = head + dir(neck) * 0.032 + dir(neck - 90) * 0.030;
  return solve(
    Pose(
      hip: hip,
      low: back,
      neck: neck,
      arm: _to(hand),
      leg: _to(ankle),
      toe: _toeDown(ankle),
    ),
    armBend: 1,
  );
}

/// Chin tuck: la testa scivola indietro restando in orizzontale (il naso
/// guarda sempre avanti) e la nuca si allunga.
Joints _chinTuck(double t) {
  final s = rep(t, 0.08, 0.34, 0.66, 0.92);
  const ankle = Offset(0, groundAnkle);
  final j = solve(
    Pose(
      hip: const Offset(0, groundAnkle - _leg),
      low: -90,
      neck: _mix(-50, -92, s),
      arm: const Ang(94, 86),
      leg: _to(ankle),
      toe: _toeDown(ankle),
    ),
  );
  return _withNose(j, j.head + const Offset(Bones.head + 0.004, 0.006));
}

Joints _withNose(Joints j, Offset nose) => Joints(
  hip: j.hip,
  mid: j.mid,
  shoulder: j.shoulder,
  head: j.head,
  elbow: j.elbow,
  hand: j.hand,
  elbow2: j.elbow2,
  hand2: j.hand2,
  knee: j.knee,
  ankle: j.ankle,
  tip: j.tip,
  knee2: j.knee2,
  ankle2: j.ankle2,
  tip2: j.tip2,
  nose: nose,
);

// ---- Corsa -----------------------------------------------------------------

/// Quanto terreno passa sotto i piedi in un ciclo (due passi).
const roadworkTravel = 0.72;
const _stance = 0.36;

/// Caviglia e angolo del piede nella corsa, rispetto al bacino: [p] = 0 è
/// l'appoggio. A terra il piede va indietro alla velocità del pavimento.
(Offset, double) _runningFoot(double p) {
  const landing = 0.115;
  const push = landing - roadworkTravel * _stance;
  if (p <= _stance) {
    final x = landing - roadworkTravel * p;
    // Piede piatto, poi il tallone si stacca e la punta resta ferma.
    final off = ease((p / _stance - 0.5) / 0.5);
    final heel = _mix(5, 48, off);
    final ball = x + _foot;
    return (
      Offset(ball - _foot * _cos(heel), groundLimb - _foot * _sin(heel)),
      heel,
    );
  }
  // Volo: il tallone sale dietro, il ginocchio passa avanti, il piede scende.
  final u = (p - _stance) / (1 - _stance);
  const ball = push + _foot;
  final start = Offset(ball - _foot * _cos(48), groundLimb - _foot * _sin(48));
  final end = Offset(
    landing + _foot - _foot * _cos(5),
    groundLimb - _foot * _sin(5),
  );
  final path = <Offset>[
    start,
    const Offset(-0.235, -0.215),
    const Offset(-0.085, -0.250),
    const Offset(0.095, -0.165),
    end,
  ];
  // Le tangenti agli estremi seguono il pavimento: niente scatti.
  const ground = Offset(-roadworkTravel * (1 - _stance) / 4, 0);
  final toes = [48.0, 100.0, 70.0, 14.0, 5.0];
  final x = u * 4;
  final i = math.min(3, x.floor());
  final f = x - i;
  Offset tangent(int k) => k == 0
      ? ground + const Offset(0, -0.05)
      : k == 4
      ? ground + const Offset(0, 0.05)
      : (path[k + 1] - path[k - 1]) * 0.5;
  double toeTangent(int k) =>
      k == 0 || k == 4 ? 0 : (toes[k + 1] - toes[k - 1]) * 0.5;
  final f2 = f * f;
  final f3 = f2 * f;
  final h0 = 2 * f3 - 3 * f2 + 1;
  final h1 = f3 - 2 * f2 + f;
  final h2 = -2 * f3 + 3 * f2;
  final h3 = f3 - f2;
  return (
    path[i] * h0 + tangent(i) * h1 + path[i + 1] * h2 + tangent(i + 1) * h3,
    toes[i] * h0 +
        toeTangent(i) * h1 +
        toes[i + 1] * h2 +
        toeTangent(i + 1) * h3,
  );
}

/// Corsa lenta: piede che appoggia sotto il corpo, braccia opposte alle
/// gambe, busto appena inclinato.
Joints _roadwork(double t) {
  final (near, toe) = _runningFoot(t);
  final (far, toe2) = _runningFoot((t + 0.5) % 1);
  // Più basso a metà appoggio, più alto in volo.
  final bob = 0.010 * math.cos(4 * math.pi * (t - _stance / 2));
  // Il braccio vicino va avanti quando la gamba vicina spinge indietro.
  final swing = math.cos(2 * math.pi * (t - 0.02));
  Ang armAt(double s) => Ang(98 + 36 * s, 98 + 36 * s - 92 + 14 * s);
  return solve(
    Pose(
      hip: Offset(0, -0.442 + bob),
      low: -83,
      high: -84,
      neck: -84,
      arm: armAt(swing),
      arm2: armAt(-swing),
      leg: _to(near),
      leg2: _to(far),
      toe: toe,
      toe2: toe2,
    ),
  );
}

// ---- Spinta ----------------------------------------------------------------

/// Punta del piede puntata a terra con il corpo inclinato di [angle] gradi:
/// dove sta la caviglia.
Offset _pivot(Offset tip, double angle) =>
    tip - Offset(_sin(angle), _cos(angle)) * _foot;

/// Push-up con le mani su un rialzo: corpo dritto dai talloni alla testa, il
/// petto sfiora il bordo, i gomiti vanno indietro.
const inclineHeight = 0.26;

Joints _inclinePushUp(double t) {
  final s = rep(t, 0.06, 0.42, 0.52, 0.90);
  const tip = Offset(0, groundLimb);
  const body = _leg + _spine;
  Offset chest(double a) => _pivot(tip, a) + Offset(_cos(a), -_sin(a)) * body;
  const handY = -inclineHeight + groundHand;
  final up = solveFor(10, 70, (a) => handY - chest(a).dy - 0.2870);
  final low = solveFor(5, 70, (a) => handY - chest(a).dy - 0.118);
  final hand = Offset(chest(up).dx - 0.035, handY);
  final a = _mix(up, low, s);
  final ankle = _pivot(tip, a);
  return solve(
    Pose(
      hip: ankle + Offset(_cos(a), -_sin(a)) * _leg,
      low: -a,
      neck: -a,
      arm: _to(hand),
      leg: _to(ankle),
      toe: angleOf(tip - ankle),
    ),
  );
}

/// Push-up sulle ginocchia: linea dritta da ginocchia a testa, stinchi a
/// terra.
Joints _kneePushUp(double t) {
  final s = rep(t, 0.06, 0.42, 0.52, 0.90);
  const knee = Offset(0, groundLimb);
  const body = _thigh + _spine;
  Offset chest(double a) => knee + Offset(_cos(a), -_sin(a)) * body;
  final up = solveFor(5, 60, (a) => groundHand - chest(a).dy - 0.2870);
  final low = solveFor(0, 60, (a) => groundHand - chest(a).dy - 0.088);
  final hand = Offset(chest(up).dx - 0.035, groundHand);
  final a = _mix(up, low, s);
  final ankle = kneelingAnkle;
  return solve(
    Pose(
      hip: knee + Offset(_cos(a), -_sin(a)) * _thigh,
      low: -a,
      neck: -a,
      arm: _to(hand),
      leg: _to(ankle),
      toe: _toeDown(ankle, back: true),
    ),
  );
}

/// Pike push-up: V rovesciata con gambe e schiena dritte; la testa scende
/// davanti alle mani, il bacino resta alto.
Joints _pikePushUp(double t) {
  final s = rep(t, 0.06, 0.42, 0.52, 0.90);
  const tip = Offset(0, groundLimb);
  const hand = Offset(0.47, groundHand);
  final ankle = tip - Offset(_cos(58), _sin(58)) * _foot;
  // In alto schiena e braccia sono una linea sola.
  final top = _apex(ankle, _leg, hand, _spine + _arm - 0.0005);
  final chestTop = top + (hand - top) / (hand - top).distance * _spine;
  const chestLow = Offset(0.515, -0.172);
  final chest = Offset.lerp(chestTop, chestLow, s)!;
  final hip = _apex(ankle, _leg, chest, _spine);
  final back = angleOf(chest - hip);
  return solve(
    Pose(
      hip: hip,
      low: back,
      neck: back + _mix(40, -4, s),
      arm: _to(hand),
      leg: _to(ankle),
      toe: angleOf(tip - ankle),
    ),
  );
}

/// Push-up scapolari: gomiti sempre tesi e mani ferme, si muove solo il
/// torace, che scende tra le scapole e poi sale spingendo via il pavimento.
Joints _scapPushUp(double t) {
  // 0 = petto giù (scapole vicine), 1 = petto su (scapole larghe).
  final s = 1 - rep(t, 0.06, 0.38, 0.52, 0.84);
  const hand = Offset(0.70, groundHand);
  final shoulder = hand + dir(-91) * _arm;
  const body = _leg + _spine;
  const tip = Offset(0.006, groundLimb);
  // Il torace scorre in verticale rispetto alla spalla, che non si muove.
  final chest = shoulder + Offset(0, _mix(0.042, -0.030, s));
  final foot = solveFor(
    -130,
    -50,
    (a) => (tip + dir(a) * _foot - chest).dx + _flatLength(tip, a, chest, body),
  );
  final ankle = tip + dir(foot) * _foot;
  final a = angleOf(chest - ankle);
  final j = solve(
    Pose(
      hip: ankle + dir(a) * _leg,
      low: a,
      neck: a + 2,
      arm: const Ang(90, 90),
      leg: _to(ankle),
      toe: angleOf(tip - ankle),
    ),
  );
  final elbow = shoulder + dir(89) * Bones.upperArm;
  final palm = elbow + dir(89) * Bones.forearm;
  return Joints(
    hip: j.hip,
    mid: j.mid,
    chest: j.shoulder,
    shoulder: shoulder,
    head: j.head,
    elbow: elbow,
    hand: palm,
    elbow2: elbow,
    hand2: palm,
    knee: j.knee,
    ankle: j.ankle,
    tip: j.tip,
    knee2: j.knee2,
    ankle2: j.ankle2,
    tip2: j.tip2,
  );
}

/// Distanza orizzontale tra caviglia e petto se il corpo è lungo [body].
double _flatLength(Offset tip, double foot, Offset chest, double body) {
  final dy = (tip + dir(foot) * _foot - chest).dy;
  return math.sqrt(body * body - dy * dy);
}

// ---- Core ------------------------------------------------------------------

/// Plank sugli avambracci: dalle ginocchia a terra il corpo si solleva in
/// linea dritta e resta fermo.
Joints _forearmPlank(double t) {
  final s = rep(t, 0.03, 0.24, 0.80, 0.98);
  // Il gomito è a terra sotto la spalla.
  const shoulder = Offset(0.70, groundLimb - Bones.upperArm);
  // In linea: caviglia, bacino e spalle sulla stessa retta.
  const tip = Offset(-0.018, groundLimb);
  final foot = solveFor(
    -130,
    -60,
    (a) =>
        (tip + dir(a) * _foot - shoulder).dx +
        _flatLength(tip, a, shoulder, _leg + _spine),
  );
  final flat = angleOf(shoulder - (tip + dir(foot) * _foot));
  final tilt = _mix(
    -math.asin((shoulder.dy - groundLimb).abs() / (_thigh + _spine)) *
        180 /
        math.pi,
    flat,
    s,
  );
  final hip = shoulder - dir(tilt) * _spine;
  // Il piede ruota sulla punta quel tanto che basta alle gambe.
  final kneeDown = shoulder - dir(tilt) * (_thigh + _spine);
  final ankleAngle = _mix(
    solveFor(
      -130,
      -60,
      (a) => _shin - (kneeDown - (tip + dir(a) * _foot)).distance,
    ),
    foot,
    s,
  );
  final ankle = tip + dir(ankleAngle) * _foot;
  return solve(
    Pose(
      hip: hip,
      low: tilt,
      neck: tilt + 2,
      arm: Ang(90, angleOf(const Offset(0.14, groundHand - groundLimb))),
      leg: _to(ankle),
      toe: angleOf(tip - ankle),
    ),
  );
}

/// Dead bug: schiena a terra, si allungano insieme braccio e gamba opposti;
/// gli altri due non si muovono.
Joints _deadBug(double t) {
  final one = t < 0.5 ? rep(t, 0.03, 0.20, 0.27, 0.45) : 0.0;
  final two = t >= 0.5 ? rep(t, 0.53, 0.70, 0.77, 0.95) : 0.0;
  Ang arm(double s) => Ang(_mix(-90, -167, s), _mix(-90, -167, s));
  Ang leg(double s) => Ang(_mix(-90, -9, s), _mix(0, -9, s));
  return solve(
    Pose(
      hip: const Offset(0, groundTorso),
      low: 180,
      neck: 197,
      arm: arm(one),
      arm2: arm(two),
      leg: leg(two),
      leg2: leg(one),
      toe: _mix(-75, -80, two),
      toe2: _mix(-75, -80, one),
    ),
  );
}

/// Ponte: spalle e piedi fermi, il bacino sale finché ginocchia, bacino e
/// spalle sono in linea.
Joints _gluteBridge(double t) {
  final s = rep(t, 0.06, 0.36, 0.54, 0.90);
  const chest = Offset(-0.29, groundTorso);
  const line = _spine + _thigh;
  // In cima lo stinco è verticale.
  final top =
      math.asin((_shin + groundTorso.abs() * -1 - groundAnkle) / line) *
      180 /
      math.pi;
  final ankle = Offset(chest.dx + line * _cos(top) + 0.004, groundAnkle);
  final lift = top * s;
  // Si stacca prima il bacino, poi la schiena.
  final roll = 9 * math.sin(math.pi * s);
  final low = lift + roll;
  final high = lift - roll * 0.6;
  final mid = chest + Offset(_cos(high), -_sin(high)) * Bones.spineHigh;
  final hip = mid + Offset(_cos(low), -_sin(low)) * Bones.spineLow;
  return solve(
    Pose(
      hip: hip,
      low: 180 - low,
      high: 180 - high,
      neck: 197,
      arm: const To(-0.29 + _arm, groundHand),
      leg: _to(ankle),
      toe: _toeDown(ankle),
    ),
  );
}

/// Pelvic tilt: la zona lombare, appena staccata da terra, si appoggia
/// ruotando il bacino. Spalle e piedi non si muovono.
Joints _pelvicTilt(double t) {
  final s = rep(t, 0.10, 0.40, 0.66, 0.92);
  final gap = _mix(0.042, 0.0005, s);
  const chest = Offset(-0.285, groundTorso);
  final chord =
      math.sqrt(math.pow(Bones.spineLow, 2) - gap * gap) +
      math.sqrt(math.pow(Bones.spineHigh, 2) - gap * gap);
  final hip = Offset(chest.dx + chord, groundTorso - 0.010 * s);
  final (low, high) = _spineTo(hip, chest, 1);
  const ankle = Offset(0.20, groundAnkle);
  return solve(
    Pose(
      hip: hip,
      low: low,
      high: high,
      neck: 197,
      arm: const To(-0.285 + _arm, groundHand),
      leg: _to(ankle),
      toe: _toeDown(ankle),
    ),
  );
}

/// Hollow raccolto: ginocchia sopra i fianchi, zona lombare a terra, si
/// staccano solo testa e spalle e le mani vanno verso i piedi.
Joints _tuckHollow(double t) {
  final s = rep(t, 0.05, 0.26, 0.76, 0.97);
  return solve(
    Pose(
      hip: const Offset(0, groundTorso),
      low: 180,
      high: 180 + 33 * s,
      neck: 197 + 20 * s,
      arm: Ang(_mix(-27, -7, s), _mix(-20, -3, s)),
      leg: const Ang(-88, -2),
      toe: -70,
    ),
  );
}

// ---- A quattro zampe e a terra ---------------------------------------------

/// Gatto-mucca: mani e ginocchia ferme, la schiena passa da tutta tonda
/// (testa giù) a inarcata (testa su).
Joints _catCow(double t) {
  final s = rep(t, 0.08, 0.42, 0.56, 0.90);
  final c = _mix(-1, 1, s);
  const knee = Offset(0, groundLimb);
  const hand = Offset(0.275, groundHand);
  final m = c >= 0 ? 0.075 * c : 0.053 * c;
  final chord =
      math.sqrt(math.pow(Bones.spineLow, 2) - m * m) +
      math.sqrt(math.pow(Bones.spineHigh, 2) - m * m);
  final hip = knee + dir(-90 + 4 * c) * _thigh;
  final lean = solveFor(
    -30,
    25,
    (a) => (hand + dir(-90 + a) * _arm - hip).distance - chord,
  );
  final chest = hand + dir(-90 + lean) * _arm;
  final (low, high) = _spineTo(hip, chest, c >= 0 ? -1 : 1);
  final ankle = kneelingAnkle;
  return solve(
    Pose(
      hip: hip,
      low: low,
      high: high,
      neck: _mix(-46, 42, s),
      arm: _to(hand),
      leg: _to(ankle),
      toe: _toeDown(ankle, back: true),
    ),
  );
}

/// Posizione del bambino: da quattro zampe il bacino torna sui talloni, le
/// mani restano dove sono, la fronte arriva a terra.
Joints _childPose(double t) {
  final s = rep(t, 0.05, 0.36, 0.74, 0.98);
  const knee = Offset(0, groundLimb);
  const hand = Offset(0.335, groundHand);
  final hip = knee + dir(_mix(-90, -157, s)) * _thigh;
  final chest = Offset.lerp(
    const Offset(0.278, -0.305),
    const Offset(0.052, -0.108),
    s,
  )!;
  final (low, high) = _spineTo(hip, chest, -1);
  final ankle = kneelingAnkle;
  return solve(
    Pose(
      hip: hip,
      low: low,
      high: high,
      neck: _mix(6, 24.5, s),
      arm: _to(hand),
      leg: _to(ankle),
      toe: _toeDown(ankle, back: true),
    ),
  );
}

/// Flessori dell'anca: ginocchio dietro e piede davanti fermi; prima il
/// bacino ruota (pube verso l'ombelico), poi avanza con il busto alto.
Joints _hipFlexor(double t) {
  final tuck = rep(t, 0.05, 0.24, 0.80, 0.97);
  final glide = rep(t, 0.16, 0.42, 0.72, 0.94);
  const knee = Offset(0, groundLimb);
  const front = Offset(0.255, groundAnkle);
  final hip = knee + dir(-90 + 17 * glide) * _thigh;
  final (frontKnee, _) = reachTo(hip, front, _thigh, _shin, -1);
  final back = kneelingAnkle;
  return solve(
    Pose(
      hip: hip,
      low: _mix(-80, -99, tuck),
      high: _mix(-93, -88, tuck),
      neck: -90,
      arm: _to(Offset.lerp(hip, frontKnee, 0.62)! - const Offset(0, 0.045)),
      leg: _to(front),
      leg2: _to(back),
      toe: _toeDown(front),
      toe2: _toeDown(back, back: true),
    ),
  );
}

/// Affondo dello spider-man: dal plank un piede arriva accanto alla mano (il
/// bacino si alza per far passare il ginocchio), il bacino scende, si torna in
/// plank e si cambia lato.
Joints _spiderman(double t) {
  final side = t < 0.5;
  final u = (t % 0.5) * 2;
  final step = rep(u, 0.02, 0.32, 0.72, 0.99);
  final sink = rep(u, 0.32, 0.45, 0.61, 0.72);
  final lift = math.sin(math.pi * step);
  const hand = Offset(0.70, groundHand);
  final chest = hand + dir(-90 - 13 * sink - 3.5 * lift) * _arm;
  const tip = Offset(0.0114, groundLimb);
  final foot = _mix(-96, -112, sink);
  final ankle = tip + dir(foot) * _foot;
  // Gamba dietro e schiena sempre tese: conta solo da che parte sta il
  // bacino, sopra la linea durante il passo e sotto nell'affondo.
  final hip = sink > 0
      ? _below(ankle, _leg, chest, _spine)
      : _apex(ankle, _leg, chest, _spine);
  final back = angleOf(chest - hip);
  const planted = Offset(0.56, groundAnkle);
  final moving = Offset.lerp(ankle, planted, step)! - Offset(0, 0.07 * lift);
  final movingToe = _mix(angleOf(tip - ankle), _toeDown(planted), step);
  final still = (_to(ankle), angleOf(tip - ankle));
  final going = (_to(moving), movingToe);
  final (near, far) = side ? (going, still) : (still, going);
  return solve(
    Pose(
      hip: hip,
      low: back,
      neck: back + 4 * sink,
      arm: _to(hand),
      leg: near.$1,
      leg2: far.$1,
      toe: near.$2,
      toe2: far.$2,
    ),
  );
}

/// Incontro di due cerchi: il punto più in basso sullo schermo.
Offset _below(Offset a, double ra, Offset b, double rb) {
  final d = math.min((b - a).distance, ra + rb - 1e-6);
  final x = (ra * ra - rb * rb + d * d) / (2 * d);
  final h = math.sqrt(math.max(0, ra * ra - x * x));
  final u = (b - a) / (b - a).distance;
  final m = a + u * x;
  final p = Offset(-u.dy, u.dx) * h;
  return (m + p).dy > (m - p).dy ? m + p : m - p;
}

// ---- Elenco ----------------------------------------------------------------

const aliCalfRaise = LiveMotion(
  'calfRaise',
  _calfRaise,
  props: [Block(-0.005, -0.10, 0.24, 0)],
  ms: 3000,
);
const aliPogo = LiveMotion('pogoHop', _pogo, ms: 820, stillPoint: 0.72);
const aliSquat = LiveMotion('squat', _squat, ms: 3400);
const aliReverseLunge = LiveMotion('reverseLunge', _reverseLunge, ms: 4200);
const aliGoodMorning = LiveMotion('goodMorning', _goodMorning, ms: 3800);
const aliChinTuck = LiveMotion(
  'chinTuck',
  _chinTuck,
  props: [Bar(-0.092, 0, -0.092, -1.15, thick: true)],
  ms: 4200,
  frame: Rect.fromLTRB(-0.46, -1.03, 0.46, -0.40),
);
const aliRoadwork = LiveMotion(
  'roadwork',
  _roadwork,
  ms: 1050,
  travel: roadworkTravel,
  stillPoint: 0,
);
const aliInclinePushUp = LiveMotion(
  'inclinePushUp',
  _inclinePushUp,
  props: [Block(0.40, -inclineHeight, 0.68, 0)],
  ms: 3000,
  relief: true,
);
const aliKneePushUp = LiveMotion(
  'kneePushUp',
  _kneePushUp,
  ms: 3000,
  relief: true,
);
const aliPikePushUp = LiveMotion(
  'pikePushUp',
  _pikePushUp,
  ms: 3200,
  armOverHead: true,
);
const aliScapPushUp = LiveMotion(
  'scapPushUp',
  _scapPushUp,
  ms: 3200,
  frame: Rect.fromLTRB(-0.08, -0.64, 0.94, 0.05),
);
const aliForearmPlank = LiveMotion('forearmPlank', _forearmPlank, ms: 6000);
const aliDeadBug = LiveMotion(
  'deadBug',
  _deadBug,
  ms: 5600,
  armOverHead: true,
  stillPoint: 0.235,
);
const aliGluteBridge = LiveMotion(
  'gluteBridge',
  _gluteBridge,
  ms: 3400,
  faintArms: true,
);
const aliPelvicTilt = LiveMotion(
  'pelvicTilt',
  _pelvicTilt,
  ms: 4600,
  faintArms: true,
  frame: Rect.fromLTRB(-0.58, -0.64, 0.42, 0.06),
);
const aliTuckHollow = LiveMotion('tuckHollow', _tuckHollow, ms: 5000);
const aliCatCow = LiveMotion('catCow', _catCow, ms: 4800, armOverHead: true);
const aliChildPose = LiveMotion(
  'childPoseFlow',
  _childPose,
  ms: 5600,
  armOverHead: true,
);
const aliHipFlexor = LiveMotion('hipFlexorStretch', _hipFlexor, ms: 5200);
const aliSpiderman = LiveMotion(
  'spidermanLunge',
  _spiderman,
  ms: 7600,
  relief: true,
  stillPoint: 0.27,
);

const aliFlatMotions = <Motion>[
  aliCalfRaise,
  aliPogo,
  aliSquat,
  aliReverseLunge,
  aliGoodMorning,
  aliChinTuck,
  aliRoadwork,
  aliInclinePushUp,
  aliKneePushUp,
  aliPikePushUp,
  aliScapPushUp,
  aliForearmPlank,
  aliDeadBug,
  aliGluteBridge,
  aliPelvicTilt,
  aliTuckHollow,
  aliCatCow,
  aliChildPose,
  aliHipFlexor,
  aliSpiderman,
];
