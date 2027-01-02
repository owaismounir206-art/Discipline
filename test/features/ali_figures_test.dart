// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:discipline/features/exercises/domain/catalog.dart';
import 'package:discipline/features/exercises/presentation/figure/motions.dart';
import 'package:discipline/features/exercises/presentation/figure/motions_ali.dart';
import 'package:discipline/features/exercises/presentation/figure/motions_ali_3d.dart';
import 'package:discipline/features/exercises/presentation/figure/rig.dart';
import 'package:discipline/features/exercises/presentation/figure/skeleton.dart';
import 'package:discipline/features/workout/domain/ali_program.dart';

// Le figurine della scheda Ali: ossa della lunghezza giusta, articolazioni
// nel verso giusto, appoggi fermi, niente sotto il pavimento, nessuno scatto.
// Poi, esercizio per esercizio, quello che rende riconoscibile il gesto.

const _samples = 180;
Iterable<double> get _times => [
  for (var i = 0; i < _samples; i++) i / _samples,
];

Set<String> get _ids => {
  for (final d in aliProgram.days)
    for (final e in [...d.exercises, ...d.minimum]) e.id,
};

Motion _of(String id) => motionFor(Catalog.byId(id)!);

double _turn(double a, double b) {
  var d = (b - a) % 360;
  if (d > 180) d -= 360;
  return d;
}

/// Angolo interno (180 = disteso).
double _angle3(V3 a, V3 b, V3 c) {
  final u = (a - b).unit;
  final v = (c - b).unit;
  return math.acos(u.dot(v).clamp(-1.0, 1.0)) * 180 / math.pi;
}

double _angle(Offset a, Offset b, Offset c) =>
    _angle3(V3(a.dx, a.dy, 0), V3(b.dx, b.dy, 0), V3(c.dx, c.dy, 0));

/// Distanza di [p] dalla retta [a]–[b].
double _off(Offset p, Offset a, Offset b) {
  final u = (b - a) / (b - a).distance;
  final v = p - a;
  return (v.dx * u.dy - v.dy * u.dx).abs();
}

/// Appoggi che non si devono muovere, visti di lato.
final _planted = <String, List<Offset Function(Joints)>>{
  'calfRaise': [(j) => j.tip],
  'squat': [(j) => j.ankle, (j) => j.tip],
  'reverseLunge': [(j) => j.ankle, (j) => j.tip],
  'goodMorning': [(j) => j.ankle, (j) => j.tip],
  'chinTuck': [(j) => j.ankle, (j) => j.hip, (j) => j.shoulder],
  'inclinePushUp': [(j) => j.tip, (j) => j.hand],
  'kneePushUp': [(j) => j.knee, (j) => j.ankle, (j) => j.hand],
  'pikePushUp': [(j) => j.tip, (j) => j.hand],
  'scapPushUp': [(j) => j.tip, (j) => j.hand, (j) => j.shoulder],
  'forearmPlank': [(j) => j.tip, (j) => j.elbow, (j) => j.hand],
  'deadBug': [(j) => j.hip, (j) => j.shoulder, (j) => j.head],
  'gluteBridge': [(j) => j.ankle, (j) => j.shoulder, (j) => j.head],
  'pelvicTilt': [(j) => j.ankle, (j) => j.shoulder, (j) => j.head],
  'tuckHollow': [(j) => j.hip, (j) => j.mid, (j) => j.ankle],
  'catCow': [(j) => j.knee, (j) => j.ankle, (j) => j.hand],
  'childPoseFlow': [(j) => j.knee, (j) => j.ankle, (j) => j.hand],
  'hipFlexorStretch': [(j) => j.ankle, (j) => j.knee2, (j) => j.ankle2],
  'spidermanLunge': [(j) => j.hand],
};

