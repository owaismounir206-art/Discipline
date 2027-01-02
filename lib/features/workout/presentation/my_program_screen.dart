// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/feedback/ui_feedback.dart';
import '../../../core/router/routes.dart';
import '../../profile/domain/athlete_profile.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../ai/ai_assistant.dart';
import '../../food/data/ai_food.dart';
import '../../streak/domain/streak.dart';
import '../data/program_state.dart';
import '../data/today_plan.dart';
import '../data/workout_repository.dart';
import '../domain/ali_program.dart';
import '../domain/my_program.dart';
import 'ali_profile.dart';

/// Avvia un giorno della scheda come allenamento guidato ([short]: la sua
/// versione minima).
void startProgramDay(
  BuildContext context,
  ProgramDay day, {
  bool short = false,
}) => context.push(
  Routes.session,
  extra: (
    short ? 'Versione minima: ${day.name}' : day.name,
    day.toPlan(short: short),
  ),
);

String _setLabel(ProgramExercise e) {
  final exercise = e.exercise!;
  final side = exercise.perSide ? ' per lato' : '';
  return '${e.sets} × ${e.target} ${exercise.measure.short}$side'
      '${e.rest == 0 ? '' : ' · recupero ${e.rest} s'}';
}

/// "La mia scheda": usa il profilo Ali, già pronto, oppure scrivi la tua e
/// l'AI la trasforma negli esercizi dell'app. La segui con l'allenamento
/// guidato.
class MyProgramScreen extends ConsumerStatefulWidget {
  const MyProgramScreen({super.key});

  @override
  ConsumerState<MyProgramScreen> createState() => _MyProgramScreenState();
}

