import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'geo_data.dart';

String _norm(String s) {
  const from = 'áàäâãéèëêíìïîóòöôõúùüûñçÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇ';
  const to = 'aaaaaeeeeiiiiooooouuuuncAAAAAEEEEIIIIOOOOOUUUUNC';
  final b = StringBuffer();
  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toLowerCase();
}

/// Hoja con buscador para elegir entre muchas opciones (miles de ciudades).
Future<T?> showSearchSheet<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label})> items,
  String? selectedLabel,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _SearchSheet<T>(title: title, items: items, selectedLabel: selectedLabel),
  );
}

class _SearchSheet<T> extends StatefulWidget {
  const _SearchSheet({required this.title, required this.items, this.selectedLabel});

  final String title;
  final List<({T value, String label})> items;
  final String? selectedLabel;

  @override
  State<_SearchSheet<T>> createState() => _SearchSheetState<T>();
}

class _SearchSheetState<T> extends State<_SearchSheet<T>> {
  late List<({T value, String label})> _shown = widget.items;
  late final List<String> _keys = [for (final i in widget.items) _norm(i.label)];

  void _filter(String q) {
    final n = _norm(q.trim());
    setState(() {
      if (n.isEmpty) {
        _shown = widget.items;
      } else {
        _shown = [
          for (var i = 0; i < widget.items.length; i++)
            if (_keys[i].contains(n)) widget.items[i],
        ];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
            child: Text(widget.title,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: TextField(
              autofocus: false,
              onChanged: _filter,
              decoration: const InputDecoration(
                hintText: 'Buscar…',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: _shown.isEmpty
                ? Center(child: Text('Sin resultados', style: TextStyle(color: p.textMuted)))
                : ListView.builder(
                    itemCount: _shown.length,
                    itemBuilder: (ctx, i) {
                      final it = _shown[i];
                      return ListTile(
                        title: Text(it.label),
                        trailing: it.label == widget.selectedLabel
                            ? Icon(Icons.check, color: p.accent)
                            : null,
                        onTap: () => Navigator.of(ctx).pop(it.value),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Elige un país (con buscador). Devuelve su nombre en español.
Future<String?> pickCountry(BuildContext context, {String? selected, String title = 'País o región'}) async {
  final countries = await GeoData.countries();
  if (!context.mounted) return null;
  return showSearchSheet<String>(
    context,
    title: title,
    selectedLabel: selected,
    items: [for (final c in countries) (value: c.name, label: c.name)],
  );
}

/// País → región/estado → ciudad. Devuelve "Ciudad, Región, País".
Future<String?> pickPlace(BuildContext context) async {
  final countries = await GeoData.countries();
  if (!context.mounted) return null;
  final country = await showSearchSheet<GeoCountry>(
    context,
    title: '¿En qué país vives?',
    items: [for (final c in countries) (value: c, label: c.name)],
  );
  if (country == null || !context.mounted) return null;

  final regions = await GeoData.regions(country.code);
  if (!context.mounted) return null;
  if (regions.isEmpty) return country.name;

  GeoRegion? region;
  if (regions.length == 1) {
    region = regions.first;
  } else {
    region = await showSearchSheet<GeoRegion>(
      context,
      title: 'Estado o región · ${country.name}',
      items: [
        for (final r in regions) (value: r, label: r.name.isEmpty ? 'Otras zonas' : r.name),
      ],
    );
  }
  if (region == null || !context.mounted) return null;
  final chosen = region;

  String join(String? city) => [
        if (city != null) city,
        if (chosen.name.isNotEmpty && chosen.name != city) chosen.name,
        country.name,
      ].join(', ');

  if (chosen.cities.isEmpty) return join(null);
  final city = await showSearchSheet<String>(
    context,
    title: 'Ciudad · ${chosen.name.isEmpty ? country.name : chosen.name}',
    items: [for (final c in chosen.cities) (value: c, label: c)],
  );
  if (city == null) return null;
  final result = join(city);
  return result.length <= 120 ? result : result.substring(0, 120);
}
