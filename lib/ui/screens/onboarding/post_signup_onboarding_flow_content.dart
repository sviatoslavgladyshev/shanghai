part of 'post_signup_onboarding_flow_screen.dart';

extension _PostSignupOnboardingFlowContent
    on _PostSignupOnboardingFlowScreenState {
  /// Shows only the incoming step, fading it in — the outgoing step is
  /// dropped immediately instead of being kept around to cross-fade
  /// underneath it, so differently-shaped question content never overlaps.
  Widget _questionStepLayoutBuilder(
    Widget? currentChild,
    List<Widget> previousChildren,
  ) => currentChild ?? const SizedBox.shrink();

  Widget _buildQuestionnaire() {
    final theme = context.appTheme;
    final totalSteps = onboardingQuestions.length;
    final currentQuestion = onboardingQuestions[_questionStep];

    return ScreenScaffold(
      bodyColor: theme.background,
      statusBarColor: theme.background,
      bottomSafeAreaColor: theme.card,
      header: AppHeader(
        totalSteps: totalSteps,
        currentStep: _questionStep,
        showBorder: false,
      ),
      footer: _buildQuestionnaireActions(),
      children: [
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: AppMotion.fast,
          transitionBuilder: (child, animation) =>
              AppTransitions.fade(child: child, animation: animation),
          layoutBuilder: _questionStepLayoutBuilder,
          child: KeyedSubtree(
            key: ValueKey(_questionStep),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.gapM,
                  ),
                  child: Text(
                    currentQuestion.title,
                    style: AppTextStyles.title.copyWith(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimens.gapM,
                  ),
                  child: Text(
                    currentQuestion.subtitle,
                    style: AppTextStyles.body.copyWith(
                      color: theme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Expanded(
          // Slide-only transition, deliberately not AppTransitions.fade —
          // the incoming content here is the question grid, which for
          // several steps (room/budget/style/palette) renders live
          // LiquidGlass.withOwnLayer shapes. Wrapping live glass content in
          // a FadeTransition/Opacity is an Impeller anti-pattern (see the
          // _HomeScanCtaCard fix in home_screen_widgets.dart): the engine
          // can't inline opacity into the shader's Contents, so the glass
          // layer's cached backdrop texture corrupts/desyncs and costs a
          // dropped frame on every single question-step change.
          child: AnimatedSwitcher(
            duration: AppMotion.medium,
            transitionBuilder: (child, animation) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: AppMotion.emphasize,
                reverseCurve: AppMotion.exit,
              );
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.02),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              );
            },
            layoutBuilder: _questionStepLayoutBuilder,
            child: KeyedSubtree(
              key: ValueKey(_questionStep),
              child: _buildQuestionContent(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionContent() {
    switch (_questionStep) {
      case 0:
        return DynamicGrid<IconOption>(
          options: roomOptions,
          crossAxisCount: _questionImageGridColumns(context),
          spacing: AppDimens.gapM,
          itemBuilder: (item) => ImageCard(
            imageAssetPath: item.image!,
            label: item.label,
            isSelected: _selectedRoom == item.label,
            onTap: () => setState(() => _selectedRoom = item.label),
          ),
        );
      case 1:
        return DynamicGrid<BudgetOption>(
          options: budgetOptions,
          crossAxisCount: _questionImageGridColumns(context),
          spacing: AppDimens.gapM,
          itemBuilder: (item) => ImageCard(
            imageAssetPath: item.image!,
            label: item.label,
            isSelected: _selectedBudget == item.label,
            onTap: () => setState(() => _selectedBudget = item.label),
          ),
        );
      case 2:
        return DynamicGrid<StyleOption>(
          options: interiorStyles,
          crossAxisCount: _styleImageGridColumns(context),
          spacing: AppDimens.gapS,
          itemBuilder: (item) => ImageCard(
            imageAssetPath: item.image!,
            imageFit: BoxFit.contain,
            imageScale: 1.18,
            aspectRatio: 1.12,
            label: item.label,
            isSelected: _selectedStyles.contains(item.label),
            onTap: () => _handleStyleSelection(item.label),
          ),
        );
      case 3:
        return DynamicGrid<ScaleOfChangeOptionData>(
          options: scaleOfChangeOptions,
          crossAxisCount: 1,
          spacing: AppDimens.gapM,
          itemBuilder: (item) {
            final isLocked = _isScaleOptionLocked(item.value);
            return Stack(
              children: [
                ScaleImageCard(
                  imageAssetPath: item.image,
                  label: item.label,
                  subtitle: item.subtitle,
                  isSelected: _selectedScaleOfChange == item.value,
                  onTap: isLocked
                      ? _openProFeaturePaywall
                      : () =>
                            setState(() => _selectedScaleOfChange = item.value),
                ),
                if (isLocked)
                  Positioned(top: 8, right: 8, child: ProBadge(fontSize: 11)),
              ],
            );
          },
        );
      case 4:
        return DynamicGrid<IconOption>(
          options: organizeOptions,
          crossAxisCount: 1,
          itemBuilder: (item) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: OptionCard(
              label: item.label,
              icon: item.icon,
              isSelected: _selectedOrganizeStyle == item.label,
              onTap: () => setState(() => _selectedOrganizeStyle = item.label),
            ),
          ),
        );
      case 5:
        return DynamicGrid<PaletteOption>(
          options: colorPalettes,
          crossAxisCount: 2,
          childAspectRatio: 1.3,
          itemBuilder: (item) => PaletteCard(
            label: item.label,
            colors: item.colors,
            isSelected: _selectedPalette == item.label,
            onTap: () => setState(() => _selectedPalette = item.label),
          ),
        );
      case 6:
        return DynamicGrid<IconOption>(
          options: priorityOptions,
          crossAxisCount: 1,
          itemBuilder: (item) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: OptionCard(
              label: item.label,
              icon: item.icon,
              isSelected: _selectedPriorities.contains(item.label),
              onTap: () => _handlePrioritySelection(item.label),
            ),
          ),
        );
      case 7:
        return DynamicGrid<IconOption>(
          options: shopOptions,
          crossAxisCount: 1,
          itemBuilder: (item) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: OptionCard(
              label: item.label,
              icon: item.icon,
              isSelected: _selectedShops.contains(item.label),
              onTap: () => _handleShopSelection(item.label),
            ),
          ),
        );
      case 8:
        return SatisfactionSlider(
          value: _satisfactionRating,
          onChanged: (val) => setState(() => _satisfactionRating = val),
          options: satisfactionOptions,
        );
      case 9:
        return DynamicGrid<IconOption>(
          options: goalOptions,
          crossAxisCount: 1,
          itemBuilder: (item) => ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: OptionCard(
              label: item.label,
              icon: item.icon,
              isSelected: _selectedGoal == item.label,
              onTap: () {
                setState(() => _selectedGoal = item.label);
                HapticFeedback.selectionClick();
              },
            ),
          ),
        );
      default:
        return const SizedBox();
    }
  }

  Widget _buildQuestionnaireActions() {
    final theme = context.appTheme;
    return ActionFooter(
      padding: const EdgeInsets.all(AppDimens.gapM),
      showBorder: true,
      backgroundColor: theme.card,
      backButton: _questionStep > 0
          ? AppBackButton(onTap: _prevQuestionStep, size: 54, borderRadius: 15)
          : null,
      primaryButton: LiquidGlassCtaButton(
        text: 'Continue',
        light: theme.isDark,
        borderRadius: 26,
        solidFill: true,
        height: 58,
        fontSize: 17,
        iconSize: 20,
        onTap: _canProceedQuestion ? _nextQuestionStep : null,
      ),
    );
  }

  int _questionImageGridColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 860) return 3;
    if (width < 360) return 1;
    return 2;
  }

  int _styleImageGridColumns(BuildContext context) {
    return 2;
  }

  Widget _buildScan() {
    return ColoredBox(
      color: const Color(0xFF0A0A0A),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CameraView(
            onCapture: (bytes) async => _onCameraCapture(bytes),
            onCaptureMock: () async => _onCameraCapture(),
          ),
          if (_processError != null)
            Positioned(
              left: AppDimens.gapM,
              right: AppDimens.gapM,
              bottom: 120,
              child: GlassContainer(
                useOwnLayer: true,
                shape: const LiquidRoundedSuperellipse(
                  borderRadius: AppDimens.radiusM,
                ),
                settings: const LiquidGlassSettings(
                  thickness: 22,
                  blur: 20,
                  glassColor: Color(0x99000000),
                  lightIntensity: 0.9,
                  ambientStrength: 0.3,
                  saturation: 1.1,
                ),
                padding: const EdgeInsets.all(12),
                child: Text(
                  _processError!,
                  style: AppTextStyles.caption.copyWith(
                    color: const Color(0xFFFF6B6B),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
