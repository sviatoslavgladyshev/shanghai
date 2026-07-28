import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import '../../../features/discovery/profile_avatar_service.dart';
import '../../../l10n/app_strings.dart';
import '../misc/slide_route.dart';
import '../modals/confirm_dialog.dart';

enum AvatarSheetAction { camera, library, delete, cancel }

/// Opens the avatar edit sheet, optional preview, and upload/remove flow.
///
/// Returns `true` when the avatar was changed (uploaded or removed).
Future<bool> startAvatarEditFlow(
  BuildContext context, {
  required bool hasExistingAvatar,
}) async {
  final action = await showAvatarActionSheet(
    context,
    hasExistingAvatar: hasExistingAvatar,
  );
  if (action == null || action == AvatarSheetAction.cancel) return false;
  if (!context.mounted) return false;

  final strings = AppStrings.of(context);
  final service = ProfileAvatarService.instance;

  if (action == AvatarSheetAction.delete) {
    final confirmed = await showConfirmDialog(
      context,
      title: strings.profileDeletePhotoTitle,
      body: strings.profileDeletePhotoBody,
      confirmLabel: strings.profileDeletePhotoConfirm,
      isDestructive: true,
    );
    if (confirmed != true || !context.mounted) return false;
    try {
      await service.remove();
      return true;
    } catch (e) {
      debugPrint('[Avatar] delete failed: $e');
      if (context.mounted) {
        await _showMessage(context, strings.profilePhotoErrorGeneric);
      }
      return false;
    }
  }

  final source = action == AvatarSheetAction.camera
      ? ImageSource.camera
      : ImageSource.gallery;

  late final XFile? picked;
  try {
    picked = await service.pickImage(source);
  } on PlatformException catch (e) {
    debugPrint('[Avatar] picker permission: ${e.code}');
    if (!context.mounted) return false;
    await _handlePermissionDenied(context, source: source);
    return false;
  } catch (e) {
    debugPrint('[Avatar] picker failed: $e');
    if (context.mounted) {
      await _showMessage(context, strings.profilePhotoErrorGeneric);
    }
    return false;
  }

  if (picked == null || !context.mounted) return false;

  Uint8List processed;
  try {
    final raw = await picked.readAsBytes();
    processed = service.processForAvatar(raw);
  } catch (e) {
    debugPrint('[Avatar] process failed: $e');
    if (context.mounted) {
      await _showMessage(context, strings.profilePhotoErrorProcess);
    }
    return false;
  }

  if (!context.mounted) return false;
  final confirmed = await showAvatarPreviewSheet(context, bytes: processed);
  if (confirmed != true || !context.mounted) {
    service.clearPreview();
    return false;
  }

  // Optimistic local preview while network upload runs.
  service.session.value = AvatarSessionState(previewBytes: processed);

  try {
    await service.uploadProcessed(processed);
    return true;
  } catch (e) {
    debugPrint('[Avatar] upload failed: $e');
    service.restoreAfterFailedUpload();
    if (!context.mounted) return false;
    final retry = await showConfirmDialog(
      context,
      title: strings.profilePhotoUploadFailedTitle,
      body: strings.profilePhotoUploadFailedBody,
      confirmLabel: strings.profilePhotoRetry,
    );
    if (retry == true && context.mounted) {
      try {
        await service.uploadProcessed(processed);
        return true;
      } catch (retryError) {
        debugPrint('[Avatar] retry failed: $retryError');
        service.restoreAfterFailedUpload();
        if (context.mounted) {
          await _showMessage(context, strings.profilePhotoErrorGeneric);
        }
      }
    }
    return false;
  }
}

Future<AvatarSheetAction?> showAvatarActionSheet(
  BuildContext context, {
  required bool hasExistingAvatar,
}) {
  return Navigator.of(context).push<AvatarSheetAction>(
    FadeOverlayRoute(
      builder: (_) => _AvatarActionSheet(hasExistingAvatar: hasExistingAvatar),
    ),
  );
}

Future<bool?> showAvatarPreviewSheet(
  BuildContext context, {
  required Uint8List bytes,
}) {
  return Navigator.of(context).push<bool>(
    FadeOverlayRoute(builder: (_) => _AvatarPreviewSheet(bytes: bytes)),
  );
}

Future<void> _handlePermissionDenied(
  BuildContext context, {
  required ImageSource source,
}) async {
  final strings = AppStrings.of(context);
  final body = source == ImageSource.camera
      ? strings.profilePhotoCameraPermissionBody
      : strings.profilePhotoLibraryPermissionBody;
  final open = await showConfirmDialog(
    context,
    title: strings.profilePhotoPermissionTitle,
    body: body,
    confirmLabel: strings.profilePhotoOpenSettings,
  );
  if (open == true) {
    await Geolocator.openAppSettings();
  }
}

