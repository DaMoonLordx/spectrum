import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/legal/consent_checkbox.dart';
import '../../../../core/legal/legal_texts.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/pill_segments.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/spectrum_logo.dart';
import '../../../../core/routes/app_router.dart';
import 'confirm_email_page.dart';
import 'forgot_password_page.dart';
import 'mfa_code_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const _demo = [
    ('Administrador', 'admin@spectrum.com', 'Admin1234'),
    ('Cliente', 'cliente@spectrum.com', 'Cliente1234'),
    ('Operador', 'operador@spectrum.com', 'Operador1234'),
  ];

  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _auth = Injector.authController;
  bool _obscure = true;

  // El aviso se pide en cada dispositivo hasta aceptarlo (y otra vez si cambia la versión).
  late final bool _alreadyAccepted =
      Injector.store.readMap(StoreKeys.legalAccepted)?['version'] == LegalTexts.version;
  bool _accepted = false;
  bool _consentError = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final formOk = _formKey.currentState!.validate();
    final consentOk = _alreadyAccepted || _accepted;
    setState(() => _consentError = !consentOk);
    if (!formOk || !consentOk) return;

    var ok = await _auth.signIn(_emailCtrl.text, _passwordCtrl.text);
    if (!mounted) return;

    // Cuenta con verificación en dos pasos: falta el código de la app.
    if (!ok && _auth.pendingMfaFactorId != null) {
      final done = await AppNav.push<bool>(context, const MfaCodePage());
      if (!mounted) return;
      if (done != true) {
        await _auth.cancelMfa();
        return;
      }
      ok = true;
    }
    // Correo sin confirmar: se pide el código (y se envía uno nuevo).
    else if (!ok && _auth.pendingConfirmEmail != null) {
      final done = await AppNav.push<bool>(
          context, ConfirmEmailPage(email: _auth.pendingConfirmEmail!, sendCodeOnOpen: true));
      if (!mounted) return;
      if (done != true) return;
      ok = true;
    }

    if (ok) {
      Injector.store.writeJson(StoreKeys.legalAccepted, {'version': LegalTexts.version});
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_auth.error ?? 'No se pudo iniciar sesión')),
      );
    }
  }

  Future<void> _recover() async {
    final email = _emailCtrl.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    // Con Supabase: pantalla con código por correo y contraseña nueva.
    if (AppConfig.isConfigured) {
      final changed =
          await AppNav.push<bool>(context, ForgotPasswordPage(initialEmail: email));
      if (changed == true && mounted) {
        messenger.showSnackBar(const SnackBar(
            content: Text('Contraseña actualizada. Ya puedes iniciar sesión')));
      }
      return;
    }
    if (Validators.email(email) != null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Escribe tu correo arriba para enviarte las instrucciones')));
      return;
    }
    final ok = await _auth.recoverAccess(email);
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(
      content: Text(ok
          ? 'Si el correo existe, te enviamos instrucciones para recuperar tu acceso'
          : (_auth.error ?? 'No se pudo enviar el correo')),
    ));
  }

  void _fillDemo(String email, String password) {
    setState(() {
      _emailCtrl.text = email;
      _passwordCtrl.text = password;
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
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const GradientTitle('Spectrum'),
                  const SizedBox(height: 22),
                  const Text(
                    'Inicia sesión',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Entra para ver quién vibra en tu frecuencia.',
                    style: TextStyle(color: p.textMuted),
                  ),
                  const SizedBox(height: 22),
                  PillSegments<bool>(
                    options: const [true, false],
                    selected: false,
                    labelOf: (isRegister) =>
                        isRegister ? 'Crear cuenta' : 'Iniciar sesión',
                    onChanged: (isRegister) {
                      if (isRegister) {
                        Navigator.of(context)
                            .pushReplacementNamed(AppRoutes.register);
                      }
                    },
                  ),
                  const SizedBox(height: 22),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: Validators.email,
                    decoration:
                        const InputDecoration(labelText: 'Correo electrónico'),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordCtrl,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: Validators.password,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Mostrar' : 'Ocultar',
                        icon: Icon(_obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _recover,
                      child: const Text('¿Olvidaste tu contraseña?'),
                    ),
                  ),
                  if (!_alreadyAccepted)
                    ConsentCheckbox(
                      value: _accepted,
                      showError: _consentError,
                      onChanged: (v) => setState(() {
                        _accepted = v;
                        _consentError = false;
                      }),
                    ),
                  const SizedBox(height: 8),
                  ListenableBuilder(
                    listenable: _auth,
                    builder: (_, _) => GradientButton(
                      label: 'Iniciar sesión',
                      isLoading: _auth.isLoading,
                      onPressed: _submit,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context)
                          .pushReplacementNamed(AppRoutes.register),
                      child: const Text('¿No tienes cuenta? Crea una'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!AppConfig.isConfigured)
                  SpectrumCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Cuentas de prueba',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('Toca una para rellenar el formulario.',
                            style: TextStyle(color: p.textMuted, fontSize: 13)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final d in _demo)
                              ActionChip(
                                label: Text(d.$1),
                                onPressed: () => _fillDemo(d.$2, d.$3),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
