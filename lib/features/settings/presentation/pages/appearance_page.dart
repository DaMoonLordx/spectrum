import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/setting_tiles.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/sub_page.dart';
import '../../domain/settings_models.dart';

/// Apariencia: tema, color de acento, tamaño de texto, animaciones y contraste.
/// Todo se aplica en vivo a la app completa y se guarda en el dispositivo.
class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final a = Injector.appearance;
    return ListenableBuilder(
      listenable: a,
      builder: (context, _) {
        final p = context.palette;
        return SubPage(
          title: 'Apariencia',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Tema'),
              Row(
                children: [
                  for (final mode in AppThemeMode.values) ...[
                    Expanded(
                      child: _ThemeCard(
                        mode: mode,
                        selected: a.themeMode == mode,
                        onTap: () => a.setThemeMode(mode),
                      ),
                    ),
                    if (mode != AppThemeMode.values.last)
                      const SizedBox(width: 10),
                  ],
                ],
              ),
              const SectionLabel('Color de acento'),
              Row(
                children: [
                  for (var i = 0; i < AppColors.accents.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: Semantics(
                        button: true,
                        selected: a.accentIndex == i,
                        label: 'Acento ${AppColors.accentNames[i]}',
                        child: InkResponse(
                          onTap: () => a.setAccent(i),
                          child: Container(
                            width: 56,
                            height: 56,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: a.accentIndex == i
                                    ? p.text
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.accents[i],
                              ),
                              child: a.accentIndex == i
                                  ? const Icon(Icons.check,
                                      color: Colors.white, size: 22)
                                  : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SectionLabel('Tamaño de texto'),
              SpectrumCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Aa',
                            style: TextStyle(color: p.textMuted, fontSize: 14)),
                        Text('Aa',
                            style: TextStyle(color: p.textMuted, fontSize: 24)),
                      ],
                    ),
                    Slider(
                      value: a.textScale,
                      min: AppearanceSettings.minScale,
                      max: AppearanceSettings.maxScale,
                      divisions: 9,
                      label: '${(a.textScale * 100).round()}%',
                      onChanged: (v) => a.setTextScale(v, persist: false),
                      onChangeEnd: (v) => a.setTextScale(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SwitchTile(
                title: 'Reducir animaciones',
                subtitle: 'Menos movimiento en pantalla',
                value: a.reduceMotion,
                onChanged: a.setReduceMotion,
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Contraste alto',
                subtitle: 'Texto más legible',
                value: a.highContrast,
                onChanged: a.setHighContrast,
              ),
              const SizedBox(height: 12),
              SpectrumCard(
                radius: 24,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    Icon(Icons.music_note, color: p.highlight),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Vista previa',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                          Text('Así se verá el texto en Spectrum',
                              style: TextStyle(color: p.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  static const _darkBg = Color(0xFF0A0613);
  static const _lightBg = Color(0xFFF7F4FF);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Tema ${mode.label}',
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? p.highlight : p.border,
              width: selected ? 2.5 : 1,
            ),
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  height: 96,
                  child: switch (mode) {
                    AppThemeMode.dark => _mini(_darkBg),
                    AppThemeMode.light => _mini(_lightBg),
                    AppThemeMode.system => Row(
                        children: [
                          Expanded(child: _mini(_darkBg)),
                          Expanded(child: _mini(_lightBg)),
                        ],
                      ),
                  },
                ),
              ),
              const SizedBox(height: 10),
              Text(mode.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mini(Color bg) => Container(
        color: bg,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 8,
              width: 30,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 8,
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(110),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      );
}
