// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math' as math;

import 'motions_ali.dart' show ease, rep, solveFor;
import 'rig.dart';
import 'skeleton.dart';

// I movimenti della scheda Ali che hanno bisogno della profondità: boxe,
// plank laterale, rotazioni e braccia a Y/T/W. Stesse regole di
// motions_ali.dart, con il corpo in tre dimensioni (vedi rig.dart).

const _leg = Bones.thigh + Bones.shin - 0.0002;
const _arm = Bones.upperArm + Bones.forearm - 0.0002;
const _spine = Bones.spineLow + Bones.spineHigh;

/// Altezza del centro di un arto, di una mano e di una caviglia a terra.
const _limbY = 0.0225;
const _handY = 0.028;
const _ankleY = 0.032;

const _down = V3(0, -1, 0);
const _up = V3(0, 1, 0);
const _out = V3(0, 0, 1);

double _rad(double d) => d * math.pi / 180;
double _sin(double d) => math.sin(_rad(d));
double _cos(double d) => math.cos(_rad(d));
double _mix(double a, double b, double t) => a + (b - a) * t;

/// Direzione sul pavimento: 0 = avanti (destra), 90 = verso chi guarda.
V3 _heading(double yaw) => V3(_cos(yaw), 0, _sin(yaw));

/// Una gamba con l'avampiede fermo in [ball]: [yaw] è dove punta il piede,
/// [heel] di quanto è alzato il tallone.
Reach _standingLeg(V3 ball, double yaw, double heel) {
  final foot = _heading(yaw) * _cos(heel) + _down * _sin(heel);
  return Reach(
    V3(ball.x, _limbY + ball.y, ball.z) - foot * Bones.foot,
    _heading(yaw) + _up * 0.15,
    foot: foot,
  );
}

// ---- Boxe ------------------------------------------------------------------

/// Pugni in guardia rispetto alla testa: il sinistro davanti, il destro al
/// mento.
const _leadGuard = V3(0.195, -0.035, -0.035);
const _rearGuard = V3(0.118, -0.078, 0.050);

/// Un pugile in guardia destra (piede sinistro avanti), con il busto girato
/// di [hips] e [chest] gradi verso chi guarda.
Body _boxer({
  required V3 pelvis,
  required double hips,
  required double chest,
  required Reach rightLeg,
  required Reach leftLeg,
  double heading = 0,
  double lean = 7,
  double jab = 0,
  double cross = 0,
}) {
  final torso = Facing.standing(lean: lean).turn(chest);
  final hip = Facing.standing(lean: lean * 0.5).turn(hips);
  final top = pelvis + hip.up * Bones.spineLow + torso.up * Bones.spineHigh;
  // Mento dentro: la testa sta un po' avanti e bassa.
  final neck = Facing.standing(lean: 20).turn(heading).up;
  final head = top + neck * Bones.neck;
  V3 world(V3 local) => local.rotate(_up, -heading);
  final aim = world(const V3(1, 0.06, 0));
  final shoulder = top + torso.right * halfShoulders;
  final shoulder2 = top - torso.right * halfShoulders;
  final guard = head + world(_rearGuard);
  // Mentre il destro colpisce, il sinistro torna a coprire il viso.
  final guard2 =
      head + world(V3.lerp(_leadGuard, const V3(0.130, 0.020, -0.060), cross));
  // Il pugno va dritto davanti alla spalla, a braccio disteso.
  final hit = shoulder + (aim - world(_out) * 0.20).unit * _arm;
  final hit2 = shoulder2 + (aim + world(_out) * 0.05).unit * _arm;
  return Body(
    pelvis: pelvis,
    hips: hip,
    torso: torso,
    neck: neck,
    right: Reach(V3.lerp(guard, hit, cross), world(const V3(-0.25, -1, 0.35))),
    left: Reach(V3.lerp(guard2, hit2, jab), world(const V3(-0.2, -1, -0.15))),
    rightLeg: rightLeg,
    leftLeg: leftLeg,
  );
}

