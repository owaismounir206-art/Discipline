// Discipline — app di calisthenics libera e gratuita.
// Copyright (C) 2026 Discipline contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/widgets/common.dart';
import '../../profile/data/profile_repository.dart';
import '../../workout/data/today_plan.dart';
import '../data/food_repository.dart';
import '../data/food_state.dart';
import '../domain/foods.dart';
import '../domain/nutrition.dart';
import '../food_screen.dart';
import '../../../core/feedback/ui_feedback.dart';

const disclaimer =
    'Valori stimati da peso, altezza, età e attività. Non sostituiscono il '
    'parere di un nutrizionista.';

/// Consigli alimentari (design "Nutrizione").
class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key});

  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  /// Pasto e piatti di quando hai aperto la pagina: aggiungendone uno la
  /// lista non si rimescola sotto il dito (e "Aggiunto" resta sul piatto
  /// giusto, pronto per annullare).
  (Meal, List<Recipe>)? _frozen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final body = ref.watch(bodyProfileProvider).value;
    final targets = ref.watch(targetsProvider);
    final totals = ref.watch(todayTotalsProvider);
    final live = ref.watch(recommendationsProvider);
    if (_frozen == null && live.isNotEmpty) {
      _frozen = (ref.read(nextMealProvider), live);
    }
    final frozen = _frozen;
    final Meal meal;
    final List<Recipe> suggestions;
    if (frozen != null) {
      (meal, suggestions) = frozen;
    } else {
      meal = ref.watch(nextMealProvider);
      suggestions = live;
    }
    final days = ref.watch(athleteProfileProvider).value?.trainingDays.length;

    if (body == null || targets == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Consigli per te')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: [
                const Text(
                  'Per i consigli servono i tuoi dati: peso, altezza, età e '
                  'obiettivo.',
                  textAlign: TextAlign.center,
                ),
                FilledButton(
                  onPressed: () => context.push(Routes.bodyData),
                  child: const Text('Inserisci i tuoi dati'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final proteinLeft = (targets.protein - totals.protein).round();
    final kcalLeft = (targets.kcal - totals.kcal).round();
    final onBody = scheme.onPrimaryContainer;
    final how = targets.manual
        ? 'Calorie e proteine le hai scelte tu. Consumo stimato: '
              '${thousands(targets.tdee)} kcal'
        : 'Basale ${thousands(targets.bmr)} kcal × '
              '${_n(targets.activity.factor, 3)} '
              '(${targets.activity.label.toLowerCase()}) '
              '${body.goal.kcalDelta >= 0 ? '+' : '−'} '
              '${body.goal.kcalDelta.abs()} kcal';
    final perKg = targets.manual
        ? targets.protein / body.weightKg
        : body.proteinPerKg;

    Widget bodyValue(String label, String value) => DisciplineCard(
      color: scheme.surface.withValues(alpha: 0.7),
      radius: 16,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: onBody)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: onBody,
              ),
            ),
          ),
        ],
      ),
    );

    Widget need(String label, String value, String sub) => DisciplineCard(
      color: scheme.surfaceContainer,
      radius: 16,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          Text(
            sub,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Consigli per te')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            DisciplineCard(
              color: scheme.primaryContainer,
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              semanticsLabel: 'Il tuo corpo',
              child: Column(
                spacing: 12,
                // Il Wrap e le celle prendono tutta la larghezza della card.
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Obiettivo',
                            style: TextStyle(fontSize: 13, color: onBody),
                          ),
                          Text(
                            targets.manual ? 'Scelto da te' : body.goal.label,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: onBody,
                            ),
                          ),
                        ],
                      ),
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          backgroundColor: scheme.surface,
                          foregroundColor: scheme.primary,
                          minimumSize: const Size(0, 40),
                        ),
                        onPressed: () => context.push(Routes.bodyData),
                        child: const Text('Modifica'),
                      ),
                    ],
                  ),
                  _TwoByTwo(
                    children: [
                      bodyValue('Peso', '${_n(body.weightKg)} kg'),
                      bodyValue('Altezza', '${body.heightCm.round()} cm'),
                      bodyValue('Età', '${body.age}'),
                      bodyValue('Allenam.', '${days ?? 0}/sett.'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionTitle('Il tuo fabbisogno giornaliero'),
            const SizedBox(height: 10),
            _TwoByTwo(
              children: [
                need('Calorie', thousands(targets.kcal), 'kcal'),
                need(
                  'Proteine',
                  '${targets.protein.round()} g',
                  '${_n(perKg)} g/kg',
                ),
                need(
                  'Carbo',
                  '${targets.carbs.round()} g',
                  '${targets.carbsPercent}%',
                ),
                need(
                  'Grassi',
                  '${targets.fat.round()} g',
                  '${targets.fatPercent}%',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '$how '
              '· zuccheri aggiunti al massimo ${targets.sugarMax.round()} g.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (targets.raisedToBmr) ...[
              const SizedBox(height: 8),
              DisciplineCard(
                color: scheme.tertiaryContainer,
                radius: 16,
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Non scendiamo mai sotto il tuo metabolismo basale: '
                  'l\'obiettivo è stato alzato a ${thousands(targets.bmr)} kcal.',
                  style: TextStyle(color: scheme.onTertiaryContainer),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SectionTitle('Per ${meal.label.toLowerCase()}'),
            const SizedBox(height: 4),
            Text(
              kcalLeft <= 0
                  ? 'Hai raggiunto le calorie di oggi.'
                  : proteinLeft > 0
                  ? 'Ti mancano $proteinLeft g di proteine e '
                        '${thousands(kcalLeft)} kcal'
                  : 'Proteine raggiunte · restano ${thousands(kcalLeft)} kcal',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (body.halal) ...[
              const SizedBox(height: 4),
              Text(
                'Halal: usa pollo, tacchino e manzo solo se marcati halal; '
                'altrimenti pesce, uova, latticini o legumi.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 10),
            if (suggestions.isEmpty)
              Text(
                'Nessun piatto della lista rientra nelle calorie rimaste o '
                'nelle tue preferenze.',
                style: theme.textTheme.bodyMedium,
              ),
            for (final r in suggestions) ...[
              _RecipeCard(key: ValueKey(r.name), recipe: r, meal: meal),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            Text(
              disclaimer,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _n(double v, [int digits = 1]) {
  final text = v == v.roundToDouble()
      ? v.round().toString()
      : v.toStringAsFixed(digits).replaceFirst(RegExp(r'0+$'), '');
  return text.replaceAll('.', ',');
}

/// Celle in griglia 2x2: a 320 px ogni cella resta larga abbastanza per il testo.
class _TwoByTwo extends StatelessWidget {
  const _TwoByTwo({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      for (var i = 0; i < children.length; i += 2)
        IntrinsicHeight(
          child: Row(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              Expanded(
                child: i + 1 < children.length
                    ? children[i + 1]
                    : const SizedBox(),
              ),
            ],
          ),
        ),
    ],
  );
}

class _RecipeCard extends ConsumerStatefulWidget {
  const _RecipeCard({super.key, required this.recipe, required this.meal});

  final Recipe recipe;
  final Meal meal;

  @override
  ConsumerState<_RecipeCard> createState() => _RecipeCardState();
}

class _RecipeCardState extends ConsumerState<_RecipeCard> {
  int? _entryId;
  var _saving = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final r = widget.recipe;
    final added = _entryId != null;
    return DisciplineCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                r.tags.first,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
              Text(r.name, style: theme.textTheme.titleMedium),
              Text(
                r.summary,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          added
              ? FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          await ref
                              .read(foodRepositoryProvider)
                              .deleteEntry(_entryId!);
                          if (!mounted) return;
                          setState(() {
                            _entryId = null;
                            _saving = false;
                          });
                        },
                  child: const Text('Aggiunto'),
                )
              : OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          final id = await ref
                              .read(foodRepositoryProvider)
                              .addEntry(
                                date: ref.read(todayProvider),
                                meal: widget.meal,
                                food: r.toFoodItem(),
                                grams: r.grams,
                                now: ref.read(clockProvider)(),
                              );
                          UiFeedback.instance.play(UiSound.success);
                          if (!mounted) return;
                          setState(() {
                            _entryId = id;
                            _saving = false;
                          });
                        },
                  child: const Text('Aggiungi'),
                ),
        ],
      ),
    );
  }
}
