import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/gradient_button.dart';

/// Paquete de Pano Scrobbler en Google Play (opción alternativa).
const _panoPackage = 'com.arn.scrobble';
const _panoPlayWeb = 'https://play.google.com/store/apps/details?id=$_panoPackage';
const _panoPlayApp = 'market://details?id=$_panoPackage';
const _listenBrainzSettings = 'https://listenbrainz.org/settings/';

/// Tarjeta pequeña (no ocupa toda la pantalla) que explica cómo mostrar lo que
/// estás escuchando: activar "Device Broadcast Status" en Spotify. Solo en Android.
/// Si la detección ya funciona no aparece, salvo que [force] sea true.
Future<void> showNowPlayingPrompt(BuildContext context, {bool force = false}) async {
  final lastfm = Injector.lastfm;
  if (!lastfm.isAndroid) return;
  await lastfm.recheckDevice();
  if (!context.mounted) return;
  if (lastfm.deviceEnabled && !force) return;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _PromptSheet(),
  );
}

enum _Step { intro, device, pano }

class _PromptSheet extends StatefulWidget {
  const _PromptSheet();

  @override
  State<_PromptSheet> createState() => _PromptSheetState();
}

class _PromptSheetState extends State<_PromptSheet> {
  _Step _step = _Step.intro;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// Muestra los pasos de Spotify y revisa cada 2 s si ya llegó algún aviso.
  void _showHowTo() {
    setState(() => _step = _Step.device);
    _poll ??= Timer.periodic(
        const Duration(seconds: 2), (_) => Injector.lastfm.recheckDevice());
  }

  Future<void> _openSpotify() async {
    try {
      await launchUrl(Uri.parse('https://open.spotify.com'),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _openPanoStore() async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(_panoPlayApp), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      try {
        ok = await launchUrl(Uri.parse(_panoPlayWeb), mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir Play Store. Busca "Pano Scrobbler".')),
      );
    }
    setState(() => _step = _Step.pano);
  }

  Future<void> _openListenBrainzSettings() async {
    try {
      await launchUrl(Uri.parse(_listenBrainzSettings), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            child: switch (_step) {
              _Step.intro => _intro(p),
              _Step.device => _device(p),
              _Step.pano => _pano(p),
            },
          ),
        ),
      ),
    );
  }

  Widget _title(SpectrumPalette p, IconData icon, String text) => Row(
        children: [
          Icon(icon, color: p.accent, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          ),
        ],
      );

  Widget _step_(SpectrumPalette p, int n, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$n.', style: TextStyle(color: p.accent, fontWeight: FontWeight.w800)),
            const SizedBox(width: 8),
            Expanded(child: Text(t, style: const TextStyle(height: 1.3))),
          ],
        ),
      );

  Widget _intro(SpectrumPalette p) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(p, Icons.graphic_eq_rounded, 'Muestra lo que estás escuchando'),
        const SizedBox(height: 10),
        Text(
          'Spectrum puede mostrar la canción que suena ahora mismo en Spotify. Solo '
          'tienes que activar una opción dentro de Spotify: no se instala nada más ni '
          'se dan permisos especiales.',
          style: TextStyle(color: p.textMuted, height: 1.35),
        ),
        const SizedBox(height: 18),
        GradientButton(label: 'Cómo activarlo', onPressed: _showHowTo),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('Más tarde', style: TextStyle(color: p.textMuted)),
            ),
            TextButton(
              onPressed: _openPanoStore,
              child: const Text('Usar Pano Scrobbler'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _device(SpectrumPalette p) {
    return ListenableBuilder(
      listenable: Injector.lastfm,
      builder: (context, _) {
        final on = Injector.lastfm.deviceEnabled;
        if (on) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(p, Icons.check_circle, '¡Listo!'),
              const SizedBox(height: 10),
              Text(
                'Spectrum ya detecta lo que escuchas. Cuando suene una canción en Spotify '
                'aparecerá como "Escuchando ahora" en unos segundos.',
                style: TextStyle(color: p.textMuted, height: 1.35),
              ),
              const SizedBox(height: 16),
              GradientButton(label: 'Entendido', onPressed: () => Navigator.of(context).pop()),
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title(p, Icons.settings_input_antenna, 'Actívalo en Spotify'),
            const SizedBox(height: 12),
            _step_(p, 1, 'Abre Spotify y entra a Configuración (el engrane ⚙).'),
            _step_(p, 2,
                'Busca "Device Broadcast Status" (Transmisión de estado del dispositivo) y actívalo.'),
            _step_(p, 3, 'Pon una canción. Esta tarjeta se actualiza sola cuando llegue el aviso.'),
            const SizedBox(height: 4),
            Text(
              'Si tu versión de Spotify no trae esa opción, usa Pano Scrobbler.',
              style: TextStyle(color: p.textMuted, fontSize: 12.5, height: 1.35),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: _openSpotify,
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Abrir Spotify'),
                ),
                TextButton(onPressed: _openPanoStore, child: const Text('Usar Pano')),
                if (Injector.lastfm.listenerAvailable)
                  TextButton(
                    onPressed: Injector.lastfm.openDeviceSettings,
                    child: const Text('Acceso a notificaciones'),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Cerrar', style: TextStyle(color: p.textMuted)),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _pano(SpectrumPalette p) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Con Pano Scrobbler',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        const SizedBox(height: 12),
        _step_(p, 1, 'Instala Pano Scrobbler desde Play Store y ábrelo.'),
        _step_(p, 2, 'Dale permiso de "acceso a notificaciones" cuando lo pida.'),
        _step_(p, 3, 'Agrega la cuenta ListenBrainz con tu token: listenbrainz.org → '
            'tu perfil → Settings → User Token.'),
        _step_(p, 4, 'Activa el scrobbling y marca Spotify (u otras apps).'),
        const SizedBox(height: 6),
        Row(
          children: [
            TextButton.icon(
              onPressed: _openListenBrainzSettings,
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Ver mi token'),
            ),
            const Spacer(),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
        Text('No compartas tu token: es como una contraseña.',
            style: TextStyle(color: p.textMuted, fontSize: 12)),
      ],
    );
  }
}
