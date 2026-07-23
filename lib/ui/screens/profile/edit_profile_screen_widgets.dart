part of 'edit_profile_screen.dart';

extension _EditProfileScreenWidgets on _EditProfileScreenState {
  Widget _buildAvatarSection() {
    final theme = context.appTheme;
    final photoUrl = _user?.photoURL;

    return GestureDetector(
      onTap: _uploadingPhoto ? null : _showPhotoOptions,
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: theme.muted,
                  shape: BoxShape.circle,
                  border: Border.all(color: theme.border, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: _uploadingPhoto
                    ? const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: _SimpleSpinner(),
                        ),
                      )
                    : photoUrl != null
                    ? Image(
                        image: DesignService.getSizedImageProvider(
                          photoUrl,
                          cacheWidth: 176,
                          cacheHeight: 176,
                        ),
                        width: 88,
                        height: 88,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        frameBuilder:
                            (context, child, frame, wasSynchronouslyLoaded) {
                              if (wasSynchronouslyLoaded || frame != null) {
                                return child;
                              }
                              return _initialsWidget();
                            },
                        errorBuilder: (context, error, stackTrace) =>
                            _initialsWidget(),
                      )
                    : _initialsWidget(),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: theme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.background, width: 2),
                  ),
                  child: Center(
                    child: HugeIcon(
                      icon: HugeIcons.strokeRoundedCamera01,
                      size: 14,
                      color: theme.background,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimens.gapS),
          Text(
            'Change Photo',
            style: AppTextStyles.label.copyWith(
              color: theme.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _initialsWidget() {
    final theme = context.appTheme;
    return Center(
      child: Text(
        _initials,
        style: AppTextStyles.screenTitle.copyWith(
          color: theme.textPrimary,
          fontSize: 32,
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    final theme = context.appTheme;
    return Text(
      text,
      style: AppTextStyles.label.copyWith(
        color: theme.textSecondary,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String placeholder) {
    final theme = context.appTheme;
    return _ProfileFieldShell(
      color: theme.card,
      child: EditableText(
        controller: controller,
        focusNode: _nameFocusNode,
        style: AppTextStyles.body.copyWith(color: theme.textPrimary),
        cursorColor: theme.primary,
        backgroundCursorColor: theme.muted,
        keyboardType: TextInputType.text,
        maxLines: 1,
        textInputAction: TextInputAction.done,
      ),
    );
  }

  Widget _buildReadOnly(String text) {
    final theme = context.appTheme;
    return _ProfileFieldShell(
      color: theme.muted,
      child: Text(
        text,
        style: AppTextStyles.body.copyWith(color: theme.textSecondary),
      ),
    );
  }
}

class _ProfileFieldShell extends StatelessWidget {
  final Color color;
  final Widget child;

  const _ProfileFieldShell({required this.color, required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    const radius = 18.0;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: theme.shadow.withValues(alpha: theme.isDark ? 0.22 : 0.07),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: theme.isDark
              ? const Color(0x3DFFFFFF)
              : const Color(0x9FFFFFFF),
          width: 0.8,
        ),
      ),
      child: IntrinsicHeight(
        child: LiquidGlass.withOwnLayer(
          settings: LiquidGlassSettings(
            thickness: 20,
            blur: 18,
            glassColor: theme.isDark
                ? Color.lerp(
                    color,
                    const Color(0xFF000000),
                    0.55,
                  )!.withValues(alpha: 0.22)
                : const Color(0x42FFFFFF),
            lightIntensity: theme.isDark ? 1.05 : 1.4,
            ambientStrength: theme.isDark ? 0.46 : 0.32,
            saturation: 1.08,
          ),
          shape: const LiquidRoundedSuperellipse(borderRadius: radius),
          clipBehavior: Clip.none,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: child,
          ),
        ),
      ),
    );
  }
}