class _MyProgramScreenState extends ConsumerState<MyProgramScreen> {
  final _text = TextEditingController();
  bool _editing = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _read() async {
    if (_text.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final program = await readProgram(
        ref.read(aiFoodServiceProvider),
        ref.read(aiContextProvider),
        _text.text,
      );
      await saveProgram(ref, program);
      UiFeedback.instance.play(UiSound.success);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _editing = false;
      });
    } on AiException catch (e) {
      UiFeedback.instance.play(UiSound.error);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      UiFeedback.instance.play(UiSound.error);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Qualcosa è andato storto: riprova.';
      });
    }
  }

  /// Salva il profilo Ali come tua scheda (chiede prima, se ne sostituisce
  /// un'altra) e poi propone giorni e obiettivi di cibo.
  Future<void> _useAli() async {
    final current = await ref.read(myProgramProvider.future);
    if (!mounted) return;
    if (current != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Sostituire la tua scheda?'),
          content: Text(
            'Il profilo Ali prende il posto di «${current.name}», che viene '
            'eliminata. Gli allenamenti già fatti restano.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Usa il profilo Ali'),
            ),
          ],
        ),
      );
      if (!(ok ?? false)) return;
    }
    await saveProgram(ref, aliProgram.withSource(aliProgram.describe()));
    UiFeedback.instance.play(UiSound.success);
    if (!mounted) return;
    setState(() => _editing = false);
    await showAliSetup(context, ref);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminare la scheda?'),
        content: const Text(
          'Torni agli allenamenti preparati dall\'app. Gli allenamenti già '
          'fatti restano.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (ok ?? false) await saveProgram(ref, null);
  }

  @override
  Widget build(BuildContext context) {
    final program = ref.watch(myProgramProvider).value;
    final aiReady = ref.watch(aiSettingsProvider).value?.provider != null;
    final editing = _editing || program == null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('La mia scheda'),
        actions: [
          if (program != null && !editing) ...[
            IconButton(
              tooltip: 'Modifica la scheda',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => setState(() {
                _text.text = program.source;
                _editing = true;
              }),
            ),
            IconButton(
              tooltip: 'Elimina la scheda',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
          ],
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          // Passando dal testo alla scheda si riparte dall'inizio.
          key: ValueKey(editing),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: editing
              ? _editor(context, aiReady, canCancel: program != null)
              : _program(context, program),
        ),
      ),
    );
  }

  List<Widget> _editor(
    BuildContext context,
    bool aiReady, {
    required bool canCancel,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return [
      if (!canCancel) ...[
        AliProfileCard(onUse: _useAli),
        const SectionTitle('Oppure scrivi la tua'),
      ],
      Text(
        'Ti alleni già con una tua scheda? Scrivila o incollala qui, come '
        'vuoi: giorni, esercizi, serie, ripetizioni, recuperi. L\'AI la '
        'trasforma negli esercizi dell\'app (con le figurine e il timer) e '
        'la segui giorno per giorno. Pesi e macchine diventano l\'esercizio '
        'a corpo libero più simile.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _text,
        minLines: 8,
        maxLines: 20,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'La tua scheda',
          alignLabelWithHint: true,
          hintText:
              'Es.\nLunedì - Spinta: push-up 4x12, dip 3x10, pike push-up '
              '3x8, plank 3x45s\nMercoledì - Tirata: trazioni 5x6, '
              'australian 3x12, curl con asciugamano 3x15\nVenerdì - '
              'Gambe: squat bulgaro 4x10, pistol assistito 3x6, '
              'polpacci 4x20',
        ),
      ),
      const SizedBox(height: 12),
      if (!aiReady)
        OutlinedButton.icon(
          icon: const Icon(Icons.key_outlined),
          label: const Text('Prima collega l\'AI (gratis)'),
          onPressed: () => context.push(Routes.aiSettings),
        )
      else
        FilledButton.icon(
          icon: _busy
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_awesome),
          label: const Text('Trasforma con l\'AI'),
          onPressed: _busy ? null : _read,
        ),
      if (canCancel) ...[
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy ? null : () => setState(() => _editing = false),
          child: const Text('Annulla'),
        ),
      ],
      if (_error != null) ...[
        const SizedBox(height: 12),
        Text(_error!, style: TextStyle(color: scheme.error)),
      ],
    ];
  }

  List<Widget> _program(BuildContext context, MyProgram? program) {
    if (program == null) return const [];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = ref.watch(todayProvider).weekday;
    final isAli = isAliProgram(program);
    return [
      Text(program.name, style: theme.textTheme.headlineSmall),
      const SizedBox(height: 4),
      Text(
        'Gli allenamenti della tua scheda contano per la streak e i punti, '
        'ma non spostano i tuoi percorsi: le varianti le scegli tu.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      if (program.motto.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(
          program.motto,
          style: theme.textTheme.titleMedium?.copyWith(color: scheme.primary),
        ),
      ],
      if (program.notes.isNotEmpty) ...[
        const SizedBox(height: 12),
        DisciplineCard(
          color: scheme.secondaryContainer,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              for (final n in program.notes)
                Text(
                  '• $n',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
            ],
          ),
        ),
      ],
      for (final day in program.days) ...[
        SectionTitle(
          day.weekday == null
              ? day.name
              : '${day.name} · ${weekdayNames[day.weekday! - 1]}',
        ),
        DisciplineCard(
          color: day.weekday == today ? scheme.primaryContainer : null,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              for (final e in day.exercises)
                InkWell(
                  onTap: () => context.push(Routes.exercise(e.id)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.exercise!.name, style: theme.textTheme.titleSmall),
                      Text(
                        [
                          _setLabel(e),
                          if (e.original != null &&
                              e.original!.toLowerCase() !=
                                  e.exercise!.name.toLowerCase())
                            'nella scheda: ${e.original}',
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: Text('Inizia · circa ${day.toPlan().minutes} min'),
                onPressed: () => startProgramDay(context, day),
              ),
              if (day.minimum.isNotEmpty)
                OutlinedButton.icon(
                  icon: const Icon(Icons.timer_outlined),
                  label: Text(
                    'Versione minima · '
                    '${day.toPlan(short: true).minutes} min',
                  ),
                  onPressed: () => startProgramDay(context, day, short: true),
                ),
            ],
          ),
        ),
      ],
      if (program.guide.isNotEmpty) ...[
        const SectionTitle('Guida'),
        for (final g in program.guide)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _GuideTile(guide: g),
          ),
      ],
      const SizedBox(height: 12),
      if (isAli)
        OutlinedButton.icon(
          icon: const Icon(Icons.tune),
          label: const Text('Giorni e obiettivi cibo'),
          onPressed: () => showAliSetup(context, ref),
        )
      else
        AliProfileCard(onUse: _useAli),
    ];
  }
}

