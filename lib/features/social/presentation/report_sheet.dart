import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_dialogs.dart';
import '../../../core/widgets/gradient_button.dart';
import 'social_controller.dart';

/// Menú "Reportar / Bloquear" de una persona o de una de sus publicaciones.
/// [onBlocked] se llama si la persona quedó bloqueada (para cerrar pantallas).
Future<void> showPersonMenu(
  BuildContext context, {
  required String userId,
  required String userName,
  String? postId,
  VoidCallback? onBlocked,
}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) {
      final p = ctx.palette;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.flag_outlined, color: p.danger),
                title: Text(postId != null ? 'Reportar publicación' : 'Reportar a $userName'),
                subtitle: const Text('Lo revisa el equipo de moderación'),
                onTap: () => Navigator.pop(ctx, 'report'),
              ),
              ListTile(
                leading: Icon(Icons.block, color: p.danger),
                title: Text('Bloquear a $userName'),
                subtitle: const Text('No verán lo que publica el uno del otro'),
                onTap: () => Navigator.pop(ctx, 'block'),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (choice == null || !context.mounted) return;
  if (choice == 'report') {
    await showReportSheet(context, userId: userId, userName: userName, postId: postId);
  } else {
    await confirmAndBlock(context, userId: userId, userName: userName, onBlocked: onBlocked);
  }
}

/// Pide confirmación y bloquea a la persona.
Future<void> confirmAndBlock(
  BuildContext context, {
  required String userId,
  required String userName,
  VoidCallback? onBlocked,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showConfirmDialog(
    context,
    title: '¿Bloquear a $userName?',
    message: 'Dejarán de verse en el feed, el chat y las coincidencias. '
        'Puedes desbloquearla desde Ajustes → Privacidad → Bloqueados.',
    confirmLabel: 'Bloquear',
  );
  if (!ok) return;
  try {
    await Injector.socialHub.blockUser(userId);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Bloqueaste a $userName')));
    onBlocked?.call();
  } on SocialActionException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// Hoja para reportar: elige un motivo y, si quiere, agrega detalles.
Future<void> showReportSheet(
  BuildContext context, {
  required String userId,
  required String userName,
  String? postId,
  String? commentId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) =>
        _ReportSheet(userId: userId, userName: userName, postId: postId, commentId: commentId),
  );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet(
      {required this.userId, required this.userName, this.postId, this.commentId});

  final String userId;
  final String userName;
  final String? postId;
  final String? commentId;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  static const _reasons = [
    'Spam o publicidad',
    'Acoso o insultos',
    'Contenido sexual',
    'Violencia o amenazas',
    'Información falsa',
    'Otro motivo',
  ];

  String _reason = _reasons.first;
  final _details = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _sending = true);
    final extra = _details.text.trim();
    final text = extra.isEmpty ? _reason : '$_reason. $extra';
    try {
      final hub = Injector.socialHub;
      if (widget.commentId != null) {
        await hub.reportComment(widget.commentId!, text);
      } else if (widget.postId != null) {
        await hub.reportPost(widget.postId!, text);
      } else {
        await hub.reportUser(widget.userId, text);
      }
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            content: Text('Gracias, enviamos tu reporte al equipo de moderación')));
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  widget.commentId != null
                      ? 'Reportar comentario'
                      : widget.postId != null
                          ? 'Reportar publicación'
                          : 'Reportar a ${widget.userName}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('¿Qué pasó? Moderación lo revisará.',
                  style: TextStyle(color: p.textMuted)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in _reasons)
                    ChoiceChip(
                      label: Text(r),
                      selected: _reason == r,
                      onSelected: (_) => setState(() => _reason = r),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _details,
                maxLines: 3,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Detalles (opcional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 8),
              GradientButton(
                label: 'Enviar reporte',
                isLoading: _sending,
                onPressed: _send,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
