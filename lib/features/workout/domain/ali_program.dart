// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import '../../food/domain/nutrition.dart';
import 'my_program.dart';

// Profilo "Ali": boxe a vuoto, corsa, forza a corpo libero e postura, senza
// attrezzi. È un'ispirazione non ufficiale allo stile di Muhammad Ali, non
// un programma suo o approvato da altri.
//
// Dosi da principiante di corporatura robusta: round brevi, corsa alternata
// a camminata, pochi rimbalzi bassi. Ogni giorno contiene circa 11 minuti di
// postura: [_postureStart] scalda, un esercizio per il dorso che cambia ogni
// giorno, [_postureEnd] chiude.

const _postureStart = [
  ProgramExercise(id: 'xa_pelvic_tilt', sets: 1, target: 8, rest: 15),
  ProgramExercise(id: 'mob_open_book', sets: 1, target: 6, rest: 15),
  ProgramExercise(id: 'xb_chin_tuck_wall', sets: 2, target: 8, rest: 15),
];

const _postureEnd = [
  ProgramExercise(id: 'acc_dead_bug', sets: 2, target: 6, rest: 30),
  ProgramExercise(id: 'acc_side_plank', sets: 1, target: 20, rest: 20),
  ProgramExercise(id: 'xa_tuck_hollow', sets: 2, target: 15, rest: 20),
  ProgramExercise(id: 'acc_glute_bridge', sets: 1, target: 12, rest: 20),
  ProgramExercise(id: 'mob_hip_flexor_kneeling', sets: 1, target: 30, rest: 15),
];

/// Il minimo di postura della versione da 10 minuti.
const _chinTuckOnce = ProgramExercise(
  id: 'xb_chin_tuck_wall',
  sets: 1,
  target: 8,
  rest: 15,
);
const _deadBugOnce = ProgramExercise(
  id: 'acc_dead_bug',
  sets: 1,
  target: 6,
  rest: 20,
);
const _bridgeOnce = ProgramExercise(
  id: 'acc_glute_bridge',
  sets: 1,
  target: 12,
  rest: 15,
);
const _hipFlexorOnce = ProgramExercise(
  id: 'mob_hip_flexor_kneeling',
  sets: 1,
  target: 30,
  rest: 15,
);

/// Giorni della streak proposti con il profilo: da lunedì a sabato.
const aliTrainingDays = {1, 2, 3, 4, 5, 6};

/// Obiettivi di cibo proposti (mai applicati senza conferma): un punto di
/// partenza per la ricomposizione di una persona di circa 100 kg.
const aliFoodTargets = ManualTargets(kcal: 2900, protein: 190);

