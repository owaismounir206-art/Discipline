// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

// Contact sheet delle figurine della scheda Ali: 6 momenti del ciclo per ogni
// esercizio, da guardare uno per uno.
//   flutter test --update-goldens tool/ali_figures_test.dart
// Le immagini finiscono in docs/figurine/ali-N.png.

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:discipline/features/exercises/domain/catalog.dart';
import 'package:discipline/features/exercises/presentation/exercise_figure.dart';
import 'package:discipline/features/exercises/presentation/figure/skeleton.dart';
import 'package:discipline/features/workout/domain/ali_program.dart';

/// Momenti del ciclo mostrati, con un'etichetta dove serve. Dove i gesti sono
/// più d'uno si scelgono quelli che li fanno vedere tutti.
const _default = [
  (0.0, ''),
  (0.17, ''),
  (0.33, ''),
  (0.50, ''),
  (0.67, ''),
  (0.83, ''),
];
const _phases = {
  'cardio_shadow_boxing': [
    (0.0, 'guardia'),
    (0.09, 'parte il jab'),
    (0.17, 'jab'),
    (0.42, 'guardia'),
    (0.66, 'diretto'),
    (0.78, 'rientro'),
  ],
  'cardio_boxing_footwork': [
    (0.25, 'guardia'),
    (0.0, 'passo avanti'),
    (0.08, 'arrivo'),
    (0.34, 'passo di lato'),
    (0.41, 'arrivo'),
    (0.75, 'pivot'),
  ],
  'mob_spiderman_lunge': [
    (0.0, 'plank'),
    (0.08, 'passo'),
    (0.26, 'affondo'),
    (0.50, 'plank'),
    (0.58, 'passo, altro lato'),
    (0.76, 'affondo, altro lato'),
  ],
  'acc_dead_bug': [
    (0.0, ''),
    (0.10, ''),
    (0.23, 'braccio e gamba opposti'),
    (0.50, ''),
    (0.60, ''),
    (0.73, 'altro lato'),
  ],
  'acc_reverse_lunge': [
    (0.0, ''),
    (0.17, ''),
    (0.29, ''),
    (0.49, ''),
    (0.70, ''),
    (0.84, ''),
  ],
  'mob_child_pose': [
    (0.0, ''),
    (0.17, ''),
    (0.26, ''),
    (0.50, ''),
    (0.80, ''),
    (0.88, ''),
  ],
  'core_plank': [
    (0.0, ''),
    (0.12, ''),
    (0.17, ''),
    (0.50, 'tenuta'),
    (0.86, ''),
    (0.91, ''),
  ],
  'xa_tuck_hollow': [
    (0.0, ''),
    (0.14, ''),
    (0.18, ''),
    (0.50, 'tenuta'),
    (0.82, ''),
    (0.90, ''),
  ],
  'acc_side_plank': [
    (0.0, ''),
    (0.14, ''),
    (0.18, ''),
    (0.50, 'tenuta'),
    (0.82, ''),
    (0.88, ''),
  ],
};
const _perPage = 5;

class _Frame extends CustomPainter {
  _Frame(this.motion, this.t);

  final Motion motion;
  final double t;

  @override
  void paint(Canvas canvas, Size size) => paintFigure(
    canvas,
    size,
    motion,
    t,
    color: const Color(0xFF8F4C38),
    ground: const Color(0xFFD8C2BC),
  );

  @override
  bool shouldRepaint(_Frame old) => true;
}

void main() {
  setUpAll(() async {
    final font = FontLoader('Figtree')
      ..addFont(rootBundle.load('assets/fonts/Figtree-Regular.ttf'));
    await font.load();
  });

  final ids = {
    for (final d in aliProgram.days)
      for (final e in [...d.exercises, ...d.minimum]) e.id,
  }.toList()..sort();

  for (var page = 0; page * _perPage < ids.length; page++) {
    testWidgets('scheda Ali, pagina ${page + 1}', (tester) async {
      tester.view
        ..physicalSize = const Size(1620, 1100)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const style = TextStyle(
        fontFamily: 'Figtree',
        fontSize: 15,
        color: Color(0xFF231917),
        decoration: TextDecoration.none,
      );
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: Column(
              children: [
                for (final id in ids.skip(page * _perPage).take(_perPage))
                  SizedBox(
                    height: 220,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
                          child: Text(
                            '${Catalog.byId(id)!.name}  ·  $id  ·  '
                            '${motionFor(Catalog.byId(id)!).name}',
                            style: style,
                          ),
                        ),
                        Expanded(
                          child: Row(
                            children: [
                              for (final (t, label) in _phases[id] ?? _default)
                                Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.all(2),
                                    color: const Color(0xFFFFF4F0),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        CustomPaint(
                                          painter: _Frame(
                                            motionFor(Catalog.byId(id)!),
                                            t,
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.all(3),
                                          child: Text(
                                            '${(t * 100).round()}%  $label',
                                            style: style.copyWith(
                                              fontSize: 11,
                                              color: const Color(0xFF9A8580),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../docs/figurine/ali-${page + 1}.png'),
      );
    });
  }
}
