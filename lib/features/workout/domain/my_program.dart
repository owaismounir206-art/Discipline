// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'dart:convert';

import 'package:meta/meta.dart';

import '../../exercises/domain/catalog.dart';
import '../../exercises/domain/exercise.dart';
import '../../profile/domain/athlete_profile.dart';
import 'workout_plan.dart';

/// Un esercizio della tua scheda.
@immutable
class ProgramExercise {
  const ProgramExercise({
    required this.id,
    required this.sets,
    required this.target,
    required this.rest,
    this.original,
  });

  factory ProgramExercise.fromJson(Map<String, Object?> j) => ProgramExercise(
    id: '${j['id']}',
    sets: _int(j['sets'], 3, 1, 10),
    target: _int(j['target'], 10, 1, 600),
    rest: _int(j['rest'], 90, 0, 600),
    original: j['original'] is String ? j['original']! as String : null,
  );

  /// Esercizio del catalogo.
  final String id;
  final int sets;

  /// Ripetizioni (o secondi per le tenute).
  final int target;

  /// Recupero in secondi.
  final int rest;

  /// Come si chiamava nella scheda scritta da te, se diverso.
  final String? original;

  Exercise? get exercise => Catalog.byId(id);

  /// Quanto dura con i recuperi: una ripetizione vale circa 3 secondi, gli
  /// esercizi "per lato" si fanno due volte.
  int get seconds {
    final e = exercise!;
    final work = e.measure == Measure.seconds ? target : target * 3;
    return sets * (rest + work * (e.perSide ? 2 : 1));
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'sets': sets,
    'target': target,
    'rest': rest,
    'original': ?original,
  };
}

/// Un giorno della scheda.
@immutable
class ProgramDay {
  const ProgramDay({
    required this.name,
    required this.exercises,
    this.weekday,
    this.minimum = const [],
  });

  factory ProgramDay.fromJson(Map<String, Object?> j) {
    final weekday = j['weekday'];
    return ProgramDay(
      name: '${j['name'] ?? 'Allenamento'}'.trim(),
      weekday: weekday is num && weekday >= 1 && weekday <= 7
          ? weekday.toInt()
          : null,
      exercises: _exercises(j['exercises']),
      minimum: _exercises(j['minimum']),
    );
  }

  static List<ProgramExercise> _exercises(Object? json) => [
    if (json is List)
      for (final e in json)
        if (e is Map<String, Object?>) ProgramExercise.fromJson(e),
  ].where((e) => e.exercise != null).toList();

  final String name;

  /// Giorno della settimana (1 = lunedì), se la scheda lo dice.
  final int? weekday;
  final List<ProgramExercise> exercises;

  /// Versione corta per i giorni no (vuota se la scheda non la prevede). È
  /// una sessione a sé: se la finisci, la giornata conta per la streak.
  final List<ProgramExercise> minimum;

