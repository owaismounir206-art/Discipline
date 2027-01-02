// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:math' as math;
import 'dart:ui';

import 'package:meta/meta.dart';

import 'skeleton.dart';

// Scheletro in tre dimensioni, per i gesti che di lato non si capiscono
// (boxe, rotazioni del busto, braccia a Y/T/W). Stesse ossa della figurina
// piatta, più la larghezza di spalle e bacino.
//
// Assi: x in avanti (a destra sullo schermo), y in alto, z verso chi guarda.
// Chi guarda a destra (x) ha quindi il fianco destro dalla parte di chi
// osserva. Il pavimento è a y = 0.

/// Distanza dal centro del petto a ogni spalla.
const halfShoulders = 0.085;

/// Distanza dal centro del bacino a ogni anca.
const halfHips = 0.05;

@immutable
class V3 {
  const V3(this.x, this.y, this.z);

  final double x, y, z;

  static const zero = V3(0, 0, 0);

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);
  V3 operator -() => V3(-x, -y, -z);

  double dot(V3 o) => x * o.x + y * o.y + z * o.z;

  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);

  double get length => math.sqrt(dot(this));
  V3 get unit => this * (1 / length);

  static V3 lerp(V3 a, V3 b, double t) => a + (b - a) * t;

  /// Ruota intorno all'asse [axis] (unitario) di [degrees].
  V3 rotate(V3 axis, double degrees) {
    final r = degrees * math.pi / 180;
    final c = math.cos(r);
    return this * c +
        axis.cross(this) * math.sin(r) +
        axis * (axis.dot(this) * (1 - c));
  }
}

/// Orientamento di bacino o torace: dove guarda, dov'è la testa, dov'è la
/// destra di chi si allena.
@immutable
class Facing {
  const Facing(this.forward, this.up, this.right);

  /// In piedi rivolto a destra, poi: [yaw] gira verso chi guarda, [lean]
  /// inclina in avanti, [side] inclina verso la propria destra.
  factory Facing.standing({double yaw = 0, double lean = 0, double side = 0}) =>
      const Facing(
        V3(1, 0, 0),
        V3(0, 1, 0),
        V3(0, 0, 1),
      ).lean(lean).side(side).turn(yaw);

  /// Dalla direzione della testa e da quella del petto.
  factory Facing.of({required V3 up, required V3 forward}) {
    final u = up.unit;
    final f = (forward - u * forward.dot(u)).unit;
    return Facing(f, u, f.cross(u));
  }

  final V3 forward, up, right;

  Facing _about(V3 axis, double degrees) => Facing(
    forward.rotate(axis, degrees),
    up.rotate(axis, degrees),
    right.rotate(axis, degrees),
  );

  /// Gira intorno alla verticale, verso la propria destra.
  Facing turn(double degrees) => _about(const V3(0, 1, 0), -degrees);

  /// Si piega in avanti.
  Facing lean(double degrees) => _about(right, -degrees);

  /// Si piega verso la propria destra.
  Facing side(double degrees) => _about(forward, degrees);

  /// Ruota intorno alla propria schiena, verso la propria destra.
  Facing twist(double degrees) => _about(up, -degrees);

  /// Da coordinate proprie (avanti, in alto, a destra) a quelle del mondo.
  V3 at(double f, double u, double r) => forward * f + up * u + right * r;
}

/// Braccio o gamba: dove arriva e da che parte punta il gomito (o il
/// ginocchio).
@immutable
class Reach {
  const Reach(this.end, this.pole, {this.foot});

  final V3 end;
  final V3 pole;

  /// Direzione caviglia → punta del piede (solo gambe).
  final V3? foot;
}

/// Il corpo intero. Il lato 1 è il destro (quello vicino), il 2 il sinistro.
@immutable
class Body {
  const Body._({
    required this.pelvis,
    required this.mid,
    required this.chest,
    required this.head,
    required this.shoulder,
    required this.elbow,
    required this.hand,
    required this.shoulder2,
    required this.elbow2,
    required this.hand2,
    required this.hip,
    required this.knee,
    required this.ankle,
    required this.tip,
    required this.hip2,
    required this.knee2,
    required this.ankle2,
    required this.tip2,
    this.thumb,
    this.thumb2,
  });

  factory Body({
    required V3 pelvis,
    required Facing hips,
    required Facing torso,
    required Reach right,
    required Reach left,
    required Reach rightLeg,
    required Reach leftLeg,
    V3? neck,
    double shrug = 0,
    V3? thumb,
    V3? thumb2,
  }) {
    final mid = pelvis + hips.up * Bones.spineLow;
    final chest = mid + torso.up * Bones.spineHigh;
    final shoulder = chest + torso.at(0, shrug, halfShoulders);
    final shoulder2 = chest + torso.at(0, shrug, -halfShoulders);
    final hip = pelvis + hips.right * halfHips;
    final hip2 = pelvis - hips.right * halfHips;
    final (elbow, hand) = bend(shoulder, right, Bones.upperArm, Bones.forearm);
    final (elbow2, hand2) = bend(
      shoulder2,
      left,
      Bones.upperArm,
      Bones.forearm,
    );
    final (knee, ankle) = bend(hip, rightLeg, Bones.thigh, Bones.shin);
    final (knee2, ankle2) = bend(hip2, leftLeg, Bones.thigh, Bones.shin);
    return Body._(
      pelvis: pelvis,
      mid: mid,
      chest: chest,
      head: chest + (neck ?? torso.up).unit * Bones.neck,
      shoulder: shoulder,
      elbow: elbow,
      hand: hand,
      shoulder2: shoulder2,
      elbow2: elbow2,
      hand2: hand2,
      hip: hip,
      knee: knee,
      ankle: ankle,
      tip: ankle + rightLeg.foot!.unit * Bones.foot,
      hip2: hip2,
      knee2: knee2,
      ankle2: ankle2,
      tip2: ankle2 + leftLeg.foot!.unit * Bones.foot,
      thumb: thumb == null ? null : hand + thumb.unit * _thumb,
      thumb2: thumb2 == null ? null : hand2 + thumb2.unit * _thumb,
    );
  }

