import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/code_field.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/spectrum_card.dart';

/// Segundo paso al iniciar sesión: el código de la app de autenticación.
/// Devuelve true si el código fue correcto (la persona ya entró).
class MfaCodePage extends StatefulWidget {
  const MfaCodePage({super.key});

  @override
  State<MfaCodePage> createState() => _MfaCodePageState();
}

class _MfaCodePageState extends State<MfaCodePage> {
  final _codeCtrl = TextEditingController();
  final _auth = Injector.authController;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Escribe los 6 dígitos del código');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await _auth.loginMfa(code);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      _codeCtrl.clear();
      setState(() {
        _busy = false;
        _error = _auth.error ?? 'Código incorrecto';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: 'Cancelar',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: p.gradient),
                    child: const Icon(Icons.shield_outlined, size: 46, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 22),
                const Text('Verificación en dos pasos',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  'Abre tu app de autenticación (Google Authenticator, Microsoft '
                  'Authenticator, Authy…) y escribe el código de Spectrum.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted),
                ),
                const SizedBox(height: 22),
                SpectrumCard(
                  radius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      CodeField(
                        controller: _codeCtrl,
                        autofocus: true,
                        onChanged: (_) {
                          if (_error != null) setState(() => _error = null);
                          if (_codeCtrl.text.length == 6 && !_busy) _verify();
                        },
                        onSubmitted: (_) => _verify(),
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
                  label: 'Verificar',
                  isLoading: _busy,
                  onPressed: _busy ? null : _verify,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