/// Shadow boxing: guardia, jab (spalla sinistra avanti, il piede davanti
/// gira), guardia, diretto (anca e piede dietro ruotano, tallone su),
/// guardia.
Body _shadowBoxing(double t) {
  final jab = rep(t, 0.03, 0.14, 0.20, 0.34);
  final cross = rep(t, 0.48, 0.63, 0.70, 0.88);
  const lead = V3(0.17, 0, -0.07);
  const rear = V3(-0.15, 0, 0.09);
  return _boxer(
    pelvis: V3(0.012 + 0.018 * jab + 0.045 * cross, 0.425, 0.005),
    hips: 38 + 10 * jab - 42 * cross,
    chest: 42 + 24 * jab - 62 * cross,
    lean: 7 + 2 * cross,
    jab: jab,
    cross: cross,
    leftLeg: _standingLeg(lead, 8 + 22 * jab, 6),
    rightLeg: _standingLeg(rear, 52 - 46 * cross, 20 + 24 * cross),
  );
}

/// Dove stanno gli avampiedi in guardia, prima di ogni passo.
const _home = V3(0.15, 0, -0.06);
const _homeRear = V3(-0.13, 0, 0.09);

/// Footwork visto un po' dall'alto: un passo avanti, uno indietro, uno a
/// destra, uno a sinistra, poi un pivot sul piede davanti e ritorno. Si muove
/// prima il piede dalla parte in cui si va; i piedi non si incrociano mai.
Body _footwork(double t) {
  const lead0 = _home;
  const rear0 = _homeRear;
  const moves = 6;
  // Metà mossa di anticipo: la scheda ferma e i fotogrammi cadono a metà dei
  // passi, quando si vede da che parte vanno.
  final clock = (t * moves + 0.46) % moves;
  final k = clock.floor();
  final u = clock - k;
  final first = ease((u - 0.06) / 0.38);
  final second = ease((u - 0.50) / 0.38);

  var lead = lead0;
  var rear = rear0;
  var turn = 0.0;
  double hop(double s) => 0.035 * math.sin(math.pi * s);
  V3 step(V3 from, V3 by, double s) => from + by * s + V3(0, hop(s), 0);

  const forward = V3(0.16, 0, 0);
  const side = V3(0, 0, 0.16);
  switch (k) {
    case 0:
      lead = step(lead0, forward, first);
      rear = step(rear0, forward, second);
    case 1:
      rear = step(rear0 + forward, -forward, first);
      lead = step(lead0 + forward, -forward, second);
    case 2:
      rear = step(rear0, side, first);
      lead = step(lead0, side, second);
    case 3:
      lead = step(lead0 + side, -side, first);
      rear = step(rear0 + side, -side, second);
    default:
      // Pivot: il piede davanti gira sull'avampiede, quello dietro fa l'arco.
      final s = ease((u - 0.10) / 0.72);
      turn = -52 * (k == 4 ? s : 1 - s);
      rear = lead0 + (rear0 - lead0).rotate(_up, -turn) + V3(0, hop(s), 0);
  }
  final center = V3(
    (lead.x + rear.x) / 2 + 0.005,
    0.428 - 0.06 * ((lead - rear).length - 0.32).abs(),
    (lead.z + rear.z) / 2 - 0.01,
  );
  return _boxer(
    pelvis: center,
    hips: 38 + turn,
    chest: 42 + turn,
    heading: turn,
    leftLeg: _standingLeg(lead, 10 + turn, 8),
    rightLeg: _standingLeg(rear, 50 + turn, 22),
  );
}

// ---- Rotazioni e plank laterale --------------------------------------------

