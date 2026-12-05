import 'package:flutter/material.dart';

import '../../../core/di/injector.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/screen_header.dart';
import '../../../core/widgets/spectrum_card.dart';
import '../../../core/widgets/sub_page.dart';
import '../domain/social_entities.dart';
import 'social_controller.dart';
import 'social_widgets.dart';

/// Tienda: se canjean las monedas ganadas en las temporadas por marcos de
/// foto e insignias que ven tus amigos en el ranking.
class ShopPage extends StatefulWidget {
  const ShopPage({super.key});

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  List<ShopItem> _items = [];
  bool _loading = true;
  String? _error;
  String? _busy; // código del artículo que se está canjeando

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await Injector.socialHub.shop();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _error = null;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _act(ShopItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = item.code);
    try {
      if (item.owned) {
        await Injector.socialHub.equip(item.code);
        messenger.showSnackBar(SnackBar(
            content: Text(item.equipped ? 'Te quitaste "${item.name}"' : 'Te pusiste "${item.name}"')));
      } else {
        await Injector.socialHub.redeem(item.code);
        messenger.showSnackBar(
            SnackBar(content: Text('¡Canjeaste "${item.name}"! Ya lo traes puesto')));
      }
      await _load();
    } on SocialActionException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (mounted) setState(() => _busy = null);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: Injector.socialHub,
      builder: (context, _) {
        final coins = Injector.socialHub.status?.coins ?? 0;
        return SubPage(
          title: 'Tienda',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SpectrumCard(
                radius: 22,
                child: Row(
                  children: [
                    const Text('🪙', style: TextStyle(fontSize: 32)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('$coins monedas',
                              style: const TextStyle(
                                  fontSize: 22, fontWeight: FontWeight.w900)),
                          Text('Gana más quedando arriba en cada temporada de 12 h',
                              style: TextStyle(color: p.textMuted, fontSize: 13)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                SizedBox(
                  height: 280,
                  child: EmptyState(
                    icon: Icons.cloud_off,
                    title: 'No se pudo abrir la tienda',
                    message: _error!,
                    actionLabel: 'Reintentar',
                    onAction: _load,
                  ),
                )
              else ...[
                const BlockTitle('Marcos para tu foto'),
                for (final i in _items.where((i) => i.isFrame)) _tile(i, coins),
                const BlockTitle('Insignias junto a tu nombre'),
                for (final i in _items.where((i) => !i.isFrame)) _tile(i, coins),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _tile(ShopItem item, int coins) {
    final p = context.palette;
    final name = Injector.authController.user?.name ?? 'Tú';
    final label = item.owned
        ? (item.equipped ? 'Quitar' : 'Usar')
        : '${item.price} 🪙';
    final canBuy = item.owned || coins >= item.price;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SpectrumCard(
        radius: 22,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            item.isFrame
                ? FramedAvatar(
                    userId: Injector.authController.user?.id,
                    name: name, frame: item.value, size: 44, useAccent: true)
                : SizedBox(
                    width: 50,
                    child: Text(item.value,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 32)),
                  ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name + (item.equipped ? ' · puesto' : ''),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(item.description, style: TextStyle(color: p.textMuted, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _busy == item.code
                ? const SizedBox(
                    width: 72,
                    child: Center(child: CircularProgressIndicator()),
                  )
                : Opacity(
                    opacity: canBuy ? 1 : 0.45,
                    child: SmallGradientButton(
                      label: label,
                      minWidth: 72,
                      onPressed: canBuy && _busy == null ? () => _act(item) : null,
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}
