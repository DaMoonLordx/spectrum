import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/gradient_background.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/widgets/screen_header.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../dashboard/domain/entities/dashboard_entities.dart';
import '../../domain/entities/client_entities.dart';
import '../widgets/profile_pickers.dart';
import '../controllers/profile_controller.dart';

/// Paso 2 de 3 tras registrarse: el cliente crea su perfil musical.
/// Al continuar se guarda y ya no vuelve a pedirse.
class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({super.key});

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _auth = Injector.authController;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _bioCtrl;

  late List<String> _genres;
  late List<String> _artists;
  late List<SharedSong> _songs;
  bool _genresError = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = Injector.profile.profile;
    _nameCtrl = TextEditingController(text: _auth.user?.name ?? '');
    _ageCtrl = TextEditingController(text: '${profile.age}');
    _bioCtrl = TextEditingController(text: profile.bio);
    _genres = [...profile.genres];
    _artists = [...profile.artists];
    _songs = [...profile.songs];
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _toggleGenre(String genre, bool select) {
    if (select && _genres.length >= MusicProfile.maxGenres) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Puedes elegir hasta 5 géneros')),
      );
      return;
    }
    setState(() {
      select ? _genres.add(genre) : _genres.remove(genre);
      _genresError = _genres.isEmpty;
    });
  }

  Future<void> _continue() async {
    FocusScope.of(context).unfocus();
    final formOk = _formKey.currentState!.validate();
    setState(() => _genresError = _genres.isEmpty);
    if (!formOk || _genres.isEmpty) return;

    setState(() => _saving = true);
    await Injector.player.stop();
    final name = _nameCtrl.text.trim();
    if (name != _auth.user?.name) {
      await _auth.updateName(name);
    }
    try {
      await Injector.profile.update((c) => c.copyWith(
            age: int.parse(_ageCtrl.text.trim()),
            bio: _bioCtrl.text.trim(),
            genres: _genres,
            artists: _artists,
            songs: _songs,
            setupDone: true,
          ));
    } on ProfileSaveException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Paso 2 de 3',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800)),
                    Text('Perfil musical',
                        style: TextStyle(color: p.textMuted)),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Crea tu perfil musical',
                            style: TextStyle(
                                fontSize: 30, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 20),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ListenableBuilder(
                              listenable: _nameCtrl,
                              builder: (_, _) => Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: UserAvatar(
                                    userId: Injector.authController.user?.id,
                                    name: _nameCtrl.text,
                                    size: 76,
                                    useAccent: true),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Nombre',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: _nameCtrl,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    autovalidateMode:
                                        AutovalidateMode.onUserInteraction,
                                    validator: Validators.fullName,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 88,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Edad',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 6),
                                  TextFormField(
                                    controller: _ageCtrl,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.next,
                                    autovalidateMode:
                                        AutovalidateMode.onUserInteraction,
                                    validator: Validators.age,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        ListenableBuilder(
                          listenable: _bioCtrl,
                          builder: (_, _) => Text(
                            'Descripción · ${_bioCtrl.text.trim().length}/120',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _bioCtrl,
                          maxLines: 2,
                          maxLength: 120,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          validator: Validators.bio,
                          decoration: const InputDecoration(
                            counterText: '',
                            hintText: 'Cuéntanos qué música te mueve',
                          ),
                        ),
                        const BlockTitle('Géneros', hint: 'elige hasta 5'),
                        GenrePicker(selected: _genres, onChanged: _toggleGenre),
                        if (_genresError)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text('Elige al menos un género',
                                style: TextStyle(color: p.danger)),
                          ),
                        const BlockTitle('Artistas favoritos'),
                        ArtistPicker(
                          selected: _artists,
                          onChanged: (list) => setState(() => _artists = list),
                        ),
                        const BlockTitle('Canciones favoritas',
                            hint: 'hasta 6, se comparan con otras personas'),
                        SongPicker(
                          songs: _songs,
                          maxSongs: MusicProfile.maxSongs,
                          onChanged: (list) => setState(() => _songs = list),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: GradientButton(
                  label: 'Continuar',
                  isLoading: _saving,
                  onPressed: _continue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