/// Rotazioni delle anche: piedi fermi, mani sui fianchi, il bacino disegna
/// un cerchio orizzontale e le spalle restano quasi sopra i piedi.
Body _hipCircles(double t) {
  const radius = 0.075;
  final a = 360 * t;
  final pelvis = V3(radius * _cos(a), 0.425, radius * 0.9 * _sin(a));
  final chest = V3(-0.012 * _cos(a), 0.425 + 0.277, -0.012 * _sin(a));
  final up = (chest - pelvis).unit;
  final facing = Facing.of(up: up, forward: _out);
  // Il bacino si inclina verso il lato in cui va.
  final hips = Facing.of(
    up: (_up * 1 - V3(_cos(a), 0, _sin(a)) * 0.10 + up * 0.6).unit,
    forward: _out,
  );
  final real = pelvis + hips.up * Bones.spineLow + up * Bones.spineHigh;
  final shift = chest - real;
  Reach leg(double side) => Reach(
    V3(side * 0.13, _ankleY, 0),
    V3(side * 0.25, 0, 1),
    foot: V3(side * 0.35, -0.09, 1),
  );
  Reach hand(double side) => Reach(
    pelvis + V3(side * 0.085, 0.045, 0.02) + shift * 0,
    V3(side * 1, 0.1, -0.35),
  );
  return Body(
    pelvis: pelvis,
    hips: hips,
    torso: facing,
    neck: _up,
    right: hand(-1),
    left: hand(1),
    rightLeg: leg(-1),
    leftLeg: leg(1),
  );
}

/// Plank laterale sull'avambraccio: gomito sotto la spalla, il bacino sale
/// da terra finché piedi, bacino e testa sono in linea.
Body _sidePlank(double t) {
  final s = rep(t, 0.05, 0.28, 0.76, 0.96);
  const elbow = V3(0.30, _limbY, 0);
  const foot = V3(-0.418, 0.045, 0);
  // In alto: una linea sola dai piedi alla testa.
  const line = 13.4;
  final hipAngle = _mix(0.5, line, s);
  final low = V3(_cos(hipAngle), _sin(hipAngle), 0);
  // Fianco a terra, poi bacino sul prolungamento delle gambe.
  final hips = Facing.of(
    up: V3(_cos(_mix(12, line, s)), _sin(_mix(12, line, s)), 0),
    forward: _out,
  );
  final pelvis = foot + low * _leg + hips.right * halfHips;
  Facing torsoAt(double a) =>
      Facing.of(up: V3(_cos(a), _sin(a), 0), forward: _out);
  V3 lowerShoulder(double a) {
    final torso = torsoAt(a);
    return pelvis +
        hips.up * Bones.spineLow +
        torso.up * Bones.spineHigh -
        torso.right * halfShoulders;
  }

  // Il braccio d'appoggio decide quanto sale il torace.
  final tilt = solveFor(
    5,
    75,
    (a) => lowerShoulder(a).y - _sqrt(elbow, lowerShoulder(a)),
  );
  final torso = torsoAt(tilt);
  final shoulder = lowerShoulder(tilt);
  return Body(
    pelvis: pelvis,
    hips: hips,
    torso: torso,
    neck: V3(_cos(_mix(tilt - 14, tilt, s)), _sin(_mix(tilt - 14, tilt, s)), 0),
    left: Reach(
      elbow + const V3(0.55, 0.04, 0.83).unit * Bones.forearm,
      elbow - shoulder,
    ),
    right: Reach(
      pelvis + hips.at(0.01, 0.045, 0.075),
      hips.right + hips.up * 0.2,
    ),
    leftLeg: const Reach(foot, _out, foot: V3(-0.15, -0.05, 1)),
    rightLeg: Reach(
      foot + const V3(-0.004, 0.052, 0),
      _out,
      foot: const V3(-0.15, 0, 1),
    ),
  );
}

/// Altezza a cui deve stare la spalla perché il gomito resti in [elbow].
double _sqrt(V3 elbow, V3 shoulder) {
  final dx = shoulder.x - elbow.x;
  return elbow.y +
      math.sqrt(math.max(0, Bones.upperArm * Bones.upperArm - dx * dx));
}

