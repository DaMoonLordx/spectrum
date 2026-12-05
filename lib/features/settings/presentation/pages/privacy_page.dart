import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/pill_segments.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/setting_tiles.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../../../core/widgets/sub_page.dart';
import '../../domain/settings_models.dart';

/// Privacidad y descubrimiento: visibilidad, quién puede escribir, filtros de
/// edad/distancia (usados en Inicio) y usuarios bloqueados.
class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key});

  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  final _controller = Injector.userSettings;
  late RangeValues _ages;
  late double _distance;

  @override
  void initState() {
    super.initState();
    final pr = _controller.privacy;
    _ages = RangeValues(pr.ageMin.toDouble(), pr.ageMax.toDouble());
    _distance = pr.maxDistanceKm.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final pr = _controller.privacy;
        void update(PrivacySettings v) => _controller.updatePrivacy(v);
        return SubPage(
          title: 'Privacidad',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Visibilidad'),
              SwitchTile(
                title: 'Aparecer en Descubrir',
                subtitle: 'Otras personas podrán verte',
                value: pr.appearInDiscover,
                onChanged: (v) => update(pr.copyWith(appearInDiscover: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Mostrar mi edad',
                value: pr.showAge,
                onChanged: (v) => update(pr.copyWith(showAge: v)),
              ),
              const SizedBox(height: 12),
              SwitchTile(
                title: 'Mostrar mi actividad',
                subtitle: 'Juegos y canciones recientes',
                value: pr.showActivity,
                onChanged: (v) => update(pr.copyWith(showActivity: v)),
              ),
              const SectionLabel('Quién puede escribirme'),
              PillSegments<WhoCanMessage>(
                options: WhoCanMessage.values,
                selected: pr.whoCanMessage,
                labelOf: (w) => w.label,
                onChanged: (w) => update(pr.copyWith(whoCanMessage: w)),
              ),
              const SectionLabel('Descubrimiento'),
              SpectrumCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Rango de edad',
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                        Text(
                            '${_ages.start.round()} – ${_ages.end.round()}',
                            style: TextStyle(color: p.highlight, fontSize: 16)),
                      ],
                    ),
                    RangeSlider(
                      values: _ages,
                      min: PrivacySettings.minAllowedAge.toDouble(),
                      max: PrivacySettings.maxAllowedAge.toDouble(),
                      divisions: PrivacySettings.maxAllowedAge -
                          PrivacySettings.minAllowedAge,
                      labels: RangeLabels('${_ages.start.round()}',
                          '${_ages.end.round()}'),
                      onChanged: (v) {
                        if (v.end - v.start < 1) return;
                        setState(() => _ages = v);
                      },
                      onChangeEnd: (v) => update(pr.copyWith(
                        ageMin: v.start.round(),
                        ageMax: v.end.round(),
                      )),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Distancia máxima',
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w800)),
                        Text('${_distance.round()} km',
                            style: TextStyle(color: p.highlight, fontSize: 16)),
                      ],
                    ),
                    Slider(
                      value: _distance,
                      min: PrivacySettings.minDistance.toDouble(),
                      max: PrivacySettings.maxDistance.toDouble(),
                      divisions: PrivacySettings.maxDistance -
                          PrivacySettings.minDistance,
                      label: '${_distance.round()} km',
                      onChanged: (v) => setState(() => _distance = v),
                      onChangeEnd: (v) =>
                          update(pr.copyWith(maxDistanceKm: v.round())),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SettingTile(
                title: 'Usuarios bloqueados',
                subtitle: pr.blocked.length == 1
                    ? '1 persona'
                    : '${pr.blocked.length} personas',
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.blockedUsers),
              ),
            ],
          ),
        );
      },
    );
  }
}
