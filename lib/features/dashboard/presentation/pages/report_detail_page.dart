import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/single_choice_chips.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/sub_page.dart';
import '../../domain/entities/dashboard_entities.dart';

/// Formulario del OPERADOR: decide qué hacer con un reporte y deja notas.
/// Al guardar, queda registrado en el historial y sale de la cola.
class ReportDetailPage extends StatefulWidget {
  const ReportDetailPage({super.key, required this.report});

  final ModerationReport report;

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  static const _actions = [
    'Advertir al usuario',
    'Retirar publicación',
    'Suspender 7 días',
    'Sin infracción',
  ];

  final _formKey = GlobalKey<FormState>();
  final _notesCtrl = TextEditingController();
  String _action = _actions.first;
  bool _saving = false;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await Injector.moderation.resolve(
        widget.report,
        action: _action,
        notes: _notesCtrl.text,
        operatorName: Injector.authController.user?.name ?? 'Operador',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar la resolución: $e')));
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop('Reporte resuelto: $_action');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final report = widget.report;
    return SubPage(
      title: 'Revisar reporte',
      bottom: GradientButton(
        label: 'Registrar resolución',
        isLoading: _saving,
        onPressed: _submit,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: double.infinity,
              child: SpectrumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(report.title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Reportado: ${report.reportedUser}',
                        style: TextStyle(color: p.highlight)),
                    const SizedBox(height: 8),
                    Text(report.reason, style: TextStyle(color: p.textMuted)),
                  ],
                ),
              ),
            ),
            const BlockTitle('Acción a tomar'),
            SingleChoiceChips<String>(
              options: _actions,
              selected: _action,
              onChanged: (v) => setState(() => _action = v),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 4,
              maxLength: 300,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (v) => Validators.minLength(v, 10, field: 'Las notas'),
              decoration: const InputDecoration(
                labelText: 'Notas de moderación',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
