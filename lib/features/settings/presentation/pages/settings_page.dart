import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/confirm_dialogs.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/setting_tiles.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/sub_page.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../domain/settings_models.dart';

/// Ajustes (mockup): cuenta, preferencias y privacidad. Según el rol se
/// ocultan las opciones que solo tienen sentido para el cliente.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  void _go(BuildContext context, String route) =>
      Navigator.of(context).pushNamed(route);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: Listenable.merge([
        Injector.authController,
        Injector.profile,
        Injector.userSettings,
        Injector.appearance,
      ]),
      builder: (context, _) {
        final user = Injector.authController.user;
        final isClient = user?.role == UserRole.cliente;
        final themeLabel = switch (Injector.appearance.themeMode) {
          AppThemeMode.dark => 'Modo oscuro',
          AppThemeMode.light => 'Modo claro',
          AppThemeMode.system => 'Automático',
        };
        final subtitle = isClient
            ? '@${Injector.profile.profile.username}'
            : '${user?.role.label ?? ''} · ${user?.email ?? ''}';
        return SubPage(
          title: 'Ajustes',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SpectrumCard(
                radius: 24,
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    UserAvatar(
                        userId: user?.id,
                        name: user?.name ?? '', size: 62, useAccent: true),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user?.name ?? '',
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          Text(subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: p.textMuted)),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _go(context, AppRoutes.editProfile),
                      child: const Text('Editar',
                          style: TextStyle(fontSize: 17)),
                    ),
                  ],
                ),
              ),
              const SectionLabel('Cuenta'),
              SettingTile(
                title: 'Propiedades de la cuenta',
                subtitle: 'Correo, contraseña e idioma',
                onTap: () => _go(context, AppRoutes.account),
              ),
              const SectionLabel('Preferencias'),
              SettingTile(
                title: 'Apariencia',
                subtitle: themeLabel,
                onTap: () => _go(context, AppRoutes.appearance),
              ),
              if (isClient) ...[
                const SizedBox(height: 12),
                SettingTile(
                  title: 'Notificaciones',
                  subtitle: Injector.userSettings.notifications.anyEnabled
                      ? 'Activadas'
                      : 'Desactivadas',
                  onTap: () => _go(context, AppRoutes.notifications),
                ),
                const SizedBox(height: 12),
                SettingTile(
                  title: 'Preferencias musicales',
                  subtitle: 'Géneros y artistas',
                  onTap: () => _go(context, AppRoutes.musicPreferences),
                ),
                const SectionLabel('Privacidad'),
                SettingTile(
                  title: 'Privacidad y descubrimiento',
                  subtitle: 'Quién puede verte',
                  onTap: () => _go(context, AppRoutes.privacy),
                ),
              ],
              const SizedBox(height: 18),
              Center(
                child: TextButton(
                  onPressed: () => confirmAndSignOut(context),
                  child: Text('Cerrar sesión',
                      style: TextStyle(
                          color: p.danger,
                          fontSize: 17,
                          fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
