import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/legal/consent_checkbox.dart';
import '../../../../core/legal/legal_texts.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/pill_segments.dart';
import '../../../../core/widgets/spectrum_logo.dart';
import '../../domain/entities/user_role.dart';
import '../../../../core/routes/app_router.dart';
import 'confirm_email_page.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _birthCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _auth = Injector.authController;

  DateTime? _birth;
  // El rol de las cuentas nuevas siempre es cliente; admin/operador los asigna un administrador.
  static const UserRole _role = UserRole.cliente;
  bool _acceptedTerms = false;
  bool _termsError = false;
  bool _obscure = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _birthCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickBirth() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1920),
      lastDate: now,
      helpText: 'Fecha de nacimiento',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _birth = picked;
      _birthCtrl.text = Formatters.date(picked);
    });
    _formKey.currentState?.validate();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final formOk = _formKey.currentState!.validate();
    setState(() => _termsError = !_acceptedTerms);
    if (!formOk || !_acceptedTerms) return;

    var ok = await _auth.signUp(
      name: _nameCtrl.text,
      email: _emailCtrl.text,
      password: _passwordCtrl.text,
      role: _role,
      birthDate: _birth!,
    );
    if (!mounted) return;

    // Cuenta nueva: al entrar por primera vez se muestra "conecta tu música".
    final confirmEmail = _auth.pendingConfirmEmail;
    if (ok || confirmEmail != null) {
      Injector.store.writeJson(StoreKeys.musicIntro(_emailCtrl.text), {'pending': true});
    }
    // La cuenta se creó pero falta confirmar el correo con el código de 6 dígitos.
    if (!ok && confirmEmail != null) {
      Injector.store.writeJson(StoreKeys.legalAccepted, {'version': LegalTexts.version});
      final done = await AppNav.push<bool>(context, ConfirmEmailPage(email: confirmEmail));
      if (!mounted) return;
      if (done != true) {
        // Si cierra la pantalla sin confirmar, podrá hacerlo al iniciar sesión.
        Navigator.of(context).pushReplacementNamed(AppRoutes.login);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Tu cuenta está creada. Inicia sesión para confirmar tu correo')));
        return;
      }
      ok = true;
    }

    if (ok) {
      Injector.store.writeJson(StoreKeys.legalAccepted, {'version': LegalTexts.version});
      // El router decide: cliente sin perfil → paso 2 de 3; otros → dashboard.
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_auth.error ?? 'No se pudo crear la cuenta')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const GradientTitle('Spectrum'),
                  const SizedBox(height: 22),
                  const Text(
                    'Crea tu cuenta',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 20),
                  PillSegments<bool>(
                    options: const [true, false],
                    selected: true,
                    labelOf: (isRegister) =>
                        isRegister ? 'Crear cuenta' : 'Iniciar sesión',
                    onChanged: (isRegister) {
                      if (!isRegister) {
                        Navigator.of(context)
                            .pushReplacementNamed(AppRoutes.login);
                      }
                    },
                  ),
                  const SizedBox(height: 20),
                  _label('Nombre completo'),
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: Validators.fullName,
                    decoration: const InputDecoration(hintText: 'Valeria Montes'),
                  ),
                  const SizedBox(height: 16),
                  _label('Correo electrónico'),
                  TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: Validators.email,
                    decoration:
                        const InputDecoration(hintText: 'valeria@correo.com'),
                  ),
                  const SizedBox(height: 16),
                  _label('Fecha de nacimiento'),
                  TextFormField(
                    controller: _birthCtrl,
                    readOnly: true,
                    onTap: _pickBirth,
                    validator: (_) => Validators.adult(_birth),
                    decoration: InputDecoration(
                      hintText: 'DD / MM / AAAA',
                      helperText: 'Debes ser mayor de 18 años',
                      suffixIcon: IconButton(
                        tooltip: 'Elegir fecha',
                        icon: const Icon(Icons.calendar_today_outlined),
                        onPressed: _pickBirth,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _label('Contraseña'),
                  TextFormField(
                    controller: _passwordCtrl,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.next,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: Validators.password,
                    decoration: InputDecoration(
                      helperText: 'Mínimo 8 caracteres y un número',
                      suffixIcon: IconButton(
                        tooltip: _obscure ? 'Mostrar' : 'Ocultar',
                        icon: Icon(_obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _label('Confirmar contraseña'),
                  TextFormField(
                    controller: _confirmCtrl,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    validator: (v) =>
                        Validators.confirmPassword(v, _passwordCtrl.text),
                  ),
                  const SizedBox(height: 12),
                  ConsentCheckbox(
                    value: _acceptedTerms,
                    showError: _termsError,
                    onChanged: (v) => setState(() {
                      _acceptedTerms = v;
                      _termsError = false;
                    }),
                  ),
                  const SizedBox(height: 16),
                  ListenableBuilder(
                    listenable: _auth,
                    builder: (_, _) => GradientButton(
                      label: 'Crear cuenta',
                      isLoading: _auth.isLoading,
                      onPressed: _submit,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context)
                          .pushReplacementNamed(AppRoutes.login),
                      child: const Text('¿Ya tienes cuenta? Inicia sesión'),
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

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );
}
