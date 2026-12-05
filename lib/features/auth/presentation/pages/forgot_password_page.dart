import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/code_field.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../domain/failures/auth_exception.dart';

/// "Olvidé mi contraseña": 1) correo → 2) código que llega al correo y
/// contraseña nueva → 3) (solo si tiene dos pasos) código de la app.
/// Devuelve true si la contraseña quedó cambiada.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

enum _Step { email, code, mfa }

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailKey = GlobalKey<FormState>();
  final _resetKey = GlobalKey<FormState>();
  late final _emailCtrl = TextEditingController(text: widget.initialEmail);
  final _codeCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _mfaCtrl = TextEditingController();
  final _repo = Injector.authRepository;

  _Step _step = _Step.email;
  String? _factorId;
  bool _busy = false;
  bool _hidePass = true;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _mfaCtrl.dispose();
    super.dispose();
  }

  /// Ejecuta un paso y muestra el error si falla.
  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('Recuperar contraseña: $e');
      if (mounted) setState(() => _error = 'Ocurrió un error inesperado. Inténtalo de nuevo');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    if (!_emailKey.currentState!.validate()) return;
    await _run(() async {
      await _repo.recoverAccess(_emailCtrl.text.trim());
      if (!mounted) return;
      setState(() => _step = _Step.code);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Si el correo existe, te enviamos un código')));
    });
  }

  Future<void> _reset() async {
    if (!_resetKey.currentState!.validate()) return;
    final emailCode = _codeCtrl.text.trim().length;
    if (emailCode < 6 || emailCode > 8) {
      setState(() => _error = 'Escribe el código completo que llegó a tu correo');
      return;
    }
    await _run(() async {
      final factor = await _repo.resetPassword(
        email: _emailCtrl.text.trim(),
        code: _codeCtrl.text,
        newPassword: _passCtrl.text,
      );
      if (!mounted) return;
      if (factor != null) {
        setState(() {
          _factorId = factor;
          _step = _Step.mfa;
        });
      } else {
        Navigator.of(context).pop(true);
      }
    });
  }

  Future<void> _finishWithMfa() async {
    if (_mfaCtrl.text.trim().length != 6) {
      setState(() => _error = 'Escribe los 6 dígitos del código');
      return;
    }
    await _run(() async {
      await _repo.finishPasswordReset(
        factorId: _factorId!,
        code: _mfaCtrl.text,
        newPassword: _passCtrl.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    });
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
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: p.gradient),
                    child: Icon(
                      switch (_step) {
                        _Step.email => Icons.lock_reset,
                        _Step.code => Icons.mark_email_read_outlined,
                        _Step.mfa => Icons.shield_outlined,
                      },
                      size: 42,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  switch (_step) {
                    _Step.email => 'Recupera tu contraseña',
                    _Step.code => 'Crea una contraseña nueva',
                    _Step.mfa => 'Un paso más',
                  },
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  switch (_step) {
                    _Step.email =>
                      'Escribe el correo de tu cuenta y te enviaremos un código.',
                    _Step.code =>
                      'Escribe el código que llegó a ${_emailCtrl.text.trim()} y elige tu nueva contraseña.',
                    _Step.mfa =>
                      'Tu cuenta tiene verificación en dos pasos. Escribe el código de tu app de autenticación.',
                  },
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted),
                ),
                const SizedBox(height: 22),
                SpectrumCard(
                  radius: 24,
                  padding: const EdgeInsets.all(20),
                  child: switch (_step) {
                    _Step.email => _emailForm(),
                    _Step.code => _resetForm(),
                    _Step.mfa => CodeField(
                        controller: _mfaCtrl,
                        autofocus: true,
                        onSubmitted: (_) => _finishWithMfa(),
                      ),
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.danger)),
                ],
                const SizedBox(height: 18),
                GradientButton(
                  label: switch (_step) {
                    _Step.email => 'Enviar código',
                    _Step.code => 'Cambiar contraseña',
                    _Step.mfa => 'Verificar y cambiar',
                  },
                  isLoading: _busy,
                  onPressed: _busy
                      ? null
                      : switch (_step) {
                          _Step.email => _sendCode,
                          _Step.code => _reset,
                          _Step.mfa => _finishWithMfa,
                        },
                ),
                if (_step == _Step.code)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _step = _Step.email;
                              _error = null;
                            }),
                    child: const Text('Usar otro correo o pedir un código nuevo'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _emailForm() => Form(
        key: _emailKey,
        child: TextFormField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          autofocus: widget.initialEmail.isEmpty,
          validator: Validators.email,
          onFieldSubmitted: (_) => _sendCode(),
          decoration: const InputDecoration(labelText: 'Correo electrónico'),
        ),
      );

  Widget _resetForm() => Form(
        key: _resetKey,
        child: Column(
          children: [
            CodeField(controller: _codeCtrl, autofocus: true, maxLength: 8),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passCtrl,
              obscureText: _hidePass,
              validator: Validators.password,
              decoration: InputDecoration(
                labelText: 'Nueva contraseña',
                helperText: 'Mínimo 8 caracteres y un número',
                suffixIcon: IconButton(
                  icon: Icon(_hidePass ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _hidePass = !_hidePass),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmCtrl,
              obscureText: _hidePass,
              validator: (v) => Validators.confirmPassword(v, _passCtrl.text),
              decoration: const InputDecoration(labelText: 'Confirmar contraseña'),
            ),
          ],
        ),
      );
}
