import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/confirm_dialogs.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/spectrum_card.dart';
import '../../domain/entities/client_entities.dart';
import '../../domain/game_bank.dart';
import '../../../music/data/music_models.dart';
import '../../../music/presentation/preview_player.dart';
import '../../../social/domain/social_entities.dart';
import '../controllers/game_controller.dart';

/// Partida de un minijuego: hasta 10 preguntas con canciones reales de
/// Spotify, cuenta regresiva y puntos. El tiempo por pregunta depende de la
/// dificultad del perfil.
class GamePlayPage extends StatefulWidget {
  const GamePlayPage({super.key, required this.type});

  final GameType type;

  @override
  State<GamePlayPage> createState() => _GamePlayPageState();
}

class _GamePlayPageState extends State<GamePlayPage> {
  static const _letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  List<GameQuestion> _questions = [];
  late int _total;
  bool _loading = true;
  String? _loadError;
  int _round = 0; // para ignorar cargas de una partida anterior
  Timer? _timer;
  int _index = 0;
  int _score = 0;
  int _correct = 0;
  final List<String> _correctIds = []; // preguntas acertadas (para no repetir puntos)
  int _left = 0;
  int? _picked; // -1 = se acabó el tiempo
  bool _finished = false;
  int _earned = 0; // puntos que de verdad cuentan
  int _repeated = 0; // respuestas repetidas (no suman)
  GameOutcome? _outcome;

