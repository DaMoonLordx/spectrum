import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'legal_page.dart';

/// Casilla "Acepto el Aviso de privacidad y el tratamiento de datos", con los
/// dos textos abribles al tocarlos. Muestra un error si se intenta continuar
/// sin aceptar.
class ConsentCheckbox extends StatefulWidget {
  const ConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.showError = false,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final bool showError;

  @override
  State<ConsentCheckbox> createState() => _ConsentCheckboxState();
}

class _ConsentCheckboxState extends State<ConsentCheckbox> {
  late final TapGestureRecognizer _privacy;
  late final TapGestureRecognizer _data;

  @override
  void initState() {
    super.initState();
    _privacy = TapGestureRecognizer()..onTap = () => LegalPage.showPrivacy(context);
    _data = TapGestureRecognizer()..onTap = () => LegalPage.showData(context);
  }

  @override
  void dispose() {
    _privacy.dispose();
    _data.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final link = TextStyle(
      color: p.accent,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
    );
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: widget.value,
      onChanged: (v) => widget.onChanged(v ?? false),
      title: Text.rich(TextSpan(
        text: 'He leído y acepto el ',
        children: [
          TextSpan(text: 'Aviso de privacidad', style: link, recognizer: _privacy),
          const TextSpan(text: ' y el '),
          TextSpan(
              text: 'tratamiento de mis datos y los términos',
              style: link,
              recognizer: _data),
          const TextSpan(text: '.'),
        ],
      )),
      subtitle: widget.showError
          ? Text('Debes aceptar para continuar', style: TextStyle(color: p.danger))
          : null,
    );
  }
}
