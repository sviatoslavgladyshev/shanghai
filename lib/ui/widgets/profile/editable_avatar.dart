import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../core/theme/theme.dart';
import '../loaders/custom_loader.dart';

/// Circular profile avatar with an optional compact camera edit badge.
class EditableAvatar extends StatelessWidget {
  final double size;
  final String? remoteUrl;
  final Uint8List? previewBytes;
  final String? initials;
  final bool showEditBadge;
  final bool uploading;
  final VoidCallback? onEdit;
  final String semanticsLabel;

  const EditableAvatar({
    super.key,
    required this.semanticsLabel,
    this.size = 96,
    this.remoteUrl,
    this.previewBytes,
    this.initials,
    this.showEditBadge = false,
    this.uploading = false,
    this.onEdit,
  });

  static const double badgeSize = 30;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final badgeInset = showEditBadge ? 2.0 : 0.0;
    final hitSize = size + (showEditBadge ? badgeSize * 0.35 : 0);

    return Semantics(
      button: onEdit != null,
      label: semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: uploading ? null : onEdit,
        child: SizedBox(
          width: hitSize,
          height: hitSize,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: _AvatarCircle(
                  size: size,
                  remoteUrl: remoteUrl,
                  previewBytes: previewBytes,
                  initials: initials,
                  uploading: uploading,
                ),
              ),
              if (showEditBadge)
                Positioned(
                  right: badgeInset,
                  bottom: badgeInset,
                  child: IgnorePointer(
                    child: Container(
                      width: badgeSize,
                      height: badgeSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.accent,
                        border: Border.all(
                          color: theme.isDark
                              ? const Color(0xFF1C1C1E)
                              : theme.background,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: theme.shadow.withValues(alpha: 0.14),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedCamera01,
                        color: const Color(0xFFFFFFFF),
                        size: 14,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarCircle extends StatelessWidget {
  final double size;
  final String? remoteUrl;
  final Uint8List? previewBytes;
  final String? initials;
  final bool uploading;

  const _AvatarCircle({
    required this.size,
    required this.uploading,
    this.remoteUrl,
    this.previewBytes,
    this.initials,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [theme.accent, theme.accentAlt],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (previewBytes != null)
            Image.memory(previewBytes!, fit: BoxFit.cover)
          else if (remoteUrl != null && remoteUrl!.trim().isNotEmpty)
            Image.network(
              remoteUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _AvatarFallback(initials: initials),
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return _AvatarFallback(initials: initials);
              },
            )
          else
            _AvatarFallback(initials: initials),
          if (uploading)
            ColoredBox(
              color: const Color(0x66000000),
              child: Center(
                child: CustomLoader(
                  size: size * 0.28,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  final String? initials;
  const _AvatarFallback({this.initials});

  @override
  Widget build(BuildContext context) {
    final clean = initials?.trim() ?? '';
    if (clean.isEmpty || clean == '?') {
      return Center(
        child: HugeIcon(
          icon: HugeIcons.strokeRoundedUser,
          color: const Color(0xFFFFFFFF),
          size: 32,
        ),
      );
    }
    return Center(
      child: Text(
        clean,
        style: context.appTheme.text.title.copyWith(
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
