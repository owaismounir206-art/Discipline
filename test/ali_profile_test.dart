// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:discipline/core/data/database.dart';
import 'package:discipline/core/router/routes.dart';
import 'package:discipline/core/update/update_card.dart';
import 'package:discipline/core/utils/local_date.dart';
import 'package:discipline/core/widgets/motion_widgets.dart';
import 'package:discipline/features/food/data/food_repository.dart';
import 'package:discipline/features/food/domain/nutrition.dart';
import 'package:discipline/features/profile/data/profile_repository.dart';
import 'package:discipline/features/streak/domain/streak.dart';
import 'package:discipline/features/workout/domain/ali_program.dart';
import 'package:discipline/features/workout/domain/my_program.dart';

import 'helpers.dart';

const _other = MyProgram(
  name: 'La mia PPL',
  days: [
    ProgramDay(
      name: 'Spinta',
      exercises: [
        ProgramExercise(id: 'push_classic', sets: 3, target: 10, rest: 60),
      ],
    ),
  ],
);

void main() {
  late AppDatabase db;

  setUp(() => db = memoryDatabase());

  Future<void> open(WidgetTester tester, String route) async {
    // Le figurine animate non lascerebbero mai finire settle.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final context = tester.element(
      find.byType(DisciplineNavigationBar, skipOffstage: false),
    );
    unawaited(GoRouter.of(context).push(route));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await settle(tester);
    await tester.tap(finder);
    await settle(tester);
  }

  Future<MyProgram?> saved(WidgetTester tester) async {
    final json = await tester.runAsync(() => db.readJson('my_program'));
    return json == null
        ? null
        : MyProgram.fromJson(json as Map<String, Object?>);
  }

  Future<BodyProfile?> body(WidgetTester tester) =>
      tester.runAsync<BodyProfile?>(() => FoodRepository(db).watchBody().first);

  testWidgets('senza AI e senza dati: si attiva e propone giorni e cibo', (
    tester,
  ) async {
    await tester.runAsync(() => seedProfile(db));
    await pumpDiscipline(tester, db);
    await open(tester, Routes.programs);
    expect(find.text('Profilo Ali'), findsOneWidget);
    await tap(tester, find.text('Usa il profilo Ali'));

    // Nessuna scheda da sostituire: niente conferma, subito le proposte.
    expect(find.text('Sostituire la tua scheda?'), findsNothing);
    expect(isAliProgram(await saved(tester)), isTrue);
    expect(find.text('Completa il profilo Ali'), findsOneWidget);
    expect(find.textContaining('Ora: L · M · G · S'), findsOneWidget);
    // Finché non confermi non cambia niente.
    expect(await body(tester), isNull);

    await tap(tester, find.text('Applica'));
    final schedule = (await tester.runAsync(
      () => ProfileRepository(db).loadSchedule(),
    ))!;
    final today = LocalDate.fromDateTime(testNow);
    expect(daysOn(schedule, today), testProfile.trainingDays);
    expect(daysOn(schedule, today.addDays(1)), aliTrainingDays);

    // Mancano età, peso e altezza: si chiedono, con gli obiettivi pronti.
    expect(find.text('I tuoi dati'), findsOneWidget);
    expect(await body(tester), isNull);
    await tester.scrollUntilVisible(
      find.text('2900'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('190 g'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Salva'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tap(tester, find.text('Salva'));
    final after = (await body(tester))!;
    expect(after.manualTargets, aliFoodTargets);
    expect(after.halal, isTrue);

    // Tornati alla scheda, pronta da seguire.
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text(aliProgram.motto), findsOneWidget);
    await disposeDiscipline(tester, db);
  });

  testWidgets('sostituisce un\'altra scheda solo se confermi', (tester) async {
    await tester.runAsync(() async {
      await seedProfile(db);
      await db.writeJson('my_program', _other.toJson());
    });
    await pumpDiscipline(tester, db);
    await open(tester, Routes.programs);
    await tap(tester, find.text('Usa il profilo Ali'));
    expect(find.text('Sostituire la tua scheda?'), findsOneWidget);
    expect(find.textContaining('«La mia PPL»'), findsOneWidget);
    await tap(tester, find.text('Annulla'));
    expect((await saved(tester))!.name, 'La mia PPL');

    await tap(tester, find.text('Usa il profilo Ali'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Usa il profilo Ali'),
      ),
    );
    expect(isAliProgram(await saved(tester)), isTrue);
    await disposeDiscipline(tester, db);
  });

  testWidgets('"Non ora" lascia stare giorni, obiettivi e dieta', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await seedProfile(db);
      await FoodRepository(db).saveBody(testBody.copyWith(weightKg: 100));
    });
    await pumpDiscipline(tester, db);
    await open(tester, Routes.programs);
    await tap(tester, find.text('Usa il profilo Ali'));
    expect(find.textContaining('kcal e 180 g'), findsOneWidget);
    await tap(tester, find.text('Non ora'));
    expect((await body(tester))!.manualTargets, isNull);
    expect((await body(tester))!.halal, isFalse);
    final schedule = (await tester.runAsync(
      () => ProfileRepository(db).loadSchedule(),
    ))!;
    expect(schedule, hasLength(1));

    // Si possono applicare dopo, dalla scheda. Solo il cibo, stavolta.
    await tester.scrollUntilVisible(
      find.text('Giorni e obiettivi cibo'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    await tap(tester, find.text('Giorni e obiettivi cibo'));
    await tap(tester, find.text('Streak da lunedì a sabato'));
    await tap(tester, find.text('Consigli halal'));
    await tap(tester, find.text('Applica'));
    expect((await body(tester))!.manualTargets, aliFoodTargets);
    expect((await body(tester))!.weightKg, 100);
    expect((await body(tester))!.halal, isFalse);
    await disposeDiscipline(tester, db);
  });

  testWidgets('con un peso basso gli obiettivi non sono già spuntati', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await seedProfile(db);
      await FoodRepository(db).saveBody(testBody);
    });
    await pumpDiscipline(tester, db);
    await open(tester, Routes.programs);
    await tap(tester, find.text('Usa il profilo Ali'));
    expect(find.textContaining('per il tuo peso sono troppi'), findsOneWidget);
    await tap(tester, find.text('Applica'));
    expect((await body(tester))!.manualTargets, isNull);
    expect((await body(tester))!.halal, isTrue);
    await disposeDiscipline(tester, db);
  });

  testWidgets('"Oggi" invita a iniziare con soli 10 minuti', (tester) async {
    await tester.runAsync(() async {
      await seedProfile(db);
      await db.writeJson('my_program', aliProgram.toJson());
    });
    // testNow è un martedì: roadwork.
    await pumpDiscipline(tester, db);
    expect(find.text(aliProgram.motto), findsOneWidget);
    await tester.ensureVisible(find.text('Solo 10 minuti'));
    await settle(tester);
    await tester.tap(find.text('Solo 10 minuti'));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.textContaining('Versione minima: Roadwork'), findsOneWidget);
    expect(find.text('Roadwork: corsa e camminata'), findsOneWidget);
    expect(find.textContaining('60 s · dalla tua scheda'), findsOneWidget);
    expect(find.text('Avvia round'), findsOneWidget);
    await disposeDiscipline(tester, db);
  });

  testWidgets('schermo stretto e testo grande: niente esce dai bordi', (
    tester,
  ) async {
    await tester.runAsync(() => seedProfile(db));
    await pumpDiscipline(tester, db);
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, Routes.programs);
    await tap(tester, find.text('Usa il profilo Ali'));
    expect(find.text('Completa il profilo Ali'), findsOneWidget);
    await tap(tester, find.text('Non ora'));
    // Scorre tutta la scheda e apre un capitolo della guida.
    await tester.scrollUntilVisible(
      find.text('Mangiare'),
      500,
      scrollable: find.byType(Scrollable).last,
      maxScrolls: 200,
    );
    await tap(tester, find.text('Mangiare'));
    expect(find.textContaining('marcata halal'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await disposeDiscipline(tester, db);
  });

  testWidgets('tutorial: apre il video, e se non si apre lo dice', (
    tester,
  ) async {
    await tester.runAsync(() => seedProfile(db));
    final opened = <Uri>[];
    var works = true;
    await pumpDiscipline(
      tester,
      db,
      extra: [
        openLinkProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return works;
        }),
      ],
    );
    await open(tester, Routes.exercise('xb_chin_tuck_wall'));
    await tap(tester, find.text('Guarda tutorial'));
    expect(opened, [Uri.parse('https://www.youtube.com/watch?v=cJEelQpY5i0')]);
    expect(find.byType(SnackBar), findsNothing);

    works = false;
    await tester.tap(find.text('Guarda tutorial'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Non riesco ad aprire il video'), findsOne);
    await settle(tester);

    // Senza un video scelto il pulsante non c'è.
    await open(tester, Routes.exercise('mob_cat_cow'));
    expect(find.text('Gatto-mucca'), findsOneWidget);
    expect(find.text('Guarda tutorial'), findsNothing);
    await disposeDiscipline(tester, db);
  });
}
