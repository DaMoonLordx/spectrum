import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/code_field.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/spectrum_card.dart';

/// Después de crear la cuenta: se escribe el código de 6 dígitos que llegó al
/// correo. Si se confirma, la persona queda dentro (la pantalla devuelve true).
class ConfirmEmailPage extends StatefulWidget {
  const ConfirmEmailPage({super.key, required this.email, this.sendCodeOnOpen = false});

  final String email;

  /// true cuando se llega desde "iniciar sesión" con un correo sin confirmar:
  /// se envía un código nuevo al abrir.
  final bool sendCodeOnOpen;

  @override
  State<ConfirmEmailPage> createState() => _ConfirmEmailPageState();
}

class _ConfirmEmailPageState extends State<ConfirmEmailPage> {
  static const _cooldown = 60;

  final _codeCtrl = TextEditingController();
  final _auth = Injector.authController;
  Timer? _timer;
  int _seconds = 0;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.sendCodeOnOpen) _resend(quiet: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final code = _codeCtrl.text.trim();
    if (code.length < 6 || code.length > 8) {
      setState(() => _error = 'Escribe el código completo que llegó a tu correo');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await _auth.confirmEmail(widget.email, code);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = _auth.error ?? 'No se pudo confirmar el correo';
      });
    }
  }

  Future<void> _resend({bool quiet = false}) async {
    if (_seconds > 0) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await _auth.resendConfirmation(widget.email);
    if (!mounted) return;
    if (ok) {
      setState(() => _seconds = _cooldown);
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted || _seconds <= 1) {
          t.cancel();
          if (mounted) setState(() => _seconds = 0);
        } else {
          setState(() => _seconds--);
        }
      });
    }
    if (!quiet || !ok) {
      messenger.showSnackBar(SnackBar(
        content: Text(ok
            ? 'Te enviamos un código nuevo'
            : (_auth.error ?? 'No se pudo enviar el código')),
      ));
    }
  }

  Widget _step(BuildContext context, int n, String text) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: p.gradient),
            child: Text('$n',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: 'Volver',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: p.gradient,
                      boxShadow: [
                        BoxShadow(
                          color: p.highlight.withValues(alpha: 0.35),
                          blurRadius: 28,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(Icons.mark_email_read_outlined,
                        size: 46, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 22),
                const Text('Revisa tu correo',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    style: TextStyle(color: p.textMuted, fontSize: 15),
                    children: [
                      const TextSpan(text: 'Enviamos un código a\n'),
                      TextSpan(
                        text: widget.email,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                SpectrumCard(
                  radius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _step(context, 1, 'Abre el correo de Spectrum'),
                      _step(context, 2, 'Copia el código del mensaje'),
                      _step(context, 3, 'Escríbelo aquí abajo'),
                      const SizedBox(height: 6),
                      CodeField(
                        controller: _codeCtrl,
                        autofocus: true,
                        maxLength: 8,
                        onChanged: (_) {
                          if (_error != null) setState(() => _error = null);
                          if (_codeCtrl.text.length == 8 && !_busy) _confirm();
                        },
                        onSubmitted: (_) => _confirm(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(_error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.danger)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                GradientButton(
                  label: 'Confirmar',
                  isLoading: _busy,
                  onPressed: _busy ? null : _confirm,
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _seconds > 0 ? null : _resend,
                  child: Text(_seconds > 0
                      ? 'Reenviar código en ${_seconds}s'
                      : '¿No te llegó? Reenviar código'),
                ),
                Text(
                  'Si no lo ves, revisa tu carpeta de spam o correo no deseado.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
