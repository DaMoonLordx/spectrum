import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/storage/store_keys.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/gradient_button.dart';

/// Máximo de veces que se vuelve a ofrecer si la persona dice "Más tarde".
const _maxLater = 3;
const _waitBetween = Duration(days: 3);

/// Tarjeta chica que ofrece poner el widget de Spectrum en la pantalla principal.
/// - "Sí": Android muestra su ventana para agregarlo (o se explican los pasos).
/// - "Más tarde": se vuelve a ofrecer en unos días (hasta 3 veces).
/// No aparece si ya hay un widget puesto o si ya se aceptó.
Future<void> maybeShowWidgetPrompt(BuildContext context) async {
  final service = Injector.homeWidget;
  if (!service.supported) return;

  final store = Injector.store;
  final saved = store.readMap(StoreKeys.widgetPrompt);
  final state = saved?['state'];
  final at = saved?['at'];
  final count = (saved?['count'] is num) ? (saved!['count'] as num).toInt() : 0;

  if (state == 'done') return;
  if (state == 'later') {
    if (count >= _maxLater) return;
    final last = at is num ? DateTime.fromMillisecondsSinceEpoch(at.toInt()) : null;
    if (last != null && DateTime.now().difference(last) < _waitBetween) return;
  }
  if (await service.hasWidget()) {
    await store.writeJson(StoreKeys.widgetPrompt,
        {'state': 'done', 'at': DateTime.now().millisecondsSinceEpoch});
    return;
  }
  if (!context.mounted) return;

  final result = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => const _WidgetSheet(),
  );

  // Cerrarla deslizando cuenta como "Más tarde".
  final now = DateTime.now().millisecondsSinceEpoch;
  if (result == 'done') {
    await store.writeJson(StoreKeys.widgetPrompt, {'state': 'done', 'at': now});
  } else {
    await store.writeJson(
        StoreKeys.widgetPrompt, {'state': 'later', 'at': now, 'count': count + 1});
  }
}

class _WidgetSheet extends StatefulWidget {
  const _WidgetSheet();

  @override
  State<_WidgetSheet> createState() => _WidgetSheetState();
}

class _WidgetSheetState extends State<_WidgetSheet> {
  bool _manual = false; // el launcher no deja agregarlo solo: se explican los pasos
  bool _busy = false;

  Future<void> _accept() async {
    setState(() => _busy = true);
    final ok = await Injector.homeWidget.requestPin();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop('done'); // Android muestra su ventana de confirmación
    } else {
      setState(() {
        _busy = false;
        _manual = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _manual ? _steps(p) : _offer(p),
        ),
      ),
    );
  }

  List<Widget> _offer(SpectrumPalette p) => [
        Row(
          children: [
            Icon(Icons.widgets_rounded, color: p.accent, size: 28),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Pon Spectrum en tu pantalla',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Puedes agregar un widget a tu pantalla principal para ver, sin abrir la app, '
          'las personas con las que más conectas y las canciones que te mandan.',
          style: TextStyle(color: p.textMuted, height: 1.35),
        ),
        const SizedBox(height: 18),
        GradientButton(label: 'Sí, ponerlo', isLoading: _busy, onPressed: _accept),
        const SizedBox(height: 4),
        Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).pop('later'),
            child: Text('Más tarde', style: TextStyle(color: p.textMuted)),
          ),
        ),
      ];

  List<Widget> _steps(SpectrumPalette p) {
    Widget step(int n, String t) => Padding(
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
    return [
      const Text('Agrégalo tú mismo',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      const SizedBox(height: 12),
      step(1, 'Ve a tu pantalla principal y mantén presionado un espacio vacío.'),
      step(2, 'Toca "Widgets".'),
      step(3, 'Busca Spectrum y arrastra el widget a donde quieras.'),
      const SizedBox(height: 8),
      GradientButton(label: 'Entendido', onPressed: () => Navigator.of(context).pop('done')),
    ];
  }
}
