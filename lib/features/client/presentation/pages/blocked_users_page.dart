import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../social/domain/social_entities.dart';
import '../../../social/presentation/social_controller.dart';

/// Lista de personas bloqueadas (se pueden desbloquear).
/// Con Supabase son los bloqueos reales de tu cuenta; sin él, la lista local.
class BlockedUsersPage extends StatefulWidget {
  const BlockedUsersPage({super.key});

  @override
  State<BlockedUsersPage> createState() => _BlockedUsersPageState();
}

class _BlockedUsersPageState extends State<BlockedUsersPage> {
  final _hub = Injector.socialHub;
  List<BlockedPerson> _remote = [];
  bool _loading = false;
  String? _error;

  bool get _useServer => _hub.isActive;

  @override
  void initState() {
    super.initState();
    if (_useServer) Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _hub.myBlocks();
      if (!mounted) return;
      setState(() {
        _remote = list;
        _loading = false;
      });
    } on SocialActionException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _unblockRemote(BlockedPerson person) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _hub.unblockUser(person.userId);
      if (!mounted) return;
      setState(() => _remote = _remote.where((b) => b.userId != person.userId).toList());
      messenger.showSnackBar(SnackBar(content: Text('${person.name} fue desbloqueado/a')));
    } on SocialActionException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _row(BuildContext context,
      {required String name, String? userId, required VoidCallback onUnblock}) {
    return SpectrumCard(
      child: Row(
        children: [
          UserAvatar(userId: userId, name: name, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Text(name,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          ),
          TextButton(onPressed: onUnblock, child: const Text('Desbloquear')),
        ],
      ),
    );
  }

  Widget _empty() => const EmptyState(
        icon: Icons.block_outlined,
        title: 'No has bloqueado a nadie',
        message:
            'Las personas que bloquees aparecerán aquí para que puedas desbloquearlas.',
      );

  Widget _body(BuildContext context) {
    if (_useServer) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      if (_error != null) {
        return EmptyState(
          icon: Icons.cloud_off,
          title: 'No se pudo cargar',
          message: _error!,
          actionLabel: 'Reintentar',
          onAction: _load,
        );
      }
      if (_remote.isEmpty) return _empty();
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          itemCount: _remote.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) {
            final b = _remote[i];
            return _row(context,
                name: b.name, userId: b.userId, onUnblock: () => _unblockRemote(b));
          },
        ),
      );
    }
    final settings = Injector.userSettings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final blocked = settings.privacy.blocked;
        if (blocked.isEmpty) return _empty();
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          itemCount: blocked.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) {
            final name = blocked[i];
            return _row(context, name: name, onUnblock: () {
              settings.unblock(name);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$name fue desbloqueado/a')),
              );
            });
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Row(
                  children: [
                    RoundBackButton(),
                    SizedBox(width: 16),
                    Expanded(
                      child: Text('Usuarios bloqueados',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ),
              Expanded(child: _body(context)),
            ],
          ),
        ),
      ),
    );
  }
}
