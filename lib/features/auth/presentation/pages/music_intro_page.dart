import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/storage/store_keys.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../music/data/listenbrainz_api.dart';
import '../../../music/presentation/now_playing_prompt.dart';

/// Pantalla que aparece al crear una cuenta nueva: explica que Spectrum
/// funciona con la música que escuchas (vía ListenBrainz) y ayuda a conectarla.
/// Siempre se puede saltar con "Ahora no" y conectar después desde
/// Perfil → Tu app de música.
class MusicIntroPage extends StatefulWidget {
  const MusicIntroPage({super.key});

  @override
  State<MusicIntroPage> createState() => _MusicIntroPageState();
}

class _MusicIntroPageState extends State<MusicIntroPage> {
  final _userCtrl = TextEditingController();
  final _lf = Injector.lastfm;
  bool _connecting = false;
  String? _error;

  @override
  void dispose() {
    _userCtrl.dispose();
    super.dispose();
  }

  /// Marca la pantalla como vista y sigue al inicio (que lleva a llenar el perfil).
  void _finish() {
    final email = Injector.authController.user?.email;
    if (email != null) Injector.store.remove(StoreKeys.musicIntro(email));
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo abrir el navegador. Entra a $url')),
      );
    }
  }

  Future<void> _connect() async {
    final name = _userCtrl.text.trim();
    if (name.length < 2) {
      setState(() => _error = 'Escribe tu usuario de ListenBrainz');
      return;
    }
    setState(() {
      _connecting = true;
      _error = null;
    });
    final ok = await _lf.connect(name);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('¡Listo! Tu música quedó conectada')),
      );
      await showNowPlayingPrompt(context);
      if (!mounted) return;
      _finish();
    } else {
      setState(() {
        _connecting = false;
        _error = _lf.error ?? 'No se pudo conectar. Revisa tu usuario';
      });
    }
  }

  Widget _step(BuildContext context, int n, String title, List<Widget> body) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: p.gradient),
            child: Text('$n',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 4),
                ...body,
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
    final muted = TextStyle(color: p.textMuted, fontSize: 14);
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                    child: const Icon(Icons.headphones, size: 46, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 22),
                const Text('Spectrum funciona con tu música',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Text(
                  'Para una mejor experiencia, conecta lo que escuchas. Así Spectrum '
                  'llena tu perfil con tus artistas y canciones favoritas, calcula tu '
                  'compatibilidad con otras personas y tus amigos pueden ver qué '
                  'estás escuchando.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted),
                ),
                const SizedBox(height: 22),
                SpectrumCard(
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _step(context, 1, 'Crea tu cuenta gratis', [
                        Text(
                          'Spectrum usa ListenBrainz, un servicio gratuito y abierto. '
                          'Las cuentas de ListenBrainz son cuentas de MusicBrainz (también gratis): '
                          'crea la cuenta ahí y luego entra a ListenBrainz con ella.',
                          style: muted,
                        ),
                        const SizedBox(height: 8),
                        OutlinedPillButton(
                          label: 'Crear cuenta (MusicBrainz)',
                          height: 44,
                          onPressed: () => _open(ListenBrainzApi.joinUrl),
                        ),
                      ]),
                      _step(context, 2, 'Conecta tu app de música', [
                        Text('• Spotify: en ListenBrainz ve a Configuración → Conectar '
                            'servicios y elige Spotify.', style: muted),
                        const SizedBox(height: 4),
                        Text('• YouTube Music, Apple Music, Deezer u otras (Android): instala '
                            'Pano Scrobbler (gratis) y elige ListenBrainz.', style: muted),
                      ]),
                      _step(context, 3, 'Escribe tu usuario aquí', [
                        Text('Es el nombre de usuario con el que entraste a ListenBrainz.',
                            style: muted),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _userCtrl,
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _connect(),
                          decoration: const InputDecoration(
                            labelText: 'Usuario de ListenBrainz',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(_error!, style: TextStyle(color: p.danger)),
                        ],
                      ]),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Si no abre o no deja crear la cuenta, tu Wi-Fi puede estar '
                  'bloqueando MusicBrainz: prueba con datos móviles u otra red.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, fontSize: 13),
                ),
                const SizedBox(height: 18),
                GradientButton(
                  label: 'Conectar mi música',
                  isLoading: _connecting,
                  onPressed: _connecting ? null : _connect,
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _connecting ? null : _finish,
                  child: const Text('Ahora no', style: TextStyle(fontSize: 16)),
                ),
                Text(
                  'Puedes conectarla cuando quieras en Perfil → Tu app de música.',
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
