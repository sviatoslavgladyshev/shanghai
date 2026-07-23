part of 'edit_profile_screen.dart';

class _PhotoOptionSheet extends StatelessWidget {
  final bool hasPhoto;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onRemove;

  const _PhotoOptionSheet({
    required this.hasPhoto,
    required this.onCamera,
    required this.onGallery,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: AppMotion.medium,
          curve: AppMotion.emphasize,
          builder: (context, value, child) {
            return Stack(
              children: [
                Positioned.fill(
                  child: ColoredBox(
                    color: AppColors.black.withValues(alpha: 0.28 * value),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Opacity(
                    opacity: value,
                    child: Transform.translate(
                      offset: Offset(0, 28 * (1 - value)),
                      child: child,
                    ),
                  ),
                ),
              ],
            );
          },
          child: GestureDetector(
            onTap: () {},
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                  bottom: Radius.circular(28),
                ),
                boxShadow: [
                  BoxShadow(
                    color: theme.shadow.withValues(
                      alpha: theme.isDark ? 0.44 : 0.16,
                    ),
                    blurRadius: 34,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(30),
                  bottom: Radius.circular(28),
                ),
                border: Border.all(
                  color: theme.isDark
                      ? const Color(0x45FFFFFF)
                      : const Color(0xE0FFFFFF),
                  width: 1,
                ),
              ),
              child: LiquidGlass.withOwnLayer(
                settings: LiquidGlassSettings(
                  thickness: theme.isDark ? 24 : 20,
                  blur: 22,
                  glassColor: theme.isDark
                      ? const Color(0x30000000)
                      : const Color(0xA6FFFFFF),
                  lightIntensity: theme.isDark
                      ? 1.05
                      : theme.glassLightIntensity,
                  ambientStrength: theme.isDark
                      ? 0.5
                      : theme.glassAmbientStrength,
                  saturation: theme.isDark ? 1.08 : 1.16,
                ),
                shape: const LiquidRoundedSuperellipse(borderRadius: 30),
                clipBehavior: Clip.antiAlias,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppDimens.gapM,
                      18,
                      AppDimens.gapM,
                      26,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: AppDimens.sheetHandleWidth,
                          height: AppDimens.sheetHandleHeight,
                          decoration: BoxDecoration(
                            color: theme.textMuted.withValues(alpha: 0.48),
                            borderRadius: BorderRadius.circular(
                              AppDimens.radiusXS,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'Profile Photo',
                          style: AppTextStyles.sectionTitle.copyWith(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppDimens.gapM),
                        AppActionRow(
                          leading: HugeIcon(
                            icon: HugeIcons.strokeRoundedCamera01,
                            size: AppDimens.iconSizeL,
                            color: theme.textPrimary,
                          ),
                          title: 'Take Photo',
                          onTap: onCamera,
                          showChevron: false,
                          titleStyle: AppTextStyles.body.copyWith(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                        AppActionRow(
                          leading: HugeIcon(
                            icon: HugeIcons.strokeRoundedImage02,
                            size: AppDimens.iconSizeL,
                            color: theme.textPrimary,
                          ),
                          title: 'Choose from Library',
                          onTap: onGallery,
                          showChevron: false,
                          titleStyle: AppTextStyles.body.copyWith(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 14,
                          ),
                        ),
                        if (hasPhoto)
                          AppActionRow(
                            leading: HugeIcon(
                              icon: HugeIcons.strokeRoundedDelete02,
                              size: AppDimens.iconSizeL,
                              color: theme.destructive,
                            ),
                            title: 'Remove Photo',
                            onTap: onRemove,
                            destructive: true,
                            showChevron: false,
                            titleStyle: AppTextStyles.body.copyWith(
                              color: theme.destructive,
                              fontWeight: FontWeight.w500,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                          ),
                      ],
                    ),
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

class _SaveButton extends StatefulWidget {
  final _ButtonState state;
  final String? errorText;
  final VoidCallback onPressed;

  const _SaveButton({
    required this.state,
    required this.onPressed,
    this.errorText,
  });

  @override
  State<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<_SaveButton> {
  bool _pressed = false;

  String get _label {
    switch (widget.state) {
      case _ButtonState.idle:
        return 'Save Changes';
      case _ButtonState.saving:
        return 'Saving…';
      case _ButtonState.saved:
        return 'Saved ✓';
      case _ButtonState.error:
        return widget.errorText ?? 'Error';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final fillColor = theme.isDark ? AppColors.white : AppColors.black;
    final textColor = theme.isDark ? AppColors.black : AppColors.white;
    final rimColor = theme.isDark
        ? AppColors.black.withValues(alpha: 0.42)
        : AppColors.white.withValues(alpha: 0.8);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.state == _ButtonState.saving ? null : widget.onPressed,
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: AppMotion.tap,
        child: AnimatedContainer(
          duration: AppMotion.overlay,
          curve: AppMotion.emphasize,
          width: double.infinity,
          height: AppDimens.buttonHeight,
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: theme.shadow.withValues(
                  alpha: theme.isDark ? 0.22 : 0.18,
                ),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: rimColor, width: _pressed ? 1.4 : 1.0),
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              child: Text(
                _label,
                key: ValueKey<String>(_label),
                style: AppTextStyles.body.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SimpleSpinner extends StatefulWidget {
  const _SimpleSpinner();

  @override
  State<_SimpleSpinner> createState() => _SimpleSpinnerState();
}

class _SimpleSpinnerState extends State<_SimpleSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) => Transform.rotate(
        angle: _ctrl.value * 6.2832,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: theme.border, width: 2.5),
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: theme.primary,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
