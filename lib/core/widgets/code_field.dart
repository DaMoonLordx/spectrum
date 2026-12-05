import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Campo para escribir un código numérico (correo o app de autenticación).
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.label,
    this.maxLength = 6,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final String? label;

  /// 6 para la app de autenticación; los códigos de correo pueden ser de 6 a 8.
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(maxLength),
      ],
      style: TextStyle(fontSize: maxLength > 6 ? 28 : 32, fontWeight: FontWeight.w800, letterSpacing: maxLength > 6 ? 8 : 12),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        hintText: '······',
        hintStyle: TextStyle(color: p.textMuted, letterSpacing: 12, fontSize: 32),
      ),
    );
  }
}