/// Open book: su un fianco, ginocchia ferme a 90°, il braccio sopra passa in
/// alto e si apre dietro; il torace gira, il bacino no.
Body _openBook(double t) {
  final s = rep(t, 0.06, 0.40, 0.56, 0.90);
  final open = 78 * s;
  const pelvis = V3(-0.10, 0.078, 0);
  // La spalla sotto non si sposta: è il torace che ci rotola sopra.
  final across = V3(0, _cos(open), -_sin(open)) * halfShoulders;
  final y = 0.032 + across.y - pelvis.y;
  final z = across.z - pelvis.z;
  final up = V3(math.sqrt(_spine * _spine - y * y - z * z), y, z).unit;
  final torso = Facing.of(up: up, forward: _out).twist(open);
  final chest = pelvis + up * _spine;
  final shoulder = chest + torso.right * halfShoulders;
  final sweep = _mix(0, 176, s);
  final hand =
      shoulder +
      V3(0.10 + 0.10 * math.sin(math.pi * s), _sin(sweep), _cos(sweep)).unit *
          _arm;
  Reach leg(double y) => Reach(
    V3(pelvis.x - Bones.shin + 0.01, y, Bones.thigh - 0.01),
    const V3(1, 0, 1),
    foot: const V3(-0.35, 0, 1),
  );
  return Body(
    pelvis: pelvis,
    hips: Facing.of(up: up, forward: _out),
    torso: torso,
    neck: V3(1, 0.14, -0.12 * s),
    right: Reach(hand, const V3(0, 0, -1)),
    left: Reach(
      (chest - torso.right * halfShoulders) +
          const V3(0.10, -0.01, 1).unit * _arm,
      const V3(-1, 0, 0),
    ),
    leftLeg: leg(0.030),
    rightLeg: leg(0.078),
  );
}

/// Rotazioni del busto a quattro zampe: una mano dietro la testa, il gomito
/// va verso terra e poi verso il soffitto; bacino e mano d'appoggio fermi.
Body _thoracic(double t) {
  final s = rep(t, 0.06, 0.40, 0.56, 0.90);
  final twist = _mix(-34, 50, s);
  const kneeZ = 0.07;
  const pelvis = V3(0, Bones.thigh + _limbY - 0.002, 0);
  const hand = V3(0.28, _handY, -0.07);
  // Il torace gira intorno alla schiena; la spalla d'appoggio resta sopra la
  // mano con il gomito teso.
  Facing torsoAt(double a) =>
      Facing.of(up: V3(_cos(a), _sin(a), 0), forward: _down).twist(twist);
  V3 support(double a) {
    final torso = torsoAt(a);
    return pelvis + torso.up * _spine - torso.right * halfShoulders;
  }

  final tilt = solveFor(
    -20,
    70,
    (a) => (support(a) - hand).length - (_arm - 0.004),
  );
  final torso = torsoAt(tilt);
  final hips = Facing.of(up: torso.up, forward: _down);
  final chest = pelvis + torso.up * _spine;
  final neck = (torso.up + _down * 0.10).unit;
  final head = chest + neck * Bones.neck;
  Reach leg(double side) => Reach(
    V3(-Bones.shin + 0.004, _limbY + 0.006, side * kneeZ),
    V3(0.6, -1, side * 0.1),
    foot: const V3(-1, -0.04, 0),
  );
  return Body(
    pelvis: pelvis,
    hips: hips,
    torso: torso,
    neck: neck,
    right: Reach(
      head - torso.forward * 0.045 + torso.right * 0.045,
      torso.right + torso.up * 0.15 + torso.forward * (0.7 * (1 - s)),
    ),
    left: const Reach(hand, V3(-1, 0, 0)),
    rightLeg: leg(1),
    leftLeg: leg(-1),
  );
}

// ---- Proni: Y, T, W e reverse snow angel -----------------------------------

/// A pancia in giù, testa a destra: cambiano solo le braccia.
Body _prone({
  required Reach Function(V3 shoulder, double side) arm,
  double lift = 0,
  V3? thumbs,
}) {
  final up = V3(1, 0.05 + 0.05 * lift, 0).unit;
  const pelvis = V3(-0.05, 0.036, 0);
  final body = Facing.of(up: up, forward: _down);
  final chest = pelvis + up * _spine;
  Reach leg(double side) => Reach(
    V3(pelvis.x - _leg * 0.999, 0.030, side * 0.062),
    V3(0, -1, side * 0.2),
    foot: V3(-1, -0.06, side * 0.15),
  );
  return Body(
    pelvis: pelvis,
    hips: Facing.of(up: const V3(1, 0.05, 0), forward: _down),
    torso: body,
    // Fronte verso il pavimento, collo lungo.
    neck: const V3(1, 0.16, 0),
    right: arm(chest + body.right * halfShoulders, 1),
    left: arm(chest - body.right * halfShoulders, -1),
    rightLeg: leg(1),
    leftLeg: leg(-1),
    thumb: thumbs,
    thumb2: thumbs,
  );
}

