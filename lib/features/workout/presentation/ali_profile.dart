// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/utils/local_date.dart';
import '../../../core/widgets/common.dart';
import '../../food/data/food_repository.dart';
import '../../food/data/food_state.dart';
import '../../food/domain/nutrition.dart';
import '../../food/food_screen.dart' show thousands;
import '../../food/presentation/body_data_screen.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/athlete_profile.dart';
import '../../streak/data/reminders.dart';
import '../domain/ali_program.dart';

/// Card del profilo Ali, già pronto: funziona offline e senza AI.
class AliProfileCard extends StatelessWidget {
  const AliProfileCard({super.key, required this.onUse});

  final Future<void> Function() onUse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = scheme.onPrimaryContainer;
    return DisciplineCard(
      color: scheme.primaryContainer,
      semanticsLabel: 'Profilo Ali',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 14,
            children: [
              Icon(Icons.sports_mma_outlined, size: 36, color: fg),
              Expanded(
                child: Text(
                  'Profilo Ali',
                  style: theme.textTheme.titleLarge?.copyWith(color: fg),
                ),
              ),
            ],
          ),
          Text(
            'Boxe a vuoto, corsa, forza a corpo libero e postura: 6 giorni a '
            'settimana, senza attrezzi, senza internet e senza AI. Ogni giorno '
            'ha anche una versione da 10 minuti.',
            style: theme.textTheme.bodyMedium?.copyWith(color: fg),
          ),
          Text(
            aliProgram.motto,
            style: theme.textTheme.titleSmall?.copyWith(color: fg),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.check),
            label: const Text('Usa il profilo Ali'),
            onPressed: onUse,
          ),
          Text(
            'Ispirato allo stile di Muhammad Ali, non ufficiale.',
            style: theme.textTheme.bodySmall?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

/// Cosa hai scelto di cambiare con il profilo Ali.
typedef _AliChoices = ({bool days, bool food, bool halal});

/// Propone giorni della streak, obiettivi di cibo e consigli halal. Non
/// cambia niente finché non tocchi "Applica".
Future<void> showAliSetup(BuildContext context, WidgetRef ref) async {
  final profileRepo = ref.read(profileRepositoryProvider);
  final foodRepo = ref.read(foodRepositoryProvider);
  final reminders = ref.read(remindersProvider);
  final now = ref.read(clockProvider);
  // Si leggono dal database: gli stream potrebbero non essere ancora pronti.
  final profile = await profileRepo.loadProfile();
  final body = await foodRepo.watchBody().first;
  if (!context.mounted) return;

  final choices = await showModalBottomSheet<_AliChoices>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AliSetupSheet(profile: profile, body: body),
  );
  if (choices == null) return;

  if (choices.days && profile != null) {
    final updated = profile.copyWith(trainingDays: aliTrainingDays);
    await profileRepo.saveProfile(updated, LocalDate.fromDateTime(now()));
    try {
      await reminders.schedule(updated);
    } on Object {
      // Il promemoria è facoltativo: i giorni sono già salvati.
    }
  }
  if (!choices.food && !choices.halal) return;
  final suggestion = BodyDataSuggestion(
    targets: choices.food ? aliFoodTargets : null,
    halal: choices.halal,
  );
  if (body != null) {
    await foodRepo.saveBody(suggestion.applyTo(body));
  } else if (context.mounted) {
    // Senza età, peso e altezza non si possono salvare: li chiediamo.
    await context.push(Routes.bodyData, extra: suggestion);
  }
}

class _AliSetupSheet extends ConsumerStatefulWidget {
  const _AliSetupSheet({required this.profile, required this.body});

  final AthleteProfile? profile;
  final BodyProfile? body;

  @override
  ConsumerState<_AliSetupSheet> createState() => _AliSetupSheetState();
}

class _AliSetupSheetState extends ConsumerState<_AliSetupSheet> {
  /// Già impostati: la riga non serve.
  late final bool _askDays =
      widget.profile != null &&
      (widget.profile!.trainingDays.length != aliTrainingDays.length ||
          !widget.profile!.trainingDays.containsAll(aliTrainingDays));
  late final bool _askFood = widget.body?.manualTargets != aliFoodTargets;
  late final bool _askHalal = !(widget.body?.halal ?? false);

  /// Con un peso molto più basso le proteine proposte sarebbero troppe.
  late final bool _tooMuch =
      widget.body != null &&
      aliFoodTargets.protein > widget.body!.weightKg * proteinMaxPerKg;

  late bool _days = _askDays;
  late bool _food = _askFood && !_tooMuch;
  late bool _halal = _askHalal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final targets = ref.watch(targetsProvider);
    final nothing = !_askDays && !_askFood && !_askHalal;
    final kcal = thousands(aliFoodTargets.kcal);
    final current = targets == null
        ? 'Dopo ti chiediamo età, peso e altezza.'
        : 'Ora: ${thousands(targets.kcal)} kcal e '
              '${targets.protein.round()} g.';
    final fit = _tooMuch
        ? 'Sono pensati per circa 100 kg: per il tuo peso sono troppi.'
        : 'Sono pensati per circa 100 kg e li cambi quando vuoi.';

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Text('Completa il profilo Ali', style: theme.textTheme.titleLarge),
            Text(
              nothing
                  ? 'Giorni, obiettivi di cibo e consigli halal sono già '
                        'impostati.'
                  : 'La scheda è pronta. Queste sono proposte: cambia solo '
                        'quello che lasci spuntato.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (_askDays)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Streak da lunedì a sabato'),
                subtitle: Text(
                  'Ora: ${trainingDaysLabel(widget.profile!.trainingDays)}. '
                  'Vale da domani e la tua streak resta.',
                ),
                value: _days,
                onChanged: (v) => setState(() => _days = v ?? false),
              ),
            if (_askFood)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Obiettivi cibo: circa $kcal kcal e '
                  '${aliFoodTargets.protein} g di proteine',
                ),
                subtitle: Text('$current $fit'),
                value: _food,
                onChanged: (v) => setState(() => _food = v ?? false),
              ),
            if (_askHalal)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Consigli halal'),
                subtitle: const Text(
                  'Niente maiale né alcol, carne solo se marcata halal. Vale '
                  'anche per l\'AI, se la usi.',
                ),
                value: _halal,
                onChanged: (v) => setState(() => _halal = v ?? false),
              ),
            Text(
              'Stime generali: non sostituiscono un medico o un '
              'nutrizionista.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            if (nothing)
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Chiudi'),
              )
            else
              OverflowBar(
                alignment: MainAxisAlignment.end,
                spacing: 8,
                overflowSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Non ora'),
                  ),
                  FilledButton(
                    onPressed: _days || _food || _halal
                        ? () => Navigator.pop(context, (
                            days: _days,
                            food: _food,
                            halal: _halal,
                          ))
                        : null,
                    child: const Text('Applica'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
