import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import '../../../services/auth_service.dart';
import '../../../services/design_service.dart';
import '../../../services/profile_service.dart';
import '../../widgets/misc/action_row.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/page_content.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/slide_route.dart';

part 'edit_profile_screen_widgets.dart';
part 'edit_profile_screen_components.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

enum _ButtonState { idle, saving, saved, error }

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _nameController;
  final FocusNode _nameFocusNode = FocusNode();
  _ButtonState _buttonState = _ButtonState.idle;
  bool _uploadingPhoto = false;
  String? _errorText;

  User? get _user => AuthService.currentUser;

  String get _initials {
    final name = _user?.displayName ?? '';
    final parts = name
        .split(' ')
        .where((part) => part.trim().isNotEmpty)
        .toList();
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    if (parts.isNotEmpty && parts[0].isNotEmpty) {
      return parts[0][0].toUpperCase();
    }
    return '?';
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: _user?.displayName ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      setState(() {
        _buttonState = _ButtonState.error;
        _errorText = 'Name cannot be empty.';
      });
      _revertButtonAfterDelay();
      return;
    }

    setState(() {
      _buttonState = _ButtonState.saving;
      _errorText = null;
    });

    try {
      await ProfileService.updateDisplayName(newName);
      if (mounted) {
        setState(() => _buttonState = _ButtonState.saved);
      }
      _revertButtonAfterDelay();
    } catch (_) {
      if (mounted) {
        setState(() {
          _buttonState = _ButtonState.error;
          _errorText = 'Failed to save';
        });
        _revertButtonAfterDelay();
      }
    }
  }

  void _revertButtonAfterDelay() {
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _buttonState = _ButtonState.idle);
    });
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (picked == null) return;

      setState(() => _uploadingPhoto = true);

      final bytes = await picked.readAsBytes();
      await ProfileService.uploadProfilePicture(bytes);

      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _uploadingPhoto = true);
    try {
      await ProfileService.removeProfilePicture();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  void _showPhotoOptions() {
    Navigator.of(context).push(
      FadeOverlayRoute(
        builder: (ctx) => _PhotoOptionSheet(
          hasPhoto: _user?.photoURL != null,
          onCamera: () {
            Navigator.of(ctx).pop();
            _pickAndUploadPhoto(ImageSource.camera);
          },
          onGallery: () {
            Navigator.of(ctx).pop();
            _pickAndUploadPhoto(ImageSource.gallery);
          },
          onRemove: () {
            Navigator.of(ctx).pop();
            _removePhoto();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      header: const AppHeader(showBackButton: true, title: 'Edit Profile'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            clipBehavior: Clip.none,
            child: AppPageContent(
              maxWidth: AppDimens.compactContentMaxWidth,
              minHorizontalPadding: AppDimens.gapL,
              maxHorizontalPadding: AppDimens.gapXL,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: _buildAvatarSection()),
                  const SizedBox(height: 28),
                  _buildLabel('Display Name'),
                  const SizedBox(height: 6),
                  _buildTextField(_nameController, 'Your name'),
                  const SizedBox(height: 20),
                  _buildLabel('Email'),
                  const SizedBox(height: 6),
                  _buildReadOnly(_user?.email ?? ''),
                  const SizedBox(height: AppDimens.gapL),
                  _SaveButton(
                    state: _buttonState,
                    errorText: _errorText,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