/// Braccio teso a [angle] gradi dalla testa (0 = oltre il capo, 90 = a T,
/// 180 = lungo i fianchi), con la mano all'altezza [height].
Reach _straightArm(V3 shoulder, double side, double angle, double height) {
  final y = (height - shoulder.y) / _arm;
  final flat = math.sqrt(1 - y * y);
  return Reach(
    shoulder + V3(_cos(angle) * flat, y, side * _sin(angle) * flat) * _arm,
    V3(_sin(angle), 0, -side * _cos(angle)) * -1,
  );
}

const _thumbUp = V3(0.9, 1, 0);

Body _proneY(double t) {
  final s = rep(t, 0.06, 0.34, 0.56, 0.90);
  return _prone(
    lift: s,
    thumbs: _thumbUp,
    arm: (shoulder, side) =>
        _straightArm(shoulder, side, 38, _mix(_handY, 0.135, s)),
  );
}

Body _proneT(double t) {
  final s = rep(t, 0.06, 0.34, 0.56, 0.90);
  return _prone(
    lift: s,
    thumbs: _thumbUp,
    arm: (shoulder, side) =>
        _straightArm(shoulder, side, 90, _mix(_handY, 0.135, s)),
  );
}

/// Gomiti piegati vicini ai fianchi, mani all'altezza delle spalle.
Reach _wArm(V3 shoulder, double side, double s) {
  final elbow =
      shoulder +
      V3(-0.72, _mix(-0.13, 0.20, s), side * _mix(0.70, 0.62, s)).unit *
          Bones.upperArm;
  final hand =
      elbow + V3(0.80, _mix(-0.02, 0.18, s), side * 0.60).unit * Bones.forearm;
  return Reach(hand, elbow - shoulder);
}

Body _proneW(double t) {
  final s = rep(t, 0.06, 0.34, 0.56, 0.90);
  return _prone(
    lift: s,
    thumbs: _thumbUp,
    arm: (shoulder, side) => _wArm(shoulder, side, s),
  );
}

/// Un giro completo: Y, poi T, poi W; tra una lettera e l'altra le braccia
/// tornano a terra.
Body _proneYtw(double t) {
  final k = (t * 3).floor();
  final u = t * 3 - k;
  final s = rep(u, 0.20, 0.42, 0.56, 0.80);
  final move = ease((u - 0.84) / 0.16);
  final back = ease(1 - u / 0.16);
  // A cavallo tra due lettere le braccia scivolano basse verso la prossima.
  Reach letter(int k, V3 shoulder, double side, double s) => switch (k % 3) {
    0 => _straightArm(shoulder, side, 38, _mix(_handY, 0.135, s)),
    1 => _straightArm(shoulder, side, 90, _mix(_handY, 0.135, s)),
    _ => _wArm(shoulder, side, s),
  };
  return _prone(
    lift: s,
    thumbs: _thumbUp,
    arm: (shoulder, side) {
      final here = letter(k, shoulder, side, s);
      final next = letter(k + 1, shoulder, side, 0);
      final before = letter(k + 2, shoulder, side, 0);
      final x = move * 0.5;
      final y = back * 0.5;
      Reach blend(Reach a, Reach b, double w) =>
          Reach(V3.lerp(a.end, b.end, w), V3.lerp(a.pole, b.pole, w));
      // Tra Y e T il braccio resta teso e ruota dalla spalla.
      if (k % 3 == 0 && x > 0) {
        return _straightArm(shoulder, side, _mix(38, 90, x), _handY);
      }
      if (k % 3 == 1 && y > 0) {
        return _straightArm(shoulder, side, _mix(90, 38, y), _handY);
      }
      return blend(blend(here, next, x), before, y);
    },
  );
}

