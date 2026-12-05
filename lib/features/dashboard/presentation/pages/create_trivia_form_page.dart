import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/single_choice_chips.dart';
import '../../../client/domain/entities/client_entities.dart';
import '../../domain/entities/dashboard_entities.dart';

/// Formulario del ADMIN: crea una pregunta para el minijuego de trivia musical.
/// Se guarda en el almacenamiento local y aparece en la lista y en el juego.
class CreateTriviaFormPage extends StatefulWidget {
  const CreateTriviaFormPage({super.key});

  @override
  State<CreateTriviaFormPage> createState() => _CreateTriviaFormPageState();
}

class _CreateTriviaFormPageState extends State<CreateTriviaFormPage> {
  static const _letters = ['A', 'B', 'C', 'D'];
  static const _difficulties = ['Fácil', 'Media', 'Difícil'];

  final _formKey = GlobalKey<FormState>();
  final _questionCtrl = TextEditingController();
  final List<TextEditingController> _optionCtrls =
      List.generate(4, (_) => TextEditingController());
  int _correct = 0;
  String _difficulty = 'Media';
  GameType _game = GameType.trivia;
  bool _saving = false;

  @override
  void dispose() {
    _questionCtrl.dispose();
    for (final c in _optionCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final options = [for (final c in _optionCtrls) c.text.trim()];
    final duplicated = Validators.distinctOptions(options);
    if (duplicated != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(duplicated)));
      return;
    }

    setState(() => _saving = true);
    await Injector.triviaController.add(
      TriviaQuestion(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        question: _questionCtrl.text.trim(),
        options: options,
        correctIndex: _correct,
        difficulty: _difficulty,
        game: _game.name,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pregunta creada. Mírala en la pestaña Trivias.')),
    );
    _formKey.currentState!.reset();
    _questionCtrl.clear();
    for (final c in _optionCtrls) {
      c.clear();
    }
    setState(() {
      _saving = false;
      _correct = 0;
      _difficulty = 'Media';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nueva pregunta',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Elige a qué minijuego pertenece y se añadirá a su banco.',
                style: TextStyle(color: p.textMuted)),
            const SizedBox(height: 20),
            const Text('Minijuego',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SingleChoiceChips<GameType>(
              options: GameType.values,
              selected: _game,
              labelOf: (g) => g.title,
              onChanged: (g) => setState(() => _game = g),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _questionCtrl,
              maxLines: 2,
              maxLength: 140,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: (v) =>
                  Validators.minLength(v, 10, field: 'La pregunta'),
              decoration: const InputDecoration(labelText: 'Pregunta'),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < 4; i++) ...[
              TextFormField(
                controller: _optionCtrls[i],
                maxLength: 60,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (v) => Validators.requiredField(v,
                    field: 'La opción ${_letters[i]}'),
                decoration: InputDecoration(
                    labelText: 'Opción ${_letters[i]}', counterText: ''),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 4),
            const Text('Respuesta correcta',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SingleChoiceChips<int>(
              options: const [0, 1, 2, 3],
              selected: _correct,
              labelOf: (i) => _letters[i],
              onChanged: (v) => setState(() => _correct = v),
            ),
            const SizedBox(height: 20),
            const Text('Dificultad',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SingleChoiceChips<String>(
              options: _difficulties,
              selected: _difficulty,
              onChanged: (v) => setState(() => _difficulty = v),
            ),
            const SizedBox(height: 28),
            GradientButton(
              label: 'Crear pregunta',
              isLoading: _saving,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