/// Lo stesso, in tre dimensioni.
final _planted3 = <String, List<V3 Function(Body)>>{
  'shadowBoxing': [(b) => b.tip, (b) => b.tip2],
  'hipCircles': [(b) => b.ankle, (b) => b.ankle2, (b) => b.tip],
  'sidePlankForearm': [
    (b) => b.ankle,
    (b) => b.ankle2,
    (b) => b.elbow2,
    (b) => b.hand2,
  ],
  'openBook': [
    (b) => b.knee,
    (b) => b.knee2,
    (b) => b.ankle,
    (b) => b.shoulder2,
    (b) => b.hand2,
    (b) => b.pelvis,
  ],
  'thoracicKneeling': [
    (b) => b.knee,
    (b) => b.knee2,
    (b) => b.ankle,
    (b) => b.hand2,
    (b) => b.pelvis,
  ],
  'proneY': [(b) => b.ankle, (b) => b.pelvis],
  'proneT': [(b) => b.ankle, (b) => b.pelvis],
  'proneW': [(b) => b.ankle, (b) => b.pelvis],
  'snowAngel': [(b) => b.ankle, (b) => b.pelvis],
};

void main() {
  test('ogni esercizio della scheda ha il suo movimento, uno diverso per '
      'ogni gesto', () {
    expect(_ids, hasLength(30));
    final motions = {for (final id in _ids) id: _of(id)};
    for (final MapEntry(key: id, value: m) in motions.entries) {
      expect(m, isA<LiveMotion>(), reason: id);
      expect(allMotions, contains(m), reason: id);
    }
    expect({for (final m in motions.values) m.name}, hasLength(30));
  });

  group('di lato', () {
    for (final m in aliFlatMotions) {
      test(m.name, () {
        for (final t in _times) {
          final j = m.jointsAt(t);
          final at = '${m.name} a ${t.toStringAsFixed(2)}';

          void bone(Offset a, Offset b, double length) =>
              expect((a - b).distance, closeTo(length, 1e-4), reason: at);
          bone(j.pelvis, j.mid, Bones.spineLow);
          bone(j.mid, j.chest, Bones.spineHigh);
          bone(j.chest, j.head, Bones.neck);
          for (final (s, e, h) in [
            (j.shoulder, j.elbow, j.hand),
            (j.shoulder2, j.elbow2, j.hand2),
          ]) {
            bone(s, e, Bones.upperArm);
            bone(e, h, Bones.forearm);
            final flex = -_turn(angleOf(e - s), angleOf(h - e));
            expect(flex, inInclusiveRange(-13, 150), reason: '$at gomito');
          }
          for (final (h, k, a, tip) in [
            (j.hip, j.knee, j.ankle, j.tip),
            (j.hip2, j.knee2, j.ankle2, j.tip2),
          ]) {
            bone(h, k, Bones.thigh);
            bone(k, a, Bones.shin);
            bone(a, tip, Bones.foot);
            final flex = _turn(angleOf(k - h), angleOf(a - k));
            expect(flex, inInclusiveRange(-1, 160), reason: '$at ginocchio');
          }
          // La schiena non si spezza.
          expect(
            _angle(j.pelvis, j.mid, j.chest),
            greaterThan(115),
            reason: '$at schiena',
          );

          // Niente sotto il pavimento (mezzo tratto sopra lo zero).
          for (final o in j.all) {
            expect(o.dy, lessThanOrEqualTo(groundLimb + 0.0015), reason: at);
          }
          expect(j.head.dy + Bones.head, lessThanOrEqualTo(0.003), reason: at);
        }
      });
    }
  });

  group('in tre dimensioni', () {
    for (final m in aliSpaceMotions) {
      test(m.name, () {
        for (final t in _times) {
          final b = m.body(t);
          final at = '${m.name} a ${t.toStringAsFixed(2)}';
          void bone(V3 a, V3 c, double length) =>
              expect((a - c).length, closeTo(length, 1e-4), reason: at);
          bone(b.pelvis, b.mid, Bones.spineLow);
          bone(b.mid, b.chest, Bones.spineHigh);
          bone(b.chest, b.head, Bones.neck);
          bone(b.shoulder, b.shoulder2, halfShoulders * 2);
          bone(b.hip, b.hip2, halfHips * 2);
          for (final (s, e, h) in [
            (b.shoulder, b.elbow, b.hand),
            (b.shoulder2, b.elbow2, b.hand2),
          ]) {
            bone(s, e, Bones.upperArm);
            bone(e, h, Bones.forearm);
            expect(_angle3(s, e, h), greaterThan(30), reason: '$at gomito');
          }
          for (final (h, k, a, tip) in [
            (b.hip, b.knee, b.ankle, b.tip),
            (b.hip2, b.knee2, b.ankle2, b.tip2),
          ]) {
            bone(h, k, Bones.thigh);
            bone(k, a, Bones.shin);
            bone(a, tip, Bones.foot);
            expect(_angle3(h, k, a), greaterThan(75), reason: '$at ginocchio');
          }
          expect(
            _angle3(b.pelvis, b.mid, b.chest),
            greaterThan(125),
            reason: '$at schiena',
          );
          for (final v in b.joints) {
            expect(v.y, greaterThan(0.0205), reason: '$at pavimento');
          }
          expect(b.head.y, greaterThan(Bones.head - 0.012), reason: at);
        }
      });
    }
  });

  test('mani, piedi e ginocchia appoggiati non scivolano', () {
    for (final m in aliFlatMotions) {
      for (final point in _planted[m.name] ?? const []) {
        final start = point(m.jointsAt(0));
        for (final t in _times) {
          expect(
            (point(m.jointsAt(t)) - start).distance,
            lessThan(0.005),
            reason: '${m.name} a ${t.toStringAsFixed(2)}',
          );
        }
      }
    }
    for (final m in aliSpaceMotions) {
      for (final point in _planted3[m.name] ?? const []) {
        final start = point(m.body(0));
        for (final t in _times) {
          expect(
            (point(m.body(t)) - start).length,
            lessThan(0.006),
            reason: '${m.name} a ${t.toStringAsFixed(2)}',
          );
        }
      }
    }
  });

  test('nessuno scatto, nemmeno quando il ciclo ricomincia', () {
    for (final m in <Motion>[...aliFlatMotions, ...aliSpaceMotions]) {
      const n = 480;
      var before = m.jointsAt((n - 1) / n).all.toList();
      for (var i = 0; i < n; i++) {
        final now = m.jointsAt(i / n).all.toList();
        for (var k = 0; k < now.length; k++) {
          // In altezze al secondo: un jab veloce sta sotto 3.
          final speed = (now[k] - before[k]).distance * n / (m.ms / 1000);
          expect(
            speed,
            lessThan(3.2),
            reason: '${m.name} a ${(i / n).toStringAsFixed(3)}, punto $k',
          );
        }
        before = now;
      }
    }
  });

  group('gesti', () {
    test('corpo in linea: push-up, plank, plank laterale, ponte', () {
      for (final m in [aliInclinePushUp, aliKneePushUp]) {
        for (final t in _times) {
          final j = m.jointsAt(t);
          final feet = m == aliKneePushUp ? j.knee : j.ankle;
          for (final p in [j.hip, j.mid, j.shoulder]) {
            expect(_off(p, feet, j.head), lessThan(0.006), reason: m.name);
          }
        }
      }
      final plank = aliForearmPlank.jointsAt(0.5);
      for (final p in [plank.knee, plank.hip, plank.mid]) {
        expect(_off(p, plank.ankle, plank.shoulder), lessThan(0.008));
      }
      final bridge = aliGluteBridge.jointsAt(0.45);
      expect(_off(bridge.hip, bridge.knee, bridge.shoulder), lessThan(0.004));
      expect((bridge.knee - bridge.ankle).dx.abs(), lessThan(0.02));

      final side = aliSidePlank.body(0.5);
      final feet = (side.ankle + side.ankle2) * 0.5;
      final line = (side.chest - feet).unit;
      final v = side.pelvis - feet;
      expect((v - line * v.dot(line)).length, lessThan(0.02));
    });

    test('push-up: in basso l\'avambraccio è quasi verticale e il gomito va '
        'indietro', () {
      for (final m in [aliInclinePushUp, aliKneePushUp]) {
        final j = m.jointsAt(0.47);
        expect(j.elbow.dx, lessThan(j.shoulder.dx), reason: m.name);
        expect((j.elbow - j.hand).dx.abs(), lessThan(0.07), reason: m.name);
        expect(j.shoulder.dy, greaterThan(m.jointsAt(0).shoulder.dy + 0.1));
      }
      // Il petto sfiora il bordo del rialzo senza entrarci.
      final low = aliInclinePushUp.jointsAt(0.47);
      final u = (0.40 - low.hip.dx) / (low.shoulder.dx - low.hip.dx);
      final back = Offset.lerp(low.hip, low.shoulder, u)!;
      expect(back.dy, lessThan(-inclineHeight - 0.03));
      expect(back.dy, greaterThan(-inclineHeight - 0.10));
    });

    test('pike: gambe tese, bacino in alto, testa davanti alle mani', () {
      for (final t in _times) {
        final j = aliPikePushUp.jointsAt(t);
        expect(_angle(j.hip, j.knee, j.ankle), greaterThan(174));
        expect(j.hip.dy, lessThan(j.shoulder.dy - 0.15));
      }
      final low = aliPikePushUp.jointsAt(0.47);
      expect(low.head.dx, greaterThan(low.hand.dx));
    });

    test('push-up scapolari: gomiti tesi, si muove solo il torace', () {
      final ys = [for (final t in _times) aliScapPushUp.jointsAt(t).chest.dy];
      expect(ys.reduce(math.max) - ys.reduce(math.min), greaterThan(0.06));
      for (final t in _times) {
        final j = aliScapPushUp.jointsAt(t);
        expect(_angle(j.shoulder, j.elbow, j.hand), greaterThan(179));
      }
    });

    test('squat, affondo, good morning, polpacci', () {
      final squat = aliSquat.jointsAt(0.49);
      expect(squat.hip.dy, closeTo(squat.knee.dy, 0.03));
      expect(squat.hip.dx, lessThan(squat.ankle.dx - 0.06));
      expect(squat.knee.dx, lessThan(squat.tip.dx + 0.05));
      // Il peso (busto, testa) resta sopra il piede.
      expect(squat.shoulder.dx, inInclusiveRange(-0.02, 0.10));

      final lunge = aliReverseLunge.jointsAt(0.49);
      expect((lunge.knee - lunge.ankle).dx.abs(), lessThan(0.04));
      expect(lunge.knee2.dy, inInclusiveRange(-0.06, groundLimb));
      expect(lunge.ankle2.dx, lessThan(-0.45));

      final hinge = aliGoodMorning.jointsAt(0.49);
      expect(hinge.hip.dx, lessThan(hinge.ankle.dx - 0.09));
      expect(_angle(hinge.hip, hinge.knee, hinge.ankle), greaterThan(145));
      expect(_angle(hinge.hip, hinge.mid, hinge.shoulder), greaterThan(179));

      // Sotto il bordo del gradino, poi in punta.
      final heel = [for (final t in _times) aliCalfRaise.jointsAt(t).ankle.dy];
      expect(heel.first, greaterThan(aliCalfRaise.jointsAt(0).tip.dy));
      expect(heel.reduce(math.max) - heel.reduce(math.min), greaterThan(0.08));
    });

    test('dead bug: braccio e gamba opposti, uno per volta', () {
      final a = aliDeadBug.jointsAt(0.235);
      expect(a.hand.dx, lessThan(a.shoulder.dx - 0.25));
      expect(a.ankle2.dx, greaterThan(0.4));
      expect(a.hand2.dx, closeTo(a.shoulder.dx, 0.01));
      expect(a.knee.dx, closeTo(0, 0.01));
      final b = aliDeadBug.jointsAt(0.735);
      expect(b.hand2.dx, lessThan(b.shoulder.dx - 0.25));
      expect(b.ankle.dx, greaterThan(0.4));
    });

    test('lombare: a terra nel hollow, si appoggia nel pelvic tilt', () {
      for (final t in _times) {
        expect(aliTuckHollow.jointsAt(t).mid.dy, closeTo(groundTorso, 1e-6));
      }
      expect(aliTuckHollow.jointsAt(0.5).shoulder.dy, lessThan(-0.09));
      expect(aliPelvicTilt.jointsAt(0).mid.dy, lessThan(groundTorso - 0.035));
      expect(
        aliPelvicTilt.jointsAt(0.5).mid.dy,
        closeTo(groundTorso - 0.005, 0.01),
      );
    });

    test('gatto-mucca: curva e controcurva; bambino sui talloni', () {
      final cow = aliCatCow.jointsAt(0);
      final cat = aliCatCow.jointsAt(0.49);
      double arch(Joints j) => j.mid.dy - (j.hip.dy + j.shoulder.dy) / 2;
      expect(arch(cow), greaterThan(0.04));
      expect(arch(cat), lessThan(-0.06));
      expect(cow.head.dy, lessThan(cow.shoulder.dy));
      expect(cat.head.dy, greaterThan(cat.shoulder.dy));

      final child = aliChildPose.jointsAt(0.55);
      expect((child.hip - child.ankle).distance, lessThan(0.10));
      expect(child.head.dy + Bones.head, closeTo(0, 0.02));
    });

    test('flessori: prima ruota il bacino, poi avanza con il busto alto', () {
      final start = aliHipFlexor.jointsAt(0);
      final end = aliHipFlexor.jointsAt(0.55);
      expect(end.hip.dx, greaterThan(start.hip.dx + 0.05));
      expect(angleOf(start.mid - start.hip), greaterThan(-85));
      expect(angleOf(end.mid - end.hip), lessThan(-95));
      expect((end.shoulder - end.hip).dx.abs(), lessThan(0.04));
    });

    test('spider-man: il piede arriva vicino alla mano, un lato per volta', () {
      final near = aliSpiderman.jointsAt(0.27);
      final far = aliSpiderman.jointsAt(0.77);
      for (final (foot, hand, back) in [
        (near.ankle, near.hand, near.ankle2),
        (far.ankle2, far.hand, far.ankle),
      ]) {
        expect((foot - hand).dx.abs(), lessThan(0.16));
        expect(back.dx, lessThan(0.05));
      }
      expect(near.hip.dy, greaterThan(aliSpiderman.jointsAt(0).hip.dy + 0.03));
    });

    test('chin tuck: la testa va indietro, non in giù', () {
      final out = aliChinTuck.jointsAt(0);
      final tucked = aliChinTuck.jointsAt(0.5);
      expect(out.head.dx - tucked.head.dx, greaterThan(0.06));
      expect(tucked.head.dy, lessThanOrEqualTo(out.head.dy));
      for (final j in [out, tucked]) {
        expect((j.nose! - j.head).dy.abs(), lessThan(0.01));
      }
      // Arriva vicino al muro senza entrarci.
      expect(tucked.head.dx - Bones.head, greaterThan(-0.073));
    });

    test('corsa: il piede a terra va alla velocità del pavimento, braccia '
        'opposte alle gambe', () {
      const dt = 1 / 720;
      var grounded = 0;
      for (var i = 0; i < 720; i++) {
        final a = aliRoadwork.jointsAt(i * dt);
        final b = aliRoadwork.jointsAt((i + 1) * dt);
        if ((a.tip.dy - groundLimb).abs() < 5e-4 &&
            (b.tip.dy - groundLimb).abs() < 5e-4) {
          grounded++;
          expect(
            (a.tip.dx - b.tip.dx) / dt,
            closeTo(roadworkTravel, 0.06),
            reason: 'a ${i * dt}',
          );
        }
      }
      expect(grounded / 720, inInclusiveRange(0.30, 0.45));
      for (final t in [0.0, 0.1, 0.5, 0.6]) {
        final j = aliRoadwork.jointsAt(t);
        final legs = j.ankle.dx - j.ankle2.dx;
        final arms = j.elbow.dx - j.elbow2.dx;
        expect(legs * arms, lessThan(0), reason: 'a $t');
      }
    });

    test('saltelli: solo caviglie, ginocchia quasi tese, punte che si '
        'staccano di poco', () {
      var high = 0.0;
      for (final t in _times) {
        final j = aliPogo.jointsAt(t);
        expect(_angle(j.hip, j.knee, j.ankle), greaterThan(160));
        high = math.max(high, groundLimb - j.tip.dy);
      }
      expect(high, inInclusiveRange(0.03, 0.08));
    });

    test('shadow boxing: guardia alta, jab e diretto a braccio teso con '
        'rotazione', () {
      double yaw(V3 left, V3 right) {
        final v = right - left;
        return math.atan2(-v.x, v.z) * 180 / math.pi;
      }

      final guard = aliShadowBoxing.body(0);
      for (final h in [guard.hand, guard.hand2]) {
        expect(h.y, greaterThan(guard.chest.y), reason: 'mani alte');
      }
      expect(guard.head.x, greaterThan(guard.chest.x + 0.02));

      final jab = aliShadowBoxing.body(0.17);
      expect(_angle3(jab.shoulder2, jab.elbow2, jab.hand2), greaterThan(170));
      expect(jab.hand.y, greaterThan(jab.chest.y));
      expect(
        yaw(jab.shoulder2, jab.shoulder),
        greaterThan(yaw(guard.shoulder2, guard.shoulder) + 15),
      );
      expect(jab.ankle2.z, lessThan(guard.ankle2.z - 0.01), reason: 'pivot');

      final cross = aliShadowBoxing.body(0.665);
      expect(
        _angle3(cross.shoulder, cross.elbow, cross.hand),
        greaterThan(170),
      );
      expect(cross.hand2.y, greaterThan(cross.chest.y));
      expect(
        yaw(cross.hip2, cross.hip),
        lessThan(yaw(guard.hip2, guard.hip) - 30),
      );
      expect(
        cross.ankle.y,
        greaterThan(guard.ankle.y + 0.02),
        reason: 'tallone',
      );

      final again = aliShadowBoxing.body(0.42);
      expect((again.hand2 - guard.hand2).length, lessThan(0.01));
    });

    test('footwork: avanti, indietro, due lati e pivot; i piedi non si '
        'incrociano e si muove uno per volta', () {
      for (final t in _times) {
        final b = aliFootwork.body(t);
        expect((b.tip - b.tip2).length, greaterThan(0.24), reason: 'a $t');
        // Il sinistro resta sempre davanti, rispetto a dove guarda il busto.
        final front = (b.shoulder - b.shoulder2).cross(const V3(0, 1, 0));
        expect((b.tip2 - b.tip).dot(front * -1).abs(), greaterThan(0.0));
        expect(
          math.min(b.tip.y, b.tip2.y),
          lessThan(0.0235),
          reason: 'un piede è sempre a terra',
        );
      }
      // Dove stanno i piedi alla fine di ogni mossa.
      V3 middle(double t) {
        final b = aliFootwork.body(t);
        return (b.tip + b.tip2) * 0.5;
      }

      final home = middle(5.54 / 6);
      expect((middle(0.54 / 6) - home).x, greaterThan(0.14));
      expect((middle(1.54 / 6) - home).length, lessThan(0.01));
      expect((middle(2.54 / 6) - home).z, greaterThan(0.14));
      expect((middle(3.54 / 6) - home).length, lessThan(0.01));
      // Pivot: l'avampiede davanti non si sposta, quello dietro gira.
      final before = aliFootwork.body(3.54 / 6);
      final after = aliFootwork.body(4.54 / 6);
      expect((before.tip2 - after.tip2).length, lessThan(0.004));
      expect((before.tip - after.tip).length, greaterThan(0.2));
    });

    test('rotazioni delle anche: il bacino fa un cerchio, le spalle no', () {
      double span(double Function(Body) f) {
        final v = [for (final t in _times) f(aliHipCircles.body(t))];
        return v.reduce(math.max) - v.reduce(math.min);
      }

      expect(span((b) => b.pelvis.x), greaterThan(0.13));
      expect(span((b) => b.pelvis.z), greaterThan(0.12));
      expect(span((b) => b.pelvis.y), lessThan(0.01));
      expect(span((b) => b.chest.x), lessThan(0.05));
      for (final t in _times) {
        final b = aliHipCircles.body(t);
        expect((b.hand - b.hip).length, lessThan(0.09));
        expect((b.hand2 - b.hip2).length, lessThan(0.09));
      }
    });

    test('open book e rotazioni del busto: gira il torace, non il bacino', () {
      final closed = aliOpenBook.body(0);
      final open = aliOpenBook.body(0.48);
      expect(closed.hand.z, greaterThan(0.25));
      expect(open.hand.z, lessThan(-0.3));
      expect(open.hand.y, lessThan(0.16));
      expect((open.hip - closed.hip).length, lessThan(0.02));

      final down = aliThoracic.body(0);
      final up = aliThoracic.body(0.48);
      expect(down.elbow.y, lessThan(down.shoulder2.y));
      expect(up.elbow.y, greaterThan(up.chest.y + 0.12));
      for (final b in [down, up]) {
        expect((b.hand - b.head).length, lessThan(0.08), reason: 'nuca');
        expect(_angle3(b.shoulder2, b.elbow2, b.hand2), greaterThan(160));
      }
    });

    test('Y, T e W: tre angoli diversi, pollici in su, braccia che si '
        'staccano', () {
      // Angolo del braccio dalla direzione della testa, sul pavimento.
      double spread(V3 from, V3 to) =>
          math.atan2((to - from).z.abs(), (to - from).x) * 180 / math.pi;
      for (final (m, angle) in [(aliProneY, 38.0), (aliProneT, 90.0)]) {
        final b = m.body(0.45);
        expect(spread(b.shoulder, b.hand), closeTo(angle, 3), reason: m.name);
        expect(spread(b.shoulder2, b.hand2), closeTo(angle, 3));
        expect(_angle3(b.shoulder, b.elbow, b.hand), greaterThan(172));
      }
      final w = aliProneW.body(0.45);
      expect(spread(w.shoulder, w.elbow), greaterThan(125));
      expect(spread(w.elbow, w.hand), lessThan(50));
      expect(_angle3(w.shoulder, w.elbow, w.hand), inInclusiveRange(70, 110));
      for (final m in [aliProneY, aliProneT, aliProneW]) {
        final low = m.body(0);
        final high = m.body(0.45);
        expect(low.hand.y, closeTo(0.028, 0.012), reason: m.name);
        expect(high.hand.y, greaterThan(low.hand.y + 0.05), reason: m.name);
        expect(high.thumb!.y, greaterThan(high.hand.y + 0.03));
        expect(high.thumb2!.y, greaterThan(high.hand2.y + 0.03));
        // Il petto resta a terra: lavorano le scapole, non la schiena.
        expect(high.chest.y - low.chest.y, lessThan(0.02));
      }
    });

    test('reverse snow angel: arco completo senza toccare terra', () {
      final hips = aliSnowAngel.body(0);
      final top = aliSnowAngel.body(0.49);
      expect(hips.hand.x, lessThan(hips.shoulder.x - 0.26));
      expect(top.hand.x, greaterThan(top.shoulder.x + 0.25));
      for (final t in _times) {
        final b = aliSnowAngel.body(t);
        expect(b.hand.y, greaterThan(0.06));
        expect(_angle3(b.shoulder, b.elbow, b.hand), greaterThan(172));
        expect((b.hand.z + b.hand2.z).abs(), lessThan(1e-9));
      }
    });
  });
}
