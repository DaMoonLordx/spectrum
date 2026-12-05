import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../domain/entities/dashboard_entities.dart';
import 'report_detail_page.dart';

/// Dashboard Operador: cola de reportes por moderar.
/// Lo resuelto se guarda y pasa al Historial.
class OperatorDashboardPage extends StatelessWidget {
  const OperatorDashboardPage({super.key});

  String get _operatorName => Injector.authController.user?.name ?? 'Operador';

  Future<void> _open(BuildContext context, ModerationReport report) async {
    final message = await AppNav.push<String>(
        context, ReportDetailPage(report: report));
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _dismiss(BuildContext context, ModerationReport r) async {
    try {
      await Injector.moderation.dismiss(r, operatorName: _operatorName);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('No se pudo descartar: $e')));
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Reporte descartado')));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final controller = Injector.moderation;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final reports = controller.pending;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(
                title: 'Reportes pendientes',
                subtitle: controller.isLoading
                    ? 'Cargando…'
                    : '${reports.length} por revisar · ${controller.history.length} resueltos',
              ),
              const SizedBox(height: 12),
              Expanded(
                child: controller.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : reports.isEmpty
                        ? EmptyState(
                            icon: Icons.verified_outlined,
                            title: 'Todo en orden',
                            message: 'No hay reportes pendientes. Buen trabajo.',
                            actionLabel: 'Buscar nuevos reportes',
                            onAction: controller.load,
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 16),
                            itemCount: reports.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, i) {
                              final report = reports[i];
                              return SpectrumCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(Icons.flag_outlined,
                                            color: p.danger, size: 20),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(report.title,
                                              style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700)),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text('Reportado: ${report.reportedUser}',
                                        style: TextStyle(
                                            color: p.highlight, fontSize: 13)),
                                    const SizedBox(height: 8),
                                    Text(report.reason,
                                        style: TextStyle(color: p.textMuted)),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton(
                                          onPressed: () =>
                                              _dismiss(context, report),
                                          child: const Text('Descartar'),
                                        ),
                                        const SizedBox(width: 8),
                                        FilledButton(
                                          onPressed: () =>
                                              _open(context, report),
                                          child: const Text('Revisar'),
                                        ),
                                      ],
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
