import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/confirm_dialogs.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/single_choice_chips.dart';
import '../../../client/domain/entities/client_entities.dart';
import '../../domain/entities/dashboard_entities.dart';

/// Lista de trivias publicadas (Admin): ve la respuesta correcta y puede eliminar.
class TriviaListPage extends StatefulWidget {
  const TriviaListPage({super.key});

  @override
  State<TriviaListPage> createState() => _TriviaListPageState();
}

class _TriviaListPageState extends State<TriviaListPage> {
  GameType? _filter;

  @override
  Widget build(BuildContext context) {
    final controller = Injector.triviaController;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final all = controller.items;
        final items = _filter == null
            ? all
            : all.where((t) => t.game == _filter!.name).toList();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(
                title: 'Trivias publicadas',
                subtitle: '${all.length} preguntas en el banco',
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    PillChip(
                      label: 'Todos',
                      selected: _filter == null,
                      onTap: () => setState(() => _filter = null),
                    ),
                    for (final g in GameType.values) ...[
                      const SizedBox(width: 8),
                      PillChip(
                        label: g.title,
                        selected: _filter == g,
                        onTap: () => setState(() => _filter = g),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: controller.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : items.isEmpty
                        ? const EmptyState(
                            icon: Icons.quiz_outlined,
                            title: 'No hay trivias',
                            message:
                                'Crea la primera desde la pestaña Nueva.',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 16),
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, i) =>
                                _TriviaCard(trivia: items[i]),
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TriviaCard extends StatelessWidget {
  const _TriviaCard({required this.trivia});

  final TriviaQuestion trivia;

  static const _letters = ['A', 'B', 'C', 'D'];

  Future<void> _delete(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: '¿Eliminar pregunta?',
      message: 'Dejará de aparecer en el minijuego de trivia.',
      confirmLabel: 'Eliminar',
    );
    if (!ok || !context.mounted) return;
    await Injector.triviaController.remove(trivia.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pregunta eliminada')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SpectrumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: p.field,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(trivia.difficulty,
                    style: const TextStyle(fontSize: 13)),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: p.accent.withAlpha(50),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                    (GameType.tryFromName(trivia.game) ?? GameType.trivia).title,
                    style: const TextStyle(fontSize: 13)),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Eliminar',
                icon: Icon(Icons.delete_outline, color: p.danger),
                onPressed: () => _delete(context),
              ),
            ],
          ),
          Text(trivia.question,
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          for (var i = 0; i < trivia.options.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: p.field,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: i == trivia.correctIndex
                      ? p.highlight
                      : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: p.accent,
                    child: Text(_letters[i],
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: p.onAccent)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(trivia.options[i])),
                  if (i == trivia.correctIndex)
                    Icon(Icons.check_circle, color: p.highlight, size: 20),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