  /// La sessione da fare ([short]: la versione minima): conta come
  /// allenamento, ma non cambia i tuoi percorsi (le varianti le decidi tu
  /// nella scheda).
  WorkoutPlan toPlan({bool short = false}) {
    final list = short ? minimum : exercises;
    final seconds = list.fold(0, (s, e) => s + e.seconds);
    return WorkoutPlan(
      template: WorkoutTemplate.fullBody,
      minutes: ((seconds / 60 / 5).round() * 5).clamp(5, 180),
      exercises: [
        for (final e in list)
          PlannedExercise(
            exercise: e.exercise!,
            sets: e.sets,
            restSeconds: e.rest,
            isVolume: true,
            target: e.target,
          ),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'weekday': ?weekday,
    'exercises': [for (final e in exercises) e.toJson()],
    if (minimum.isNotEmpty) 'minimum': [for (final e in minimum) e.toJson()],
  };
}

/// Un capitolo della guida di una scheda (es. "Come progredire").
@immutable
class ProgramGuide {
  const ProgramGuide(this.title, this.lines);

  factory ProgramGuide.fromJson(Map<String, Object?> j) =>
      ProgramGuide('${j['title'] ?? ''}'.trim(), _lines(j['lines']));

  final String title;
  final List<String> lines;

  Map<String, Object?> toJson() => {'title': title, 'lines': lines};
}

/// La tua scheda: letta dall'AI da quello che hai scritto, oppure un profilo
/// già pronto dell'app.
@immutable
class MyProgram {
  const MyProgram({
    required this.name,
    required this.days,
    this.notes = const [],
    this.source = '',
    this.motto = '',
    this.guide = const [],
  });

  factory MyProgram.fromJson(Map<String, Object?> j) => MyProgram(
    name: '${j['name'] ?? 'La mia scheda'}'.trim(),
    days: [
      for (final d in (j['days'] as List?) ?? const [])
        if (d is Map<String, Object?>) ProgramDay.fromJson(d),
    ].where((d) => d.exercises.isNotEmpty).toList(),
    notes: _lines(j['notes']),
    source: j['source'] is String ? j['source']! as String : '',
    motto: j['motto'] is String ? j['motto']! as String : '',
    guide: [
      if (j['guide'] case final List<Object?> guide)
        for (final g in guide)
          if (g is Map<String, Object?>) ProgramGuide.fromJson(g),
    ].where((g) => g.lines.isNotEmpty).toList(),
  );

  final String name;
  final List<ProgramDay> days;

  /// Cose della scheda che l'app non può seguire (es. pesi), spiegate, o le
  /// regole più importanti di un profilo già pronto.
  final List<String> notes;

  /// Il testo che hai scritto (per modificarlo).
  final String source;

  /// Una frase per iniziare, mostrata accanto alla versione minima.
  final String motto;

  /// Spiegazioni più lunghe, da aprire quando servono.
  final List<ProgramGuide> guide;

  /// Il giorno da fare oggi: quello del giorno della settimana, se c'è.
  ProgramDay? dayFor(int weekday) {
    for (final d in days) {
      if (d.weekday == weekday) return d;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'days': [for (final d in days) d.toJson()],
    'notes': notes,
    'source': source,
    if (motto.isNotEmpty) 'motto': motto,
    if (guide.isNotEmpty) 'guide': [for (final g in guide) g.toJson()],
  };

  /// La scheda a parole, come la scriveresti tu: è il testo da modificare
  /// per i profili già pronti.
  String describe() => [
    for (final d in days)
      '${d.weekday == null ? '' : '${weekdayNames[d.weekday! - 1]} - '}'
          '${d.name}: ${d.exercises.map((e) => '${e.exercise!.name} '
              '${e.sets}x${e.target}${e.exercise!.measure == Measure.seconds ? 's' : ''} '
              'recupero ${e.rest}s').join(', ')}',
  ].join('\n');

  MyProgram withSource(String source) => MyProgram(
    name: name,
    days: days,
    notes: notes,
    source: source,
    motto: motto,
    guide: guide,
  );
}

List<String> _lines(Object? json) => [
  if (json is List)
    for (final n in json)
      if ('$n'.trim().isNotEmpty) '$n'.trim(),
];

int _int(Object? v, int fallback, int min, int max) {
  final n = v is num ? v.round() : int.tryParse('$v');
  return (n ?? fallback).clamp(min, max);
}

/// Legge la risposta dell'AI. Gli esercizi che non esistono si scartano.
MyProgram parseProgram(String reply, String source) {
  final start = reply.indexOf('{');
  final end = reply.lastIndexOf('}');
  Object? json;
  if (start >= 0 && end > start) {
    try {
      json = jsonDecode(reply.substring(start, end + 1));
    } on FormatException {
      json = null;
    }
  }
  if (json is! Map<String, Object?>) {
    throw const FormatException('Risposta dell\'AI non leggibile: riprova.');
  }
  final program = MyProgram.fromJson({...json, 'source': source});
  if (program.days.isEmpty) {
    throw const FormatException(
      'L\'AI non ha trovato esercizi nella scheda: scrivila con più dettagli.',
    );
  }
  return program;
}

/// L'elenco degli esercizi da dare all'AI: "id: nome (rip./s)".
String catalogForAi() => [
  for (final e in Catalog.all)
    '${e.id}: ${e.name}${e.measure == Measure.seconds ? ' (s)' : ''}',
].join('\n');
