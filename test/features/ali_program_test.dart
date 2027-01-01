// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:discipline/features/exercises/domain/catalog.dart';
import 'package:discipline/features/exercises/domain/equipment.dart';
import 'package:discipline/features/exercises/domain/exercise.dart';
import 'package:discipline/features/exercises/domain/extra_boxing_posture.dart';
import 'package:discipline/features/exercises/presentation/figure/motions.dart';
import 'package:discipline/features/streak/domain/streak.dart';
import 'package:discipline/core/utils/local_date.dart';
import 'package:discipline/features/profile/data/profile_repository.dart';
import 'package:discipline/features/rewards/data/rewards_repository.dart';
import 'package:discipline/features/workout/data/session_controller.dart';
import 'package:discipline/features/workout/data/workout_repository.dart';
import 'package:discipline/features/workout/domain/ali_program.dart';
import 'package:discipline/features/workout/domain/my_program.dart';
import 'package:discipline/features/workout/domain/workout_plan.dart';

import '../helpers.dart';

/// Tutti gli esercizi del profilo, versioni minime comprese.
Iterable<ProgramExercise> get _all =>
    aliProgram.days.expand((d) => [...d.exercises, ...d.minimum]);

int _seconds(List<ProgramExercise> list) =>
    list.fold(0, (sum, e) => sum + e.seconds);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Profilo Ali', () {
    test('ha i giorni da lunedì a sabato, la domenica si riposa', () {
      expect(aliProgram.name, 'Ali');
      expect(aliProgram.days.map((d) => d.weekday), [1, 2, 3, 4, 5, 6]);
      expect(aliProgram.dayFor(DateTime.sunday), isNull);
      expect(aliTrainingDays, {for (final d in aliProgram.days) d.weekday});
      for (final d in aliProgram.days) {
        expect(d.exercises, isNotEmpty, reason: d.name);
        expect(d.minimum, isNotEmpty, reason: d.name);
      }
    });

    test('usa solo esercizi del catalogo, senza attrezzi', () {
      for (final e in _all) {
        expect(Catalog.byId(e.id), isNotNull, reason: e.id);
        expect(needs(e.exercise!), isEmpty, reason: e.id);
        expect(canDo(e.exercise!, TrainingPlace.home), isTrue, reason: e.id);
      }
    });

    test('le dosi sono da principiante e reggono il salvataggio', () {
      for (final e in _all) {
        // Mai sopra il massimo consigliato per l'esercizio.
        expect(e.target, lessThanOrEqualTo(e.exercise!.range.max));
        expect(e.exercise!.difficulty, lessThanOrEqualTo(2), reason: e.id);
        expect(e.sets, inInclusiveRange(1, 10), reason: e.id);
        expect(e.rest, inInclusiveRange(0, 600), reason: e.id);
      }
      // Pochi rimbalzi: un giorno solo, meno di un minuto in tutto.
      final hops = _all.where((e) => e.id == 'plyo_pogo_hop');
      expect(hops.fold(0, (s, e) => s + e.sets * e.target), lessThan(60));
      // Niente crunch e sit-up.
      expect(_all.where((e) => e.id.contains('crunch')), isEmpty);
      expect(_all.where((e) => e.id.contains('sit_up')), isEmpty);
    });

    test('ogni giorno contiene 10–12 minuti di postura', () {
      const posture = {
        'xa_pelvic_tilt', 'mob_open_book', 'xb_chin_tuck_wall', //
        'acc_dead_bug', 'acc_side_plank', 'xa_tuck_hollow',
        'acc_glute_bridge', 'mob_hip_flexor_kneeling',
      };
      const upperBack = {
        'xb_prone_y_raise', 'xb_prone_t_raise', 'xb_prone_w_raise', //
        'xb_reverse_snow_angel',
      };
      for (final d in aliProgram.days) {
        final ids = {for (final e in d.exercises) e.id};
        expect(ids, containsAll(posture), reason: d.name);
        expect(ids.intersection(upperBack), isNotEmpty, reason: d.name);
        final seconds = _seconds([
          for (final e in d.exercises)
            if (posture.contains(e.id) || upperBack.contains(e.id)) e,
        ]);
        expect(seconds / 60, inInclusiveRange(10, 12), reason: d.name);
      }
    });

    test('durate: al massimo 50 minuti, la versione minima 10', () {
      for (final d in aliProgram.days) {
        expect(_seconds(d.exercises) / 60, lessThanOrEqualTo(50));
        expect(_seconds(d.minimum) / 60, inInclusiveRange(7, 10));
        expect(d.toPlan(short: true).minutes, 10, reason: d.name);
      }
    });

    test('la versione minima finita salva la giornata per la streak', () async {
      // Lunedì 4 gennaio 2027, con i giorni del profilo.
      final now = DateTime(2027, 1, 4, 18);
      final today = LocalDate.fromDateTime(now);
      final db = memoryDatabase();
      await seedProfile(
        db,
        testProfile.copyWith(trainingDays: aliTrainingDays),
        today,
      );
      final container = ProviderContainer(
        overrides: testOverrides(db, now: now),
      );
      addTearDown(container.dispose);
      final sub = container.listen(sessionControllerProvider, (_, _) {});
      addTearDown(sub.close);
      final controller = container.read(sessionControllerProvider.notifier);
      final day = aliProgram.dayFor(today.weekday)!;
      await controller.start(
        WorkoutTemplate.fullBody,
        custom: day.toPlan(short: true),
        title: day.name,
      );

      // I round hanno l'obiettivo della scheda, non l'intervallo generico.
      final first = container.read(sessionControllerProvider)!.current;
      expect(first.exercise.id, 'cardio_shadow_boxing');
      expect(goalLabel(first), '60 s');

      while (!container.read(sessionControllerProvider)!.finished) {
        await controller.completeSet();
      }
      final streak = computeStreak(
        schedule: await ProfileRepository(db).loadSchedule(),
        completions: await container
            .read(workoutRepositoryProvider)
            .watchCompletions()
            .first,
        today: today,
      );
      expect(streak.statuses[today], DayStatus.done);
      expect(streak.current, 1);
      final kinds = (await RewardsRepository(
        db,
      ).points()).map((p) => p.kind.name);
      expect(kinds, containsAll(['workout', 'streak']));
    });

    test('si salva e si rilegge uguale', () {
      final saved = aliProgram.withSource(aliProgram.describe());
      final back = MyProgram.fromJson(
        jsonDecode(jsonEncode(saved.toJson())) as Map<String, Object?>,
      );
      expect(back.toJson(), saved.toJson());
      expect(back.days, hasLength(6));
      expect(back.motto, contains('primi 10 minuti'));
      expect(back.guide.map((g) => g.title), contains('Mangiare'));
      expect(isAliProgram(back), isTrue);
      expect(back.source, contains('Lunedì - Tecnica di boxe e core: '));
      expect(back.source, contains('Shadow boxing 4x60s recupero 60s'));
    });

    test('le schede salvate prima si leggono ancora', () {
      final old = MyProgram.fromJson(const {
        'name': 'PPL',
        'days': [
          {
            'name': 'Spinta',
            'weekday': 1,
            'exercises': [
              {'id': 'push_classic', 'sets': 3, 'target': 10, 'rest': 60},
            ],
          },
        ],
        'notes': <String>[],
        'source': 'testo',
      });
      expect(old.days.single.minimum, isEmpty);
      expect(old.motto, isEmpty);
      expect(old.guide, isEmpty);
      expect(isAliProgram(old), isFalse);
      expect(old.toJson().containsKey('guide'), isFalse);
    });

    test('dice le cose importanti su sicurezza e cibo, senza promesse', () {
      final text = [
        ...aliProgram.notes,
        for (final g in aliProgram.guide) ...g.lines,
      ].join(' ').toLowerCase();
      for (final s in [
        'vertigini', 'dolore al petto', 'formicolii', 'senti un medico', //
        'mai due giorni saltati di fila', '4ª settimana', 'rpe 7',
        'mento leggermente dentro', 'costole sopra il bacino',
        'niente sparring', 'scarponi', 'halal', 'gelatina', 'scuola',
        'non promette di raddrizzare', 'facoltativo, se digiuni',
      ]) {
        expect(text, contains(s));
      }
    });
  });

  group('Esercizi e tutorial', () {
    test('i nuovi esercizi sono completi, base e senza attrezzi', () {
      expect(boxingPostureExtra.map((e) => e.id), [
        'cardio_roadwork',
        'cardio_boxing_footwork',
        'xb_chin_tuck_wall',
        'xa_pelvic_tilt',
        'mob_hip_flexor_kneeling',
        'mob_open_book',
      ]);
      for (final e in boxingPostureExtra) {
        expect(Catalog.byId(e.id), same(e));
        expect(e.difficulty, 1, reason: e.id);
        expect(e.equipment, isEmpty, reason: e.id);
        expect(e.instructions.length, inInclusiveRange(3, 4), reason: e.id);
        expect(e.mistakes, isNotEmpty, reason: e.id);
        expect(motionNamed(e.figure)?.name, e.figure, reason: e.id);
        expect(e.tutorialUrl, isNotNull, reason: e.id);
      }
      expect(
        [
          for (final e in boxingPostureExtra)
            if (e.measure == Measure.seconds) e.id,
        ],
        [
          'cardio_roadwork',
          'cardio_boxing_footwork',
          'mob_hip_flexor_kneeling',
        ],
      );
    });

    test('ogni tutorial è un link YouTube valido', () {
      final withVideo = Catalog.all.where((e) => e.tutorialUrl != null);
      final pattern = RegExp(
        r'^https://www\.youtube\.com/(watch\?v=|shorts/)[\w-]{11}$',
      );
      for (final e in withVideo) {
        expect(e.tutorialUrl, matches(pattern), reason: e.id);
      }
    });

    test('gli esercizi principali del profilo hanno il tutorial', () {
      // Questi non hanno un video scelto: bastano figurina e istruzioni.
      const without = {
        'plyo_pogo_hop', 'mob_hip_circles', 'mob_cat_cow', //
        'mob_thoracic', 'mob_spiderman_lunge', 'mob_child_pose',
        'xl_good_morning',
      };
      expect({
        for (final e in _all)
          if (e.exercise!.tutorialUrl == null) e.id,
      }, without);
      for (final e in _all) {
        expect(
          motionNamed(e.exercise!.figure) != null || motionIds.contains(e.id),
          isTrue,
          reason: e.id,
        );
      }
    });
  });
}
