import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/geo/place_picker.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/confirm_dialogs.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/setting_tiles.dart';
import '../../../../core/widgets/sub_page.dart';
import '../widgets/language_picker.dart';
import 'two_factor_page.dart';

/// Propiedades de la cuenta: correo, teléfono, contraseña, idioma, región,
/// verificación en dos pasos y eliminación de la cuenta.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _settings = Injector.userSettings;
  late final TextEditingController _phoneCtrl;

  @override
  void initState() {
    super.initState();
    _phoneCtrl = TextEditingController(text: _settings.account.phone);
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _savePhone() {
    if (Validators.phoneOptional(_phoneCtrl.text) != null) return;
    _settings.updateAccount(
        _settings.account.copyWith(phone: _phoneCtrl.text.trim()));
  }

  Future<void> _pickRegion() async {
    final value = await pickCountry(context,
        selected: _settings.account.region, title: 'País o región');
    if (value == null) return;
    _settings.updateAccount(_settings.account.copyWith(region: value));
  }

  Future<void> _changePassword() async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const _ChangePasswordSheet(),
    );
    if (changed == true && mounted) {
      _settings.markPasswordUpdated();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Contraseña actualizada')),
      );
    }
  }

  Future<void> _deleteAccount() async {
    final auth = Injector.authController;
    final user = auth.user;
    if (user == null) return;
    final ok = await showConfirmDialog(
      context,
      title: '¿Eliminar tu cuenta?',
      message:
          'Se borrarán tu perfil, chats y récords de este dispositivo. No se puede deshacer.',
      confirmLabel: 'Continuar',
    );
    if (!ok || !mounted) return;

    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _PasswordDialog(),
    );
    if (password == null || !mounted) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await auth.deleteAccount(password);
    if (!deleted) {
      messenger.showSnackBar(
        SnackBar(content: Text(auth.error ?? 'No se pudo eliminar la cuenta')),
      );
      return;
    }
    await Injector.store.removeAll(StoreKeys.userKeys(user.id));
    navigator.pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = Injector.authController.user;
    return ListenableBuilder(
      listenable: _settings,
      builder: (context, _) {
        final account = _settings.account;
        final passwordUpdated = account.passwordUpdatedAt;
        return SubPage(
          title: 'Propiedades de la cuenta',
          bottom: Center(
            child: TextButton(
              onPressed: _deleteAccount,
              child: Text('Eliminar mi cuenta',
                  style: TextStyle(
                      color: p.danger,
                      fontSize: 17,
                      fontWeight: FontWeight.w800)),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Correo electrónico',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: user?.email ?? '',
                readOnly: true,
                enableInteractiveSelection: true,
              ),
              const SizedBox(height: 6),
              const MutedText('Verificado', size: 13),
              const SizedBox(height: 16),
              const Text('Teléfono',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Focus(
                onFocusChange: (hasFocus) {
                  if (!hasFocus) _savePhone();
                },
                child: TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  validator: Validators.phoneOptional,
                  onChanged: (_) => _savePhone(),
                  decoration: const InputDecoration(hintText: '+52 000 000 0000'),
                ),
              ),
              const SizedBox(height: 6),
              const MutedText('Opcional, para recuperar tu cuenta', size: 13),
              const SizedBox(height: 14),
              SettingTile(
                title: 'Contraseña',
                subtitle: passwordUpdated == null
                    ? 'Toca para cambiarla'
                    : 'Actualizada ${Formatters.timeAgo(passwordUpdated)}',
                onTap: _changePassword,
              ),
              const SizedBox(height: 12),
              SettingTile(
                title: 'Idioma',
                subtitle: languageLabel(account.language),
                onTap: () => pickLanguage(context),
              ),
              const SizedBox(height: 12),
              SettingTile(
                title: 'Región',
                subtitle: account.region,
                onTap: _pickRegion,
              ),
              const SizedBox(height: 12),
              SettingTile(
                title: 'Verificación en dos pasos',
                subtitle: account.twoFactor
                    ? 'Activada · código de tu app al iniciar sesión'
                    : 'Desactivada · toca para proteger tu cuenta',
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const TwoFactorPage())),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _mfaCtrl = TextEditingController();
  final _auth = Injector.authController;
  bool _saving = false;
  bool _needsCode = false; // la cuenta tiene verificación en dos pasos
  String? _error;

  @override
  void initState() {
    super.initState();
    Injector.authRepository.mfaFactorId().then((id) {
      if (mounted) setState(() => _needsCode = id != null);
    }).catchError((Object _) {});
  }

  @override
  void dispose() {
    _mfaCtrl.dispose();
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await _auth.changePassword(_currentCtrl.text, _newCtrl.text,
        mfaCode: _needsCode ? _mfaCtrl.text : null);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = _auth.error ?? 'No se pudo cambiar la contraseña';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          24, 24, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Cambiar contraseña',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _currentCtrl,
                obscureText: true,
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Ingresa tu contraseña actual'
                    : null,
                decoration:
                    const InputDecoration(labelText: 'Contraseña actual'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _newCtrl,
                obscureText: true,
                validator: Validators.password,
                decoration: const InputDecoration(
                  labelText: 'Nueva contraseña',
                  helperText: 'Mínimo 8 caracteres y un número',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: true,
                validator: (v) => Validators.confirmPassword(v, _newCtrl.text),
                decoration:
                    const InputDecoration(labelText: 'Confirmar contraseña'),
              ),
              if (_needsCode) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _mfaCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  validator: (v) => (v == null || v.trim().length != 6)
                      ? 'Escribe los 6 dígitos de tu app de verificación'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Código de verificación',
                    helperText: 'El de tu app de autenticación',
                    counterText: '',
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: TextStyle(color: p.danger)),
              ],
              const SizedBox(height: 18),
              GradientButton(
                label: 'Actualizar contraseña',
                isLoading: _saving,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_ctrl.text.isEmpty) {
      setState(() => _error = 'Ingresa tu contraseña');
      return;
    }
    Navigator.of(context).pop(_ctrl.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.palette.surface,
      title: const Text('Confirma tu contraseña'),
      content: TextField(
        controller: _ctrl,
        obscureText: true,
        autofocus: true,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(labelText: 'Contraseña', errorText: _error),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Eliminar cuenta')),
      ],
    );
  }
}