/// Un capitolo della guida, chiuso finché non lo tocchi.
class _GuideTile extends StatelessWidget {
  const _GuideTile({required this.guide});

  final ProgramGuide guide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DisciplineCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        title: Text(guide.title, style: theme.textTheme.titleMedium),
        shape: const Border(),
        collapsedShape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in guide.lines)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('• $line', style: theme.textTheme.bodyMedium),
            ),
        ],
      ),
    );
  }
}

/// Card di "Allenati" e "Oggi": porta alla tua scheda (o a crearla).
class MyProgramCard extends ConsumerWidget {
  const MyProgramCard({super.key, this.todayOnly = false});

  /// In "Oggi" si mostra solo se la scheda ha un giorno per oggi.
  final bool todayOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final program = ref.watch(myProgramProvider).value;
    final today = ref.watch(todayProvider);
    final day = program?.dayFor(today.weekday);
    if (todayOnly && day == null) return const SizedBox.shrink();

    final title = switch ((program, day)) {
      (null, _) => 'La mia scheda',
      (_, final ProgramDay d) => 'Oggi dalla tua scheda: ${d.name}',
      (final MyProgram p, null) => p.name,
    };
    final subtitle = switch ((program, day)) {
      (null, _) =>
        'Usa il profilo Ali, già pronto, oppure scrivi la tua: l\'AI la '
            'trasforma in allenamenti guidati',
      (_, final ProgramDay d) =>
        d.exercises.map((e) => e.exercise!.name).join(', '),
      (final MyProgram p, null) =>
        '${p.days.length} ${p.days.length == 1 ? 'giorno' : 'giorni'} · '
            'tocca per sceglierne uno',
    };
    final row = Row(
      spacing: 14,
      children: [
        Icon(
          Icons.assignment_outlined,
          size: 36,
          color: scheme.onSecondaryContainer,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                ),
              ),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSecondaryContainer,
                ),
              ),
            ],
          ),
        ),
        if (day != null)
          IconButton.filled(
            tooltip: 'Inizia ${day.name}',
            icon: const Icon(Icons.play_arrow),
            onPressed: () => startProgramDay(context, day),
          )
        else
          Icon(Icons.chevron_right, color: scheme.onSecondaryContainer),
      ],
    );
    // Finché oggi non hai fatto l'allenamento: l'invito a cominciare dalla
    // versione minima.
    final done =
        (ref.watch(completionsProvider).value?[today] ?? 0) >=
        doneThreshold - 1e-9;
    final invite = day != null && day.minimum.isNotEmpty && !done;
    return PressScale(
      child: DisciplineCard(
        color: scheme.secondaryContainer,
        onTap: () => context.push(Routes.programs),
        child: !invite
            ? row
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  row,
                  if (program!.motto.isNotEmpty)
                    Text(
                      program.motto,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.surface,
                      foregroundColor: scheme.primary,
                    ),
                    icon: const Icon(Icons.timer_outlined),
                    label: Text(
                      'Solo ${day.toPlan(short: true).minutes} minuti',
                    ),
                    onPressed: () => startProgramDay(context, day, short: true),
                  ),
                ],
              ),
      ),
    );
  }
}