/// Il profilo Ali, pronto da salvare come "La mia scheda".
const aliProgram = MyProgram(
  name: 'Ali',
  motto: 'Non devi essere motivato. Devi solo iniziare i primi 10 minuti.',
  days: [
    ProgramDay(
      name: 'Tecnica di boxe e core',
      weekday: 1,
      exercises: [
        ..._postureStart,
        ProgramExercise(
          id: 'cardio_boxing_footwork',
          sets: 3,
          target: 60,
          rest: 45,
        ),
        ProgramExercise(
          id: 'cardio_shadow_boxing',
          sets: 4,
          target: 60,
          rest: 60,
        ),
        ProgramExercise(id: 'xb_scap_pushup', sets: 2, target: 8, rest: 45),
        ProgramExercise(id: 'core_plank', sets: 2, target: 20, rest: 40),
        ProgramExercise(id: 'xb_prone_y_raise', sets: 2, target: 8, rest: 30),
        ..._postureEnd,
      ],
      minimum: [
        ProgramExercise(
          id: 'cardio_shadow_boxing',
          sets: 3,
          target: 60,
          rest: 30,
        ),
        _chinTuckOnce,
        _deadBugOnce,
        _bridgeOnce,
        _hipFlexorOnce,
      ],
    ),
    ProgramDay(
      name: 'Roadwork facile e mobilità',
      weekday: 2,
      exercises: [
        ProgramExercise(id: 'mob_hip_circles', sets: 1, target: 30, rest: 15),
        // Il recupero del roadwork si fa camminando.
        ProgramExercise(id: 'cardio_roadwork', sets: 8, target: 60, rest: 90),
        ProgramExercise(id: 'mob_cat_cow', sets: 1, target: 40, rest: 15),
        ProgramExercise(id: 'mob_thoracic', sets: 1, target: 8, rest: 15),
        ..._postureStart,
        ProgramExercise(
          id: 'xb_reverse_snow_angel',
          sets: 2,
          target: 8,
          rest: 30,
        ),
        ..._postureEnd,
      ],
      minimum: [
        ProgramExercise(id: 'cardio_roadwork', sets: 4, target: 60, rest: 60),
        _chinTuckOnce,
        _hipFlexorOnce,
      ],
    ),
    ProgramDay(
      name: 'Forza a corpo libero',
      weekday: 3,
      exercises: [
        ..._postureStart,
        ProgramExercise(id: 'legs_squat', sets: 3, target: 10, rest: 75),
        ProgramExercise(id: 'push_incline', sets: 3, target: 8, rest: 75),
        ProgramExercise(id: 'acc_reverse_lunge', sets: 2, target: 6, rest: 75),
        ProgramExercise(id: 'shoulders_pike', sets: 2, target: 5, rest: 90),
        ProgramExercise(id: 'xl_good_morning', sets: 2, target: 12, rest: 60),
        ProgramExercise(id: 'acc_calf_raise', sets: 2, target: 12, rest: 45),
        ProgramExercise(id: 'xb_prone_w_raise', sets: 2, target: 8, rest: 30),
        ..._postureEnd,
      ],
      minimum: [
        ProgramExercise(id: 'legs_squat', sets: 2, target: 10, rest: 45),
        ProgramExercise(id: 'push_incline', sets: 2, target: 8, rest: 45),
        _chinTuckOnce,
        _deadBugOnce,
        _bridgeOnce,
        _hipFlexorOnce,
      ],
    ),
    ProgramDay(
      name: 'Recupero attivo e postura',
      weekday: 4,
      exercises: [
        ProgramExercise(id: 'mob_hip_circles', sets: 1, target: 30, rest: 15),
        ProgramExercise(id: 'mob_cat_cow', sets: 1, target: 40, rest: 15),
        ..._postureStart,
        ProgramExercise(id: 'mob_thoracic', sets: 1, target: 8, rest: 15),
        ProgramExercise(
          id: 'mob_spiderman_lunge',
          sets: 1,
          target: 20,
          rest: 15,
        ),
        ProgramExercise(id: 'xb_prone_t_raise', sets: 2, target: 8, rest: 30),
        ..._postureEnd,
        ProgramExercise(id: 'mob_child_pose', sets: 1, target: 40, rest: 0),
      ],
      minimum: [
        ProgramExercise(id: 'xa_pelvic_tilt', sets: 1, target: 8, rest: 15),
        ProgramExercise(id: 'mob_cat_cow', sets: 1, target: 60, rest: 15),
        ProgramExercise(id: 'mob_open_book', sets: 1, target: 6, rest: 15),
        _chinTuckOnce,
        ProgramExercise(
          id: 'xb_reverse_snow_angel',
          sets: 1,
          target: 8,
          rest: 20,
        ),
        _deadBugOnce,
        _bridgeOnce,
        _hipFlexorOnce,
        ProgramExercise(id: 'mob_child_pose', sets: 1, target: 60, rest: 0),
      ],
    ),
    ProgramDay(
      name: 'Velocità, footwork e core',
      weekday: 5,
      exercises: [
        ..._postureStart,
        // Pochi rimbalzi bassi, per abituare caviglie e tendini.
        ProgramExercise(id: 'plyo_pogo_hop', sets: 3, target: 15, rest: 45),
        ProgramExercise(
          id: 'cardio_boxing_footwork',
          sets: 4,
          target: 45,
          rest: 45,
        ),
        ProgramExercise(
          id: 'cardio_shadow_boxing',
          sets: 5,
          target: 45,
          rest: 60,
        ),
        ProgramExercise(id: 'push_knee', sets: 2, target: 8, rest: 60),
        ProgramExercise(id: 'xb_prone_y_raise', sets: 2, target: 8, rest: 30),
        ..._postureEnd,
      ],
      minimum: [
        ProgramExercise(
          id: 'cardio_boxing_footwork',
          sets: 2,
          target: 45,
          rest: 30,
        ),
        ProgramExercise(
          id: 'cardio_shadow_boxing',
          sets: 3,
          target: 45,
          rest: 45,
        ),
        _chinTuckOnce,
        _deadBugOnce,
        _hipFlexorOnce,
      ],
    ),
    ProgramDay(
      name: 'Roadwork lungo e gambe leggere',
      weekday: 6,
      exercises: [
        ProgramExercise(id: 'mob_hip_circles', sets: 1, target: 30, rest: 15),
        ProgramExercise(id: 'cardio_roadwork', sets: 8, target: 90, rest: 120),
        ProgramExercise(id: 'legs_squat', sets: 2, target: 10, rest: 60),
        ProgramExercise(id: 'acc_calf_raise', sets: 2, target: 12, rest: 45),
        ..._postureStart,
        ProgramExercise(
          id: 'xb_reverse_snow_angel',
          sets: 2,
          target: 8,
          rest: 30,
        ),
        ..._postureEnd,
      ],
      minimum: [
        ProgramExercise(id: 'cardio_roadwork', sets: 4, target: 60, rest: 60),
        _chinTuckOnce,
        _hipFlexorOnce,
      ],
    ),
  ],
  notes: [
    'Ogni giorno ha una versione minima da 10 minuti: se la finisci, la '
        'giornata è salva anche per la streak.',
    'Mai due giorni saltati di fila: dopo un giorno perso basta la versione '
        'minima.',
    'Postura, sempre: alto, mento leggermente dentro, spalle basse, costole '
        'sopra il bacino.',
    'Fermati e senti un medico in caso di dolore alle articolazioni, '
        'vertigini, dolore al petto, fiato corto anomalo o formicolii.',
  ],
  guide: [
    ProgramGuide('Come progredire', [
      'Sforzo massimo 7 su 10 (RPE 7): ti restano circa 3 ripetizioni e nella '
          'corsa riesci a parlare.',
      'Solo con tecnica pulita aggiungi una cosa alla volta: 1 round, oppure '
          'il 5–10% di ripetizioni o secondi.',
      'Ogni 4ª settimana scarica: stessi giorni, metà dei round.',
      'Push-up: quando 3 × 12 inclinati sono puliti passa a quelli sulle '
          'ginocchia, poi ai classici.',
    ]),
    ProgramGuide('Boxe e corsa', [
      'Solo tecnica a vuoto: niente sparring e niente colpi alla testa.',
      'Roadwork con scarpe da corsa, mai con scarponi. Parti con 5 minuti di '
          'camminata e nel recupero cammina.',
      'I rimbalzi sono pochi e bassi: se caviglie o ginocchia danno fastidio, '
          'fai footwork al loro posto.',
    ]),
    ProgramGuide('Postura', [
      'Ogni giorno di allenamento ne contiene circa 11 minuti: respirazione, '
          'mobilità del torace, chin tuck, dorso, core e flessori dell\'anca.',
      'Il core qui impara a tenere ferma la schiena: niente grandi volumi di '
          'crunch o sit-up.',
      'Può aiutare forza, controllo e abitudini. Non è una diagnosi e non '
          'promette di raddrizzare la schiena.',
      'Se la curva della schiena è rigida (non cambia quando provi a '
          'raddrizzarti) o peggiora, fatti valutare da un medico o da un '
          'fisioterapista.',
    ]),
    ProgramGuide('Mangiare', [
      'Punto di partenza: circa 2.900 kcal e 180–200 g di proteine al giorno, '
          'per la ricomposizione, non per fare massa. Si attiva e si cambia '
          'solo se vuoi, in "I tuoi dati".',
      'Halal: niente maiale e derivati, niente alcol. Carne solo se marcata '
          'halal; altrimenti pesce, uova, latticini o legumi.',
      'Leggi le etichette: attenzione a gelatina, strutto e ingredienti di '
          'origine non chiara.',
      'Per la scuola: panino con tonno o uova sode, pasta fredda con ceci, '
          'yogurt greco e frutta.',
      'Dopo 2–3 settimane correggi guardando la media del peso, la fame, '
          'l\'energia e le prestazioni.',
      'Sono stime generali: non sostituiscono un medico o un nutrizionista, '
          'soprattutto se stai ancora crescendo.',
      'Facoltativo, se digiuni (per esempio a Ramadan): allenati vicino al '
          'pasto, riduci i round o usa la versione minima. L\'app non cambia '
          'nulla da sola.',
    ]),
    ProgramGuide('Domenica: riposo', [
      'Nessun allenamento in scheda. Guarda la settimana: giorni fatti, come '
          'ti senti, cosa semplificare.',
      'Prepara 2–3 pasti: una fonte di proteine, riso o pasta, verdure.',
    ]),
  ],
);

/// Vero se la scheda salvata è il profilo Ali.
bool isAliProgram(MyProgram? program) => program?.name == aliProgram.name;
