// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/common.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../profile/data/profile_repository.dart';
import '../data/food_repository.dart';
import '../domain/nutrition.dart';

/// Obiettivi e preferenze proposti da un profilo di allenamento: si vedono
/// già impostati, ma valgono solo se tocchi "Salva".
@immutable
class BodyDataSuggestion {
  const BodyDataSuggestion({this.targets, this.halal = false});

  final ManualTargets? targets;
  final bool halal;

  BodyProfile applyTo(BodyProfile body) =>
      body.copyWith(manualTargets: targets, halal: halal ? true : null);
}

/// Dati del corpo, obiettivo, dieta e allergie.
class BodyDataScreen extends ConsumerStatefulWidget {
  const BodyDataScreen({super.key, this.suggestion});

  final BodyDataSuggestion? suggestion;

  @override
  ConsumerState<BodyDataScreen> createState() => _BodyDataScreenState();
}

class _BodyDataScreenState extends ConsumerState<BodyDataScreen> {
  var _body = const BodyProfile(
    sex: Sex.male,
    age: 25,
    weightKg: 70,
    heightCm: 175,
    goal: Goal.maintain,
  );
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _body = widget.suggestion?.applyTo(_body) ?? _body;
  }

  /// Passa agli obiettivi a mano partendo dalla stima attuale.
  void _setManual(bool on, int days) => setState(() {
    if (!on) {
      _body = _body.copyWith(automaticTargets: true);
      return;
    }
    final now = computeTargets(_body, trainingDays: days);
    _body = _body.copyWith(
      manualTargets: ManualTargets(
        kcal: (now.kcal / 50).round() * 50,
        protein: (now.protein / 5).round() * 5,
      ),
    );
  });

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(bodyProfileProvider).value;
    if (!_loaded && saved != null) {
      _body = widget.suggestion?.applyTo(saved) ?? saved;
      _loaded = true;
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final days =
        ref.watch(athleteProfileProvider).value?.trainingDays.length ?? 3;
    final auto = activityFromTrainingDays(days);
    final manual = _body.manualTargets;

    return Scaffold(
      appBar: AppBar(title: const Text('I tuoi dati')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              'Servono per stimare il tuo fabbisogno. Restano sul telefono.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            const SectionTitle('Sesso'),
            const SizedBox(height: 8),
            SlidingSegmented<Sex>(
              semanticsLabel: 'Sesso',
              segments: [
                for (final s in Sex.values) (value: s, label: s.label),
              ],
              selected: _body.sex,
              onChanged: (s) => setState(() => _body = _body.copyWith(sex: s)),
            ),
            const SizedBox(height: 16),
            ValueStepper(
              label: 'Età',
              value: _body.age,
              min: 14,
              max: 99,
              onChanged: (v) => setState(() => _body = _body.copyWith(age: v)),
            ),
            const SizedBox(height: 8),
            ValueStepper(
              label: 'Peso',
              value: _body.weightKg.round(),
              min: 35,
              max: 250,
              suffix: ' kg',
              onChanged: (v) => setState(
                () => _body = _body.copyWith(weightKg: v.toDouble()),
              ),
            ),
            const SizedBox(height: 8),
            ValueStepper(
              label: 'Altezza',
              value: _body.heightCm.round(),
              min: 120,
              max: 230,
              suffix: ' cm',
              onChanged: (v) => setState(
                () => _body = _body.copyWith(heightCm: v.toDouble()),
              ),
            ),
            const SizedBox(height: 16),
            const SectionTitle('Obiettivo'),
            const SizedBox(height: 8),
            RadioGroup<Goal>(
              groupValue: _body.goal,
              onChanged: (v) => setState(() => _body = _body.copyWith(goal: v)),
              child: Column(
                children: [
                  for (final g in Goal.values)
                    RadioListTile<Goal>(
                      value: g,
                      title: Text(g.label),
                      subtitle: Text(switch (g) {
                        Goal.cut => '−400 kcal al giorno',
                        Goal.maintain => 'Calorie pari al consumo',
                        Goal.bulk => '+300 kcal al giorno',
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const SectionTitle('Attività'),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _body.activity?.name ?? 'auto',
              onChanged: (v) => setState(
                () => _body = v == 'auto' || v == null
                    ? _body.copyWith(automaticActivity: true)
                    : _body.copyWith(activity: ActivityLevel.values.byName(v)),
              ),
              child: Column(
                children: [
                  RadioListTile<String>(
                    value: 'auto',
                    title: const Text('Automatica'),
                    subtitle: Text(
                      'Dai tuoi $days giorni di allenamento: '
                      '${auto.label.toLowerCase()}',
                    ),
                  ),
                  for (final a in ActivityLevel.values)
                    RadioListTile<String>(
                      value: a.name,
                      title: Text(a.label),
                      subtitle: Text(a.description),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const SectionTitle('Calorie e proteine'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Le scelgo io'),
              subtitle: const Text(
                'Al posto della stima dell\'app. Le calorie non scendono mai '
                'sotto il metabolismo basale',
              ),
              value: manual != null,
              onChanged: (on) => _setManual(on, days),
            ),
            if (manual != null) ...[
              const SizedBox(height: 8),
              ValueStepper(
                label: 'Calorie',
                value: manual.kcal,
                min: 1200,
                max: 6000,
                step: 50,
                onChanged: (v) => setState(
                  () => _body = _body.copyWith(
                    manualTargets: ManualTargets(
                      kcal: v,
                      protein: manual.protein,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ValueStepper(
                label: 'Proteine',
                value: manual.protein,
                min: 40,
                max: 350,
                step: 5,
                suffix: ' g',
                onChanged: (v) => setState(
                  () => _body = _body.copyWith(
                    manualTargets: ManualTargets(kcal: manual.kcal, protein: v),
                  ),
                ),
              ),
              if (manual.protein > _body.weightKg * proteinMaxPerKg) ...[
                const SizedBox(height: 8),
                Text(
                  'Per ${_body.weightKg.round()} kg sono tante: oltre '
                  '${(_body.weightKg * proteinMaxPerKg).round()} g al giorno '
                  'di solito non serve.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.error,
                  ),
                ),
              ],
            ] else ...[
              SectionTitle(
                'Proteine per kg',
                trailing: Text(
                  '${_body.proteinPerKg.toStringAsFixed(1).replaceAll('.', ',')} g/kg',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                  ),
                ),
              ),
              Slider(
                value: _body.proteinPerKg,
                min: proteinMinPerKg,
                max: proteinMaxPerKg,
                divisions: 6,
                label: _body.proteinPerKg.toStringAsFixed(1),
                onChanged: (v) =>
                    setState(() => _body = _body.copyWith(proteinPerKg: v)),
              ),
            ],
            const SizedBox(height: 8),
            const SectionTitle('Alimentazione'),
            const SizedBox(height: 8),
            SlidingSegmented<Diet>(
              semanticsLabel: 'Alimentazione',
              segments: [
                for (final d in Diet.values) (value: d, label: d.label),
              ],
              selected: _body.diet,
              onChanged: (d) => setState(() => _body = _body.copyWith(diet: d)),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Halal'),
              subtitle: const Text(
                'Niente maiale né alcol, carne solo se marcata halal. Vale per '
                'i consigli e per l\'AI',
              ),
              value: _body.halal,
              onChanged: (on) =>
                  setState(() => _body = _body.copyWith(halal: on)),
            ),
            const SizedBox(height: 16),
            const SectionTitle('Allergie e intolleranze'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in Allergen.values)
                  FilterChip(
                    label: Text(a.label),
                    selected: _body.allergies.contains(a),
                    onSelected: (on) => setState(
                      () => _body = _body.copyWith(
                        allergies: on
                            ? {..._body.allergies, a}
                            : ({..._body.allergies}..remove(a)),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: () async {
                await ref.read(foodRepositoryProvider).saveBody(_body);
                if (context.mounted) context.pop();
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }
}
