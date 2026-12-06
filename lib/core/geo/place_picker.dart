// Importa los widgets y componentes visuales de Flutter.
import 'package:flutter/material.dart';

// Importa los colores y estilos personalizados de la aplicación.
import '../theme/app_theme.dart';

// Importa la fuente de datos geográficos (países, regiones y ciudades).
import 'geo_data.dart';

/// Normaliza un texto eliminando acentos y convirtiéndolo a minúsculas.
/// Esto permite realizar búsquedas sin distinguir mayúsculas, minúsculas
/// o caracteres especiales.
String _norm(String s) {
  const from =
      'áàäâãéèëêíìïîóòöôõúùüûñçÁÀÄÂÃÉÈËÊÍÌÏÎÓÒÖÔÕÚÙÜÛÑÇ';
  const to =
      'aaaaaeeeeiiiiooooouuuuncAAAAAEEEEIIIIOOOOOUUUUNC';

  final b = StringBuffer();

  for (final r in s.runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);

    // Sustituye el carácter acentuado por su equivalente simple.
    b.write(i >= 0 ? to[i] : ch);
  }

  return b.toString().toLowerCase();
}

/// Muestra una hoja modal inferior con un buscador para seleccionar una opción.
///
/// Ideal para listas largas como países, estados o ciudades.
Future<T?> showSearchSheet<T>(
  BuildContext context, {
  required String title,
  required List<({T value, String label})> items,
  String? selectedLabel,
}) {
  return showModalBottomSheet<T>(
    context: context,

    // Permite que la hoja ocupe gran parte de la pantalla.
    isScrollControlled: true,

    // Respeta áreas seguras (notch, barra de navegación, etc.).
    useSafeArea: true,

    backgroundColor: context.palette.surface,

    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(28),
      ),
    ),

    builder: (_) => _SearchSheet<T>(
      title: title,
      items: items,
      selectedLabel: selectedLabel,
    ),
  );
}

/// Widget interno que implementa la búsqueda y selección.
class _SearchSheet<T> extends StatefulWidget {
  const _SearchSheet({
    required this.title,
    required this.items,
    this.selectedLabel,
  });

  final String title;
  final List<({T value, String label})> items;
  final String? selectedLabel;

  @override
  State<_SearchSheet<T>> createState() => _SearchSheetState<T>();
}

class _SearchSheetState<T> extends State<_SearchSheet<T>> {
  /// Lista de elementos actualmente visibles.
  late List<({T value, String label})> _shown = widget.items;

  /// Versión normalizada de cada etiqueta para acelerar las búsquedas.
  late final List<String> _keys = [
    for (final i in widget.items) _norm(i.label)
  ];

  /// Filtra los elementos según el texto escrito por el usuario.
  void _filter(String q) {
    final n = _norm(q.trim());

    setState(() {
      if (n.isEmpty) {
        _shown = widget.items;
      } else {
        _shown = [
          for (var i = 0; i < widget.items.length; i++)
            if (_keys[i].contains(n))
              widget.items[i],
        ];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // Detecta si el teclado está abierto.
    final inset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // Título de la ventana.
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
            child: Text(
              widget.title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          // Campo de búsqueda.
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

          // Lista de resultados.
          Expanded(
            child: _shown.isEmpty

                // Mensaje cuando no hay coincidencias.
                ? Center(
                    child: Text(
                      'Sin resultados',
                      style: TextStyle(color: p.textMuted),
                    ),
                  )

                // Lista de opciones filtradas.
                : ListView.builder(
                    itemCount: _shown.length,
                    itemBuilder: (ctx, i) {
                      final it = _shown[i];

                      return ListTile(
                        title: Text(it.label),

                        // Marca la opción actualmente seleccionada.
                        trailing: it.label == widget.selectedLabel
                            ? Icon(
                                Icons.check,
                                color: p.accent,
                              )
                            : null,

                        // Devuelve el valor seleccionado.
                        onTap: () =>
                            Navigator.of(ctx).pop(it.value),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Permite seleccionar un país mediante un buscador.
///
/// Devuelve el nombre del país seleccionado.
Future<String?> pickCountry(
  BuildContext context, {
  String? selected,
  String title = 'País o región',
}) async {
  // Obtiene la lista de países.
  final countries = await GeoData.countries();

  // Verifica que el widget siga existiendo.
  if (!context.mounted) return null;

  return showSearchSheet<String>(
    context,
    title: title,
    selectedLabel: selected,
    items: [
      for (final c in countries)
        (
          value: c.name,
          label: c.name,
        ),
    ],
  );
}

/// Permite seleccionar:
/// País → Región/Estado → Ciudad
///
/// Devuelve una cadena con formato:
/// "Ciudad, Región, País"
Future<String?> pickPlace(BuildContext context) async {

  // Selección del país.
  final countries = await GeoData.countries();

  if (!context.mounted) return null;

  final country = await showSearchSheet<GeoCountry>(
    context,
    title: '¿En qué país vives?',
    items: [
      for (final c in countries)
        (
          value: c,
          label: c.name,
        ),
    ],
  );

  if (country == null || !context.mounted) return null;

  // Obtiene las regiones del país.
  final regions = await GeoData.regions(country.code);

  if (!context.mounted) return null;

  // Si no existen regiones, devuelve solo el país.
  if (regions.isEmpty) return country.name;

  GeoRegion? region;

  // Si solo hay una región, la selecciona automáticamente.
  if (regions.length == 1) {
    region = regions.first;
  } else {

    // Permite elegir una región.
    region = await showSearchSheet<GeoRegion>(
      context,
      title: 'Estado o región · ${country.name}',
      items: [
        for (final r in regions)
          (
            value: r,
            label: r.name.isEmpty
                ? 'Otras zonas'
                : r.name,
          ),
      ],
    );
  }

  if (region == null || !context.mounted) return null;

  final chosen = region;

  /// Construye la ubicación final.
  String join(String? city) => [
        if (city != null) city,
        if (chosen.name.isNotEmpty && chosen.name != city)
          chosen.name,
        country.name,
      ].join(', ');

  // Si la región no contiene ciudades.
  if (chosen.cities.isEmpty) {
    return join(null);
  }

  // Selección de ciudad.
  final city = await showSearchSheet<String>(
    context,
    title:
        'Ciudad · ${chosen.name.isEmpty ? country.name : chosen.name}',
    items: [
      for (final c in chosen.cities)
        (
          value: c,
          label: c,
        ),
    ],
  );

  if (city == null) return null;

  final result = join(city);

  // Limita la longitud máxima del texto resultante.
  return result.length <= 120
      ? result
      : result.substring(0, 120);
}
