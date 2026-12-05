import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/spectrum_card.dart';

/// Historial de reportes ya moderados (guardado en el dispositivo).
class OperatorHistoryPage extends StatelessWidget {
  const OperatorHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final controller = Injector.moderation;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = controller.history;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(
                title: 'Historial',
                subtitle: '${items.length} reportes moderados',
              ),
              const SizedBox(height: 12),
              Expanded(
                child: items.isEmpty
                    ? const EmptyState(
                        icon: Icons.history,
                        title: 'Sin historial',
                        message:
                            'Cuando resuelvas o descartes un reporte aparecerá aquí.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) {
                          final r = items[i];
                          return SpectrumCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16)),
                                const SizedBox(height: 4),
                                Text('Reportado: ${r.reportedUser}',
                                    style: TextStyle(
                                        color: p.highlight, fontSize: 13)),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: p.accent.withAlpha(50),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(r.action,
                                      style: const TextStyle(fontSize: 13)),
                                ),
                                if (r.notes.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(r.notes,
                                      style: TextStyle(color: p.textMuted)),
                                ],
                                const SizedBox(height: 8),
                                Text(
                                  '${r.resolvedBy} · ${Formatters.timeAgo(r.resolvedAt)}',
                                  style: TextStyle(
                                      color: p.textMuted, fontSize: 12),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
