import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';

import '../../../../core/di/injector.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../core/geo/place_picker.dart';
import '../../../../core/widgets/sub_page.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/domain/entities/user_role.dart';
import '../../../client/domain/music_catalog.dart';
import '../../../client/presentation/controllers/profile_controller.dart';

/// Editar perfil. El CLIENTE edita nombre, usuario, edad, ciudad y descripción;
/// Admin y Operador solo pueden cambiar su nombre.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _auth = Injector.authController;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _userCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _bioCtrl;
  late final bool _isClient;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final profile = Injector.profile.profile;
    _isClient = _auth.user?.role == UserRole.cliente;
    _nameCtrl = TextEditingController(text: _auth.user?.name ?? '');
    _userCtrl = TextEditingController(text: profile.username);
    _ageCtrl = TextEditingController(text: '${profile.age}');
    _cityCtrl = TextEditingController(text: profile.city);
    _bioCtrl = TextEditingController(text: profile.bio);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _ageCtrl.dispose();
    _cityCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCity() async {
    FocusScope.of(context).unfocus();
    final city = await pickPlace(context);
    if (city != null && mounted) setState(() => _cityCtrl.text = city);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final name = _nameCtrl.text.trim();
    if (name != _auth.user?.name) {
      final ok = await _auth.updateName(name);
      if (!ok) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_auth.error ?? 'No se pudo guardar')),
        );
        return;
      }
    }
    if (_isClient) {
      try {
        await Injector.profile.update((c) => c.copyWith(
              username: _userCtrl.text.trim().replaceFirst('@', ''),
              age: int.parse(_ageCtrl.text.trim()),
              city: _cityCtrl.text.trim(),
              bio: _bioCtrl.text.trim(),
            ));
      } on ProfileSaveException catch (e) {
        if (!mounted) return;
        setState(() => _saving = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
        return;
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Perfil actualizado')));
    Navigator.of(context).pop();
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      );

  bool _uploadingPhoto = false;

  static String? _mimeOf(XFile f) {
    final m = f.mimeType;
    if (m != null && m.startsWith('image/')) return m == 'image/jpg' ? 'image/jpeg' : m;
    final n = f.name.toLowerCase();
    if (n.endsWith('.png')) return 'image/png';
    if (n.endsWith('.webp')) return 'image/webp';
    if (n.endsWith('.jpg') || n.endsWith('.jpeg')) return 'image/jpeg';
    return null;
  }

  /// Foto de perfil: elegir de la galería, tomar una o quitarla.
  Future<void> _changePhoto() async {
    final messenger = ScaffoldMessenger.of(context);
    final user = Injector.authController.user;
    if (user == null) return;
    if (!Injector.avatars.isAvailable) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Las fotos de perfil necesitan conexión con Supabase')));
      return;
    }
    final canCamera = !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final hasPhoto = Injector.avatars.urlFor(user.id) != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            if (canCamera)
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Tomar una foto'),
                onTap: () => Navigator.of(ctx).pop('camera'),
              ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Quitar foto'),
                onTap: () => Navigator.of(ctx).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    setState(() => _uploadingPhoto = true);
    try {
      if (choice == 'remove') {
        await Injector.avatars.remove(user.id);
        messenger.showSnackBar(const SnackBar(content: Text('Foto quitada')));
        return;
      }
      final picked = await ImagePicker().pickImage(
        source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 85,
      );
      if (picked == null) return; // canceló
      final mime = _mimeOf(picked);
      if (mime == null) {
        messenger.showSnackBar(const SnackBar(
            content: Text('Elige una imagen JPG, PNG o WebP')));
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.length > 2 * 1024 * 1024) {
        messenger.showSnackBar(const SnackBar(
            content: Text('La imagen pesa más de 2 MB. Elige una más ligera')));
        return;
      }
      await Injector.avatars.upload(user.id, bytes, mime);
      messenger.showSnackBar(const SnackBar(content: Text('Foto actualizada')));
    } catch (e) {
      debugPrint('Error con la foto de perfil: $e');
      messenger.showSnackBar(const SnackBar(
          content: Text('No se pudo guardar la foto. Inténtalo de nuevo')));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SubPage(
      title: 'Editar perfil',
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GradientButton(
              label: 'Guardar cambios', isLoading: _saving, onPressed: _save),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar', style: TextStyle(fontSize: 17)),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Center(
              child: GestureDetector(
                onTap: _uploadingPhoto ? null : _changePhoto,
                child: ListenableBuilder(
                  listenable: _nameCtrl,
                  builder: (_, _) => UserAvatar(
                      userId: Injector.authController.user?.id,
                      name: _nameCtrl.text,
                      size: 104,
                      useAccent: true),
                ),
              ),
            ),
            Center(
              child: TextButton(
                onPressed: _uploadingPhoto ? null : _changePhoto,
                child: _uploadingPhoto
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Text('Cambiar foto',
                        style: TextStyle(fontSize: 17)),
              ),
            ),
            _label('Nombre'),
            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              validator: Validators.fullName,
            ),
            if (_isClient) ...[
              _label('Nombre de usuario'),
              TextFormField(
                controller: _userCtrl,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: Validators.username,
                decoration: const InputDecoration(prefixText: '@'),
              ),
              const SizedBox(height: 6),
              MutedText('Así te encontrarán otras personas', size: 13),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label('Edad'),
                        TextFormField(
                          controller: _ageCtrl,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          validator: Validators.age,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label('Ciudad'),
                        TextFormField(
                          controller: _cityCtrl,
                          readOnly: true,
                          onTap: _pickCity,
                          maxLines: 2,
                          minLines: 1,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          validator: Validators.city,
                          decoration: InputDecoration(
                            suffixIcon: IconButton(
                              tooltip: 'Elegir ciudad',
                              icon: const Icon(Icons.arrow_drop_down),
                              onPressed: _pickCity,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              _label('Descripción'),
              TextFormField(
                controller: _bioCtrl,
                maxLines: 2,
                maxLength: 120,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: Validators.bio,
                decoration: const InputDecoration(counterText: ''),
              ),
              ListenableBuilder(
                listenable: _bioCtrl,
                builder: (_, _) => Text(
                  '${_bioCtrl.text.trim().length} / 120 caracteres',
                  style: TextStyle(color: p.textMuted, fontSize: 13),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
