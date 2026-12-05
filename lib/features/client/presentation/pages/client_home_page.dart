import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_router.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../controllers/discovery_controller.dart';
import 'chat_page.dart';
import 'match_detail_page.dart';
import '../../../notifications/inbox_page.dart';
import '../../../social/presentation/feed_section.dart';

/// Inicio del cliente: una persona a la vez con "Pasar" / "Me gusta".
/// Respeta los filtros de Privacidad (edad y distancia) y recuerda las
/// decisiones tomadas aunque cierres la app.
class ClientHomePage extends StatelessWidget {
  const ClientHomePage({super.key});

  Future<void> _like(BuildContext context, MusicMatch match) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await Injector.discovery.like(match);
    messenger.hideCurrentSnackBar();
    switch (result) {
      case LikeResult.connected:
        // Con Supabase la conexión trae el id de la conversación.
        final target = Injector.discovery.connectionFor(match.id) ?? match;
        messenger.showSnackBar(
          SnackBar(
            content: Text('¡Te conectaste con ${match.name}!'),
            action: SnackBarAction(
              label: 'Chatear',
              onPressed: () {
                if (context.mounted) {
                  AppNav.push(context, ChatPage(match: target));
                }
              },
            ),
          ),
        );
      case LikeResult.pending:
        messenger.showSnackBar(SnackBar(
          content: Text(
              'Le diste Me gusta a ${match.name}. Si te lo devuelve, podrán chatear.'),
        ));
      case LikeResult.failed:
        messenger.showSnackBar(
          const SnackBar(
              content: Text('No se pudo registrar tu Me gusta. Inténtalo de nuevo')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final discovery = Injector.discovery;
    final settings = Injector.userSettings;
    final auth = Injector.authController;
    return ListenableBuilder(
      listenable: Listenable.merge([discovery, settings, auth]),
      builder: (context, _) {
        final firstName = (auth.user?.name ?? '').trim().split(' ').first;
        final privacy = settings.privacy;
        final deck = discovery.deck(
          ageMin: privacy.ageMin,
          ageMax: privacy.ageMax,
          maxKm: privacy.maxDistanceKm,
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ScreenHeader(
                title: 'Hola, ${firstName.isEmpty ? 'invitado' : firstName}',
                subtitle: 'Personas en tu frecuencia',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const NotificationBell(),
                    const SizedBox(width: 6),
                    InkResponse(
                      onTap: () =>
                          Navigator.of(context).pushNamed(AppRoutes.settings),
                      child: Semantics(
                        label: 'Ajustes',
                        button: true,
                        child: UserAvatar(
                            userId: auth.user?.id,
                            name: auth.user?.name ?? '', size: 50, useAccent: true),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () async {
                    discovery.reload();
                    Injector.socialHub.reloadFeed();
                  },
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      if (discovery.isLoading)
                        const SizedBox(
                          height: 260,
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (deck.isEmpty)
                        SizedBox(height: 330, child: _emptyState(context, discovery))
                      else
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: _DeckCard(
                            key: ValueKey(deck.first.id),
                            match: deck.first,
                            onPass: () => discovery.pass(deck.first),
                            onLike: () => _like(context, deck.first),
                          ),
                        ),
                      const SizedBox(height: 28),
                      const FeedSection(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _emptyState(BuildContext context, dynamic discovery) {
    final hiddenByFilters = (discovery.pendingWithoutFilters as int) > 0;
    if (hiddenByFilters) {
      return EmptyState(
        icon: Icons.tune,
        title: 'Nadie coincide con tus filtros',
        message:
            'Hay personas pendientes, pero quedan fuera de tu rango de edad o distancia.',
        actionLabel: 'Ajustar filtros',
        onAction: () => Navigator.of(context).pushNamed(AppRoutes.privacy),
      );
    }
    if (!Injector.discovery.isRemote) {
      return const EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'Conecta el servidor para conocer personas',
        message:
            'Las personas y la comparación de canciones son reales: viven en Supabase. '
            'Corre la app con tus claves (ver SUPABASE.md). Mientras, puedes explorar '
            'música y jugar con canciones reales.',
      );
    }
    return EmptyState(
      icon: Icons.music_off_outlined,
      title: 'Sin personas por ahora',
      message: 'Ya revisaste a todos. Vuelve más tarde o recarga la lista.',
      actionLabel: 'Recargar lista',
      onAction: () {
        Injector.discovery.resetPassed();
        Injector.discovery.reload();
      },
    );
  }
}

class _DeckCard extends StatelessWidget {
  const _DeckCard({
    super.key,
    required this.match,
    required this.onPass,
    required this.onLike,
  });

  final MusicMatch match;
  final VoidCallback onPass;
  final VoidCallback onLike;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Material(
          color: p.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(color: p.border),
          ),
          child: InkWell(
            onTap: () => AppNav.push(context, MatchDetailPage(match: match)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 280,
                  decoration: BoxDecoration(
                    gradient: AppColors.gradientFor(match.name),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: 22,
                        bottom: 0,
                        child: Text(
                          match.name.isEmpty ? '?' : match.name[0].toUpperCase(),
                          style: TextStyle(
                            fontSize: 150,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            color: Colors.white.withAlpha(90),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 18,
                        bottom: 18,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A0613),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${match.compatibility}% compatibles',
                            style: const TextStyle(
                              color: AppColors.cyan,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(match.title,
                          style: const TextStyle(
                              fontSize: 28, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(match.bio, style: TextStyle(color: p.textMuted)),
                      const SizedBox(height: 10),
                      Text('Compartes', style: TextStyle(color: p.textMuted)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in match.sharedTags)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: p.field,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(tag),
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
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 56,
                child: OutlinedButton(
                  onPressed: onPass,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: p.field,
                    foregroundColor: p.text,
                    side: BorderSide(color: p.danger, width: 2),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Pasar',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: SizedBox(
                height: 56,
                child: Material(
                  color: Colors.transparent,
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: p.gradient,
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(32),
                      onTap: onLike,
                      child: Center(
                        child: Text('Me gusta',
                            style: TextStyle(
                                color: p.onAccent,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