Future<void> _showMessage(BuildContext context, String message) {
  return showConfirmDialog(
    context,
    title: AppStrings.of(context).profilePhotoErrorTitle,
    body: message,
    confirmLabel: 'OK',
  );
}

class _AvatarActionSheet extends StatelessWidget {
  final bool hasExistingAvatar;

  const _AvatarActionSheet({required this.hasExistingAvatar});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return GestureDetector(
      onTap: () => Navigator.of(context).pop(AvatarSheetAction.cancel),
      child: ColoredBox(
        color: AppColors.overlay,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {},
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _SheetCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                          child: Text(
                            strings.profileChangePhotoSemantics,
                            textAlign: TextAlign.center,
                            style: theme.text.caption.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        _SheetAction(
                          key: const ValueKey('avatar-action-camera'),
                          icon: HugeIcons.strokeRoundedCamera01,
                          label: strings.profilePhotoTake,
                          onTap: () => Navigator.of(
                            context,
                          ).pop(AvatarSheetAction.camera),
                        ),
                        _divider(theme),
                        _SheetAction(
                          key: const ValueKey('avatar-action-library'),
                          icon: HugeIcons.strokeRoundedImageAdd01,
                          label: strings.profilePhotoChooseLibrary,
                          onTap: () => Navigator.of(
                            context,
                          ).pop(AvatarSheetAction.library),
                        ),
                        if (hasExistingAvatar) ...[
                          _divider(theme),
                          _SheetAction(
                            key: const ValueKey('avatar-action-delete'),
                            icon: HugeIcons.strokeRoundedDelete02,
                            label: strings.profilePhotoRemove,
                            destructive: true,
                            onTap: () => Navigator.of(
                              context,
                            ).pop(AvatarSheetAction.delete),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _SheetCard(
                    child: _SheetAction(
                      key: const ValueKey('avatar-action-cancel'),
                      icon: HugeIcons.strokeRoundedCancel01,
                      label: strings.profilePhotoCancel,
                      emphasize: true,
                      onTap: () =>
                          Navigator.of(context).pop(AvatarSheetAction.cancel),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _divider(AppThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: ColoredBox(
        color: theme.glassBorder.withValues(alpha: 0.55),
        child: const SizedBox(height: 0.5, width: double.infinity),
      ),
    );
  }
}

class _AvatarPreviewSheet extends StatelessWidget {
  final Uint8List bytes;

  const _AvatarPreviewSheet({required this.bytes});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;

    return GestureDetector(
      onTap: () => Navigator.of(context).pop(false),
      child: ColoredBox(
        color: AppColors.overlay,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: GestureDetector(
            onTap: () {},
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + bottom),
              child: _SheetCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        strings.profilePhotoPreviewTitle,
                        style: theme.text.title,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.profilePhotoPreviewHint,
                        textAlign: TextAlign.center,
                        style: theme.text.caption,
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: 168,
                        height: 168,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: theme.glassBorder),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.memory(bytes, fit: BoxFit.cover),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _PreviewButton(
                              label: strings.profilePhotoCancel,
                              onTap: () => Navigator.of(context).pop(false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _PreviewButton(
                              label: strings.profilePhotoSave,
                              filled: true,
                              onTap: () => Navigator.of(context).pop(true),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetCard extends StatelessWidget {
  final Widget child;
  const _SheetCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    const radius = 24.0;
    final glass = theme.isDark
        ? const Color(0x2E000000)
        : const Color(0xE8FFFFFF);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.4 : 0.14),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: theme.isDark ? const Color(0x42FFFFFF) : theme.glassBorder,
          width: 0.9,
        ),
      ),
      child: LiquidGlass.withOwnLayer(
        settings: theme.cleanGlassSettings(
          thickness: theme.isDark ? 20 : 12,
          blur: theme.isDark ? 18 : 14,
          glassColor: glass,
        ),
        shape: const LiquidRoundedSuperellipse(borderRadius: radius),
        clipBehavior: Clip.none,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: child,
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final bool emphasize;

  const _SheetAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final color = destructive
        ? theme.destructive
        : emphasize
        ? theme.textPrimary
        : theme.textPrimary;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                HugeIcon(icon: icon, color: color, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: theme.text.label.copyWith(
                      color: color,
                      fontWeight: emphasize || destructive
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool filled;

  const _PreviewButton({
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final bg = filled
        ? theme.accent.withValues(alpha: 0.92)
        : (theme.isDark ? const Color(0x24000000) : theme.glassCard);
    final fg = filled ? const Color(0xFFFFFFFF) : theme.textPrimary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: filled ? null : Border.all(color: theme.glassBorder),
        ),
        child: Text(
          label,
          style: theme.text.label.copyWith(
            color: fg,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