  // Guardado en el servidor (temporada y ranking).
  bool _saving = false;
  GameStatus? _saved;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _total = widget.type == GameType.lightning
        ? GameBank.lightningSeconds
        : Injector.profile.profile.difficulty.secondsPerQuestion;
    _load(); // los valores iniciales ya son los de una partida nueva
  }

  /// "Jugar de nuevo" / "Reintentar".
  Future<void> _newGame() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _index = 0;
      _score = 0;
      _correct = 0;
      _correctIds.clear();
      _picked = null;
      _finished = false;
      _outcome = null;
      _saved = null;
      _saveError = null;
    });
    await _load();
  }

  Future<void> _load() async {
    final round = ++_round;
    _timer?.cancel();
    try {
      final questions = await GameBank.build(
        widget.type,
        api: Injector.music,
        audio: Injector.audio,
        adminTrivias: Injector.triviaController.items,
        favoriteGenres: Injector.profile.profile.genres,
        seen: Injector.games.seenIds,
      );
      if (!mounted || round != _round) return;
      setState(() {
        _questions = questions;
        _loading = false;
        _left = _total;
      });
      _showQuestion();
    } on MusicApiException catch (e) {
      if (!mounted || round != _round) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    }
  }

  /// En los modos con audio suena la muestra real antes de correr el tiempo.
  Future<void> _showQuestion() async {
    final q = _questions[_index];
    final song = q.song;
    if (q.autoplay && song != null) {
      final index = _index;
      final error = await Injector.player.play(song, record: false);
      if (!mounted || index != _index || _finished) return;
      if (error != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error)));
      }
    } else {
      await Injector.player.stop();
    }
    if (mounted && _picked == null && !_finished) _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _left = _total;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) {
        t.cancel();
        setState(() => _picked ??= -1);
      }
    });
  }

  void _answer(int i) {
    if (_picked != null) return;
    _timer?.cancel();
    final isRight = i == _questions[_index].correctIndex;
    setState(() {
      _picked = i;
      if (isRight) {
        _correct++;
        _correctIds.add(_questions[_index].id);
        final points = 50 + _left * 3;
        // En la ronda relámpago (6 s) los puntos valen doble.
        _score += widget.type == GameType.lightning ? points * 2 : points;
      }
    });
  }

  void _next() {
    if (_index >= _questions.length - 1) {
      _timer?.cancel();
      Injector.player.stop();
      // Solo suman las preguntas que no acertaste en los últimos días.
      final fresh = Injector.games.newCount(_correctIds);
      _repeated = _correct - fresh;
      _earned = _correct == 0 ? 0 : (_score * fresh / _correct).floor();
      final outcome = Injector.games.finish(widget.type, _earned);
      Injector.games.markSeen(_correctIds);
      setState(() {
        _outcome = outcome;
        _finished = true;
      });
      _saveScore();
      return;
    }
    setState(() {
      _index++;
      _picked = null;
      _left = _total;
    });
    _showQuestion();
  }

  /// Suma la partida a la temporada y al total en el servidor.
  Future<void> _saveScore() async {
    final hub = Injector.socialHub;
    if (!hub.isActive) return;
    setState(() {
      _saving = true;
      _saved = null;
      _saveError = null;
    });
    final status = await hub.submitScore(widget.type, _score, _correct,
        Injector.profile.profile.difficulty,
        correctIds: List<String>.of(_correctIds));
    if (!mounted) return;
    setState(() {
      _saving = false;
      _saved = status;
      _saveError = status == null ? hub.lastScoreError : null;
    });
  }

  Future<void> _confirmExit() async {
    final ok = await showConfirmDialog(
      context,
      title: '¿Salir de la partida?',
      message: 'Perderás el progreso de esta partida.',
      confirmLabel: 'Salir',
      cancelLabel: 'Seguir jugando',
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _round++;
    // Se detiene el audio fuera del desmontaje del árbol de widgets.
    Future.microtask(Injector.player.stop);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _finished || _loading || _loadError != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        body: GradientBackground(
          child: SafeArea(
            child: _loading
                ? _loadingView(context)
                : _loadError != null
                    ? _errorView(context, _loadError!)
                    : _finished
                        ? _results(context)
                        : _question(context),
          ),
        ),
      ),
    );
  }

  Widget _question(BuildContext context) {
    final p = context.palette;
    final q = _questions[_index];
    final answered = _picked != null;
    final isLast = _index >= _questions.length - 1;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Salir',
                icon: const Icon(Icons.close),
                onPressed: _confirmExit,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.type.title,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
                    Text('Pregunta ${_index + 1} de ${_questions.length}',
                        style: TextStyle(color: p.textMuted)),
                  ],
                ),
              ),
              SizedBox(
                width: 60,
                height: 60,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: (_left.clamp(0, _total)) / _total,
                        strokeWidth: 5,
                        color: _left <= 5 ? p.danger : p.highlight,
                        backgroundColor: p.field,
                      ),
                    ),
                    Text('${_left < 0 ? 0 : _left}',
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_index + 1) / _questions.length,
              minHeight: 8,
              color: p.accent,
              backgroundColor: p.field,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Puntos', style: TextStyle(color: p.textMuted)),
              Text('$_score',
                  style: TextStyle(
                      color: p.highlight,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
            children: [
              SpectrumCard(
                radius: 26,
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(q.prompt,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800, height: 1.3)),
                    // "Por la portada": la portada se ve antes de responder.
                    if (q.song != null && q.showCover && !answered) ...[
                      const SizedBox(height: 14),
                      Center(child: SongCover(song: q.song!, size: 170, radius: 20)),
                    ],
                    if (q.song != null && (q.autoplay || answered)) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          // El nombre de la canción solo se ve al responder.
                          if (answered) ...[
                            SongCover(song: q.song!, size: 52),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(q.song!.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800)),
                                  Text(
                                      q.song!.year == null
                                          ? q.song!.artist
                                          : '${q.song!.artist} · ${q.song!.year}',
                                      style: TextStyle(color: p.textMuted)),
                                ],
                              ),
                            ),
                          ] else
                            Expanded(
                              child: Text('Escucha la muestra de 30 s',
                                  style: TextStyle(color: p.textMuted)),
                            ),
                          PlayPreviewButton(song: q.song!, size: 36),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              for (var i = 0; i < q.options.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _OptionTile(
                    letter: _letters[i],
                    text: q.options[i],
                    state: !answered
                        ? _OptionState.idle
                        : i == q.correctIndex
                            ? _OptionState.correct
                            : i == _picked
                                ? _OptionState.wrong
                                : _OptionState.idle,
                    onTap: answered ? null : () => _answer(i),
                  ),
                ),
              if (answered)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _picked == q.correctIndex
                        ? '¡Correcto!'
                        : _picked == -1
                            ? 'Se acabó el tiempo'
                            : 'Casi. La respuesta era ${q.options[q.correctIndex]}.',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _picked == q.correctIndex ? p.highlight : p.danger,
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: GradientButton(
            label: isLast ? 'Ver resultados' : 'Siguiente',
            onPressed: answered ? _next : null,
          ),
        ),
      ],
    );
  }

  Widget _loadingView(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text('Buscando canciones en Spotify…',
              style: TextStyle(color: context.palette.textMuted)),
        ],
      ),
    );
  }

  Widget _errorView(BuildContext context, String message) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off, size: 48, color: p.textMuted),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 20),
            GradientButton(label: 'Reintentar', onPressed: _newGame),
            const SizedBox(height: 12),
            OutlinedPillButton(
              label: 'Volver a juegos',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final p = context.palette;
    final outcome = _outcome;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration:
                  BoxDecoration(shape: BoxShape.circle, gradient: p.gradient),
              child: Icon(
                  (outcome?.isRecord ?? false)
                      ? Icons.emoji_events
                      : Icons.music_note,
                  color: p.onAccent,
                  size: 48),
            ),
            const SizedBox(height: 20),
            const Text('¡Partida terminada!',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('$_correct de ${_questions.length} correctas',
                style: TextStyle(color: p.textMuted, fontSize: 16)),
            const SizedBox(height: 16),
            Text('${Formatters.points(_saved?.awarded ?? _earned)} pts',
                style: TextStyle(
                    color: p.highlight,
                    fontSize: 44,
                    fontWeight: FontWeight.w900)),
            if ((_saved?.repeated ?? _repeated) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${_saved?.repeated ?? _repeated} respuesta(s) ya las habías acertado '
                  'hace poco y no suman puntos. ¡Prueba otro modo o vuelve en unos días!',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textMuted, fontSize: 13),
                ),
              ),
            if (_saved?.capped ?? false)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Llegaste al tope de puntos de hoy. Mañana sigues sumando.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textMuted, fontSize: 13)),
              ),
            const SizedBox(height: 8),
            Text(
              (outcome?.isRecord ?? false)
                  ? '¡Nuevo récord personal!'
                  : 'Tu récord: ${Formatters.points(outcome?.previousBest ?? 0)} pts',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            if (_saving)
              Text('Sumando a la temporada…', style: TextStyle(color: p.textMuted))
            else if (_saved != null)
              Text(
                '+${Formatters.points(_saved!.awarded ?? _earned)} a la temporada · '
                'llevas ${Formatters.points(_saved!.seasonPoints)} pts\n'
                'Rango: ${_saved!.rank.emoji} ${_saved!.rank.label} '
                '(${Formatters.points(_saved!.totalPoints)} pts en total)',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.highlight, fontWeight: FontWeight.w700),
              )
            else if (_saveError != null)
              Text('No se sumó a la temporada: $_saveError',
                  textAlign: TextAlign.center, style: TextStyle(color: p.danger)),
            const SizedBox(height: 28),
            GradientButton(
              label: 'Jugar de nuevo',
              onPressed: _newGame,
            ),
            const SizedBox(height: 12),
            OutlinedPillButton(
              label: 'Volver a juegos',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

enum _OptionState { idle, correct, wrong }

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.letter,
    required this.text,
    required this.state,
    required this.onTap,
  });

  final String letter;
  final String text;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final border = switch (state) {
      _OptionState.correct => p.highlight,
      _OptionState.wrong => p.danger,
      _OptionState.idle => p.border,
    };
    final fill = switch (state) {
      _OptionState.correct => p.highlight.withAlpha(40),
      _OptionState.wrong => p.danger.withAlpha(40),
      _OptionState.idle => p.surface,
    };
    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
            color: border, width: state == _OptionState.idle ? 1 : 2.5),
      ),
      child: InkWell(
        customBorder:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: p.accent,
                child: Text(letter,
                    style: TextStyle(
                        color: p.onAccent, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(text,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