  static const _thumb = 0.05;

  final V3 pelvis, mid, chest, head;
  final V3 shoulder, elbow, hand, shoulder2, elbow2, hand2;
  final V3 hip, knee, ankle, tip, hip2, knee2, ankle2, tip2;
  final V3? thumb, thumb2;

  /// Gomito (o ginocchio) e punta: due ossa lunghe [a] e [b] da [root].
  static (V3, V3) bend(V3 root, Reach reach, double a, double b) {
    final v = reach.end - root;
    final d = v.length.clamp((a - b).abs() + 1e-4, a + b - 1e-4);
    final u = v.unit;
    final along = (a * a + d * d - b * b) / (2 * d);
    final side = math.sqrt(math.max(0, a * a - along * along));
    final p = (reach.pole - u * reach.pole.dot(u)).unit;
    return (root + u * along + p * side, root + u * d);
  }

  List<V3> get joints => [
    pelvis, mid, chest, shoulder, elbow, hand, shoulder2, elbow2, hand2, //
    hip, knee, ankle, tip, hip2, knee2, ankle2, tip2,
  ];
}

/// Ombra a terra: niente, solo i piedi, o tutto il corpo.
enum Shade { none, feet, body }

/// Da dove si guarda: [turn] gradi di giro verso il davanti di chi si allena,
/// [above] gradi dall'alto.
@immutable
class Camera {
  const Camera({this.turn = 0, this.above = 0});

  final double turn, above;

  Offset see(V3 v) {
    final a = turn * math.pi / 180;
    final e = above * math.pi / 180;
    final depth = v.z * math.cos(a) + v.x * math.sin(a);
    return Offset(
      v.x * math.cos(a) - v.z * math.sin(a),
      -v.y * math.cos(e) + depth * math.sin(e),
    );
  }

  /// Rettangolo di pavimento, visto da qui.
  Mat mat(double x1, double x2, double z1, double z2) => Mat(
    see(V3(x1, 0, z1)),
    see(V3(x2, 0, z1)),
    see(V3(x2, 0, z2)),
    see(V3(x1, 0, z2)),
  );

  Joints draw(
    Body b, {
    Shade shade = Shade.none,
    List<List<V3>> marks = const [],
  }) {
    List<Offset> ground(List<V3> line) => [
      for (final p in line) see(V3(p.x, 0, p.z)),
    ];
    return Joints(
      hip: see(b.hip),
      hip2: see(b.hip2),
      pelvis: see(b.pelvis),
      mid: see(b.mid),
      chest: see(b.chest),
      shoulder: see(b.shoulder),
      shoulder2: see(b.shoulder2),
      head: see(b.head),
      elbow: see(b.elbow),
      hand: see(b.hand),
      elbow2: see(b.elbow2),
      hand2: see(b.hand2),
      knee: see(b.knee),
      ankle: see(b.ankle),
      tip: see(b.tip),
      knee2: see(b.knee2),
      ankle2: see(b.ankle2),
      tip2: see(b.tip2),
      thumb: b.thumb == null ? null : see(b.thumb!),
      thumb2: b.thumb2 == null ? null : see(b.thumb2!),
      shadow: [
        for (final m in marks) ground(m),
        ...switch (shade) {
          Shade.none => const [],
          Shade.feet => [
            ground([b.ankle, b.tip]),
            ground([b.ankle2, b.tip2]),
          ],
          Shade.body => [
            ground([b.shoulder, b.elbow, b.hand]),
            ground([b.shoulder2, b.elbow2, b.hand2]),
            ground([b.hip, b.knee, b.ankle, b.tip]),
            ground([b.hip2, b.knee2, b.ankle2, b.tip2]),
            ground([b.pelvis, b.chest, b.head]),
          ],
        },
      ],
    );
  }
}

/// Un movimento calcolato in tre dimensioni.
@immutable
class SpaceMotion extends LiveMotion {
  const SpaceMotion(
    String name,
    this.body, {
    required this.camera,
    this.shade = Shade.none,
    this.marks = const [],
    super.ms,
    super.props,
    super.floor,
    super.front,
    super.frame,
    super.stillPoint,
  }) : super(name, _unused);

  final Body Function(double t) body;
  final Camera camera;
  final Shade shade;

  /// Segni fissi a terra (es. dove stavano i piedi prima del passo).
  final List<List<V3>> marks;

  static Joints _unused(double t) => throw UnimplementedError();

  @override
  Joints jointsAt(double t) =>
      camera.draw(body(t % 1), shade: shade, marks: marks);
}
