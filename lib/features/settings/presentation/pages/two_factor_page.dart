import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/code_field.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/sub_page.dart';
import '../../../auth/domain/failures/auth_exception.dart';
import '../../../auth/domain/repositories/auth_repository.dart';

/// Activa o desactiva la verificación en dos pasos con una app de autenticación
/// (Google Authenticator, Microsoft Authenticator, Authy…).
class TwoFactorPage extends StatefulWidget {
  const TwoFactorPage({super.key});

  @override
  State<TwoFactorPage> createState() => _TwoFactorPageState();
}

class _TwoFactorPageState extends State<TwoFactorPage> {
  final _repo = Injector.authRepository;
  final _settings = Injector.userSettings;
  final _codeCtrl = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  String? _factorId; // si no es null, los dos pasos están activos
  MfaEnrollment? _enrollment; // configuración en curso
  bool _disabling = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  /// Guarda en los ajustes si los dos pasos están activos (lo muestra Cuenta).
  void _syncSetting(bool on) {
    final account = _settings.account;
    if (account.twoFactor != on) _settings.updateAccount(account.copyWith(twoFactor: on));
  }

  Future<void> _load() async {
    if (!AppConfig.isConfigured) {
      setState(() => _loading = false);
      return;
    }
    try {
      final id = await _repo.mfaFactorId();
      if (!mounted) return;
      setState(() {
        _factorId = id;
        _loading = false;
      });
      _syncSetting(id != null);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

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
      debugPrint('Dos pasos: $e');
      if (mounted) setState(() => _error = 'Ocurrió un error inesperado. Inténtalo de nuevo');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() => _run(() async {
        final e = await _repo.mfaEnroll();
        if (!mounted) return;
        _codeCtrl.clear();
        setState(() => _enrollment = e);
      });

  Future<void> _confirmEnroll() async {
    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Escribe los 6 dígitos que muestra tu app');
      return;
    }
    await _run(() async {
      final e = _enrollment!;
      await _repo.mfaVerifyEnroll(factorId: e.factorId, code: code);
      if (!mounted) return;
      _codeCtrl.clear();
      setState(() {
        _factorId = e.factorId;
        _enrollment = null;
      });
      _syncSetting(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verificación en dos pasos activada')),
      );
    });
  }

  Future<void> _confirmDisable() async {
    final code = _codeCtrl.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Escribe los 6 dígitos que muestra tu app');
      return;
    }
    await _run(() async {
      await _repo.mfaDisable(factorId: _factorId!, code: code);
      if (!mounted) return;
      _codeCtrl.clear();
      setState(() {
        _factorId = null;
        _disabling = false;
      });
      _syncSetting(false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verificación en dos pasos desactivada')),
      );
    });
  }

  Widget _status(BuildContext context, {required bool on}) {
    final p = context.palette;
    return SpectrumCard(
      radius: 22,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: on ? p.gradient : null,
              color: on ? null : p.surface,
              border: on ? null : Border.all(color: p.border),
            ),
            child: Icon(on ? Icons.verified_user : Icons.shield_outlined,
                color: on ? Colors.white : p.textMuted),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(on ? 'Activada' : 'Desactivada',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(
                  on
                      ? 'Al iniciar sesión se pedirá un código de tu app.'
                      : 'Protege tu cuenta con un código extra al iniciar sesión.',
                  style: TextStyle(color: p.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SubPage(
      title: 'Verificación en dos pasos',
      child: _loading
          ? const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          : !AppConfig.isConfigured
              ? Text(
                  'La verificación en dos pasos necesita conexión con Supabase. '
                  'Corre la app con tus claves para usarla.',
                  style: TextStyle(color: p.textMuted),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _status(context, on: _factorId != null),
                    const SizedBox(height: 18),
                    if (_enrollment != null) ..._enrollSection(context, _enrollment!),
                    if (_enrollment == null && _factorId == null) ...[
                      Text(
                        'Necesitas una app de autenticación en tu celular, como Google '
                        'Authenticator, Microsoft Authenticator o Authy.',
                        style: TextStyle(color: p.textMuted),
                      ),
                      const SizedBox(height: 16),
                      GradientButton(
                        label: 'Activar',
                        isLoading: _busy,
                        onPressed: _busy ? null : _start,
                      ),
                    ],
                    if (_enrollment == null && _factorId != null) ..._enabledSection(context),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.danger)),
                    ],
                  ],
                ),
    );
  }

  List<Widget> _enrollSection(BuildContext context, MfaEnrollment e) {
    final p = context.palette;
    return [
      SpectrumCard(
        radius: 24,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('1. Escanea el código QR',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 4),
            Text('Abre tu app de autenticación, elige agregar cuenta y escanea.',
                style: TextStyle(color: p.textMuted)),
            const SizedBox(height: 14),
            Center(
              child: QrImageView(
                data: e.uri,
                size: 200,
                backgroundColor: Colors.white,
                padding: const EdgeInsets.all(10),
              ),
            ),
            const SizedBox(height: 12),
            Text('¿No puedes escanear? Escribe esta clave en tu app:',
                style: TextStyle(color: p.textMuted, fontSize: 13)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    e.secret,
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Copiar clave',
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: e.secret));
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Clave copiada')));
                  },
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text('2. Escribe el código que muestra tu app',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 10),
            CodeField(controller: _codeCtrl, onSubmitted: (_) => _confirmEnroll()),
          ],
        ),
      ),
      const SizedBox(height: 16),
      GradientButton(
        label: 'Confirmar y activar',
        isLoading: _busy,
        onPressed: _busy ? null : _confirmEnroll,
      ),
      TextButton(
        onPressed: _busy
            ? null
            : () => setState(() {
                  _enrollment = null;
                  _error = null;
                }),
        child: const Text('Cancelar'),
      ),
    ];
  }

  List<Widget> _enabledSection(BuildContext context) {
    final p = context.palette;
    if (!_disabling) {
      return [
        Text(
          'Si pierdes tu celular no podrás entrar con el código. Antes de cambiar de '
          'teléfono, desactiva esta opción y vuelve a activarla en el nuevo.',
          style: TextStyle(color: p.textMuted),
        ),
        const SizedBox(height: 16),
        OutlinedPillButton(
          label: 'Desactivar',
          color: p.danger,
          onPressed: _busy
              ? null
              : () => setState(() {
                    _disabling = true;
                    _error = null;
                    _codeCtrl.clear();
                  }),
        ),
      ];
    }
    return [
      SpectrumCard(
        radius: 24,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Escribe el código de tu app para desactivarla',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 10),
            CodeField(controller: _codeCtrl, autofocus: true, onSubmitted: (_) => _confirmDisable()),
          ],
        ),
      ),
      const SizedBox(height: 16),
      GradientButton(
        label: 'Desactivar verificación',
        isLoading: _busy,
        onPressed: _busy ? null : _confirmDisable,
      ),
      TextButton(
        onPressed: _busy
            ? null
            : () => setState(() {
                  _disabling = false;
                  _error = null;
                }),
        child: const Text('Cancelar'),
      ),
    ];
  }
}