/// Reverse snow angel: braccia tese e sempre staccate da terra, dai fianchi
/// fin sopra la testa e ritorno con lo stesso arco.
Body _snowAngel(double t) {
  final s = rep(t, 0.05, 0.44, 0.54, 0.95);
  return _prone(
    lift: 1,
    arm: (shoulder, side) => _straightArm(
      shoulder,
      side,
      _mix(165, 20, s),
      0.088 + 0.012 * math.sin(math.pi * s),
    ),
  );
}

// ---- Elenco ----------------------------------------------------------------

const _ring = Camera(turn: 24);
const _high = Camera(turn: 32, above: 24);
const _front = Camera(above: 16);
const _floorFront = Camera(above: 14);
const _top = Camera(above: 62);
const _overhead = Camera(above: 48);
const _corner = Camera(turn: 30, above: 14);

const aliShadowBoxing = SpaceMotion(
  'shadowBoxing',
  _shadowBoxing,
  camera: _ring,
  ms: 3600,
  stillPoint: 0.66,
);
final aliFootwork = SpaceMotion(
  'boxingFootwork',
  _footwork,
  camera: _high,
  shade: Shade.feet,
  marks: [
    [_home - _heading(10) * Bones.foot, _home],
    [_homeRear - _heading(50) * Bones.foot, _homeRear],
  ],
  floor: false,
  props: [_high.mat(-0.25, 0.42, -0.19, 0.36)],
  ms: 7200,
  stillPoint: 0,
);
final aliHipCircles = SpaceMotion(
  'hipCircles',
  _hipCircles,
  camera: _front,
  shade: Shade.feet,
  front: true,
  floor: false,
  props: [_front.mat(-0.34, 0.34, -0.20, 0.24)],
  ms: 3600,
  stillPoint: 0,
);
final aliSidePlank = SpaceMotion(
  'sidePlankForearm',
  _sidePlank,
  camera: _floorFront,
  shade: Shade.body,
  front: true,
  floor: false,
  props: [_floorFront.mat(-0.56, 0.52, -0.14, 0.24)],
  ms: 5600,
);
final aliOpenBook = SpaceMotion(
  'openBook',
  _openBook,
  camera: _top,
  shade: Shade.body,
  floor: false,
  props: [_top.mat(-0.46, 0.46, -0.45, 0.36)],
  ms: 5000,
);
final aliThoracic = SpaceMotion(
  'thoracicKneeling',
  _thoracic,
  camera: _corner,
  shade: Shade.body,
  floor: false,
  props: [_corner.mat(-0.34, 0.52, -0.24, 0.24)],
  ms: 4600,
);
final _proneMat = _overhead.mat(-0.58, 0.58, -0.47, 0.42);
final aliProneY = SpaceMotion(
  'proneY',
  _proneY,
  camera: _overhead,
  shade: Shade.body,
  front: true,
  floor: false,
  props: [_proneMat],
  ms: 3600,
);
final aliProneT = SpaceMotion(
  'proneT',
  _proneT,
  camera: _overhead,
  shade: Shade.body,
  front: true,
  floor: false,
  props: [_proneMat],
  ms: 3600,
);
final aliProneW = SpaceMotion(
  'proneW',
  _proneW,
  camera: _overhead,
  shade: Shade.body,
  front: true,
  floor: false,
  props: [_proneMat],
  ms: 3600,
);
final aliProneYtw = SpaceMotion(
  'proneYtw',
  _proneYtw,
  camera: _overhead,
  shade: Shade.body,
  front: true,
  floor: false,
  props: [_proneMat],
  ms: 9000,
  stillPoint: 0.16,
);
final aliSnowAngel = SpaceMotion(
  'snowAngel',
  _snowAngel,
  camera: _overhead,
  shade: Shade.body,
  front: true,
  floor: false,
  props: [_proneMat],
  ms: 5600,
  stillPoint: 0.25,
);

final aliSpaceMotions = <SpaceMotion>[
  aliShadowBoxing,
  aliFootwork,
  aliHipCircles,
  aliSidePlank,
  aliOpenBook,
  aliThoracic,
  aliProneY,
  aliProneT,
  aliProneW,
  aliProneYtw,
  aliSnowAngel,
];
