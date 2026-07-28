import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/auth/cognito_auth_service.dart';
import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../l10n/app_strings.dart';
import '../../ui/widgets/buttons/back_button.dart';
import '../../ui/widgets/buttons/liquid_glass_cta_button.dart';
import '../../ui/widgets/loaders/custom_loader.dart';
import '../platform/liquid_platform_ui.dart';
import 'discovery_interests.dart';
import 'discovery_preferences.dart';

/// Blocks [child] until consumer onboarding is complete.
class DiscoveryOnboardingGate extends StatefulWidget {
  final Widget child;

  const DiscoveryOnboardingGate({super.key, required this.child});

  @override
  State<DiscoveryOnboardingGate> createState() =>
      _DiscoveryOnboardingGateState();
}

class _DiscoveryOnboardingGateState extends State<DiscoveryOnboardingGate> {
  bool _ready = false;
  bool _needsOnboarding = true;

  @override
  void initState() {
    super.initState();
    DiscoveryPreferences.instance.addListener(_onPrefs);
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    DiscoveryPreferences.instance.removeListener(_onPrefs);
    super.dispose();
  }

  void _onPrefs() {
    if (!mounted) return;
    final completed = DiscoveryPreferences.instance.onboardingCompleted;
    setState(() {
      _needsOnboarding = !completed;
      if (completed) _ready = true;
    });
  }

  Future<void> _bootstrap() async {
    final prefs = DiscoveryPreferences.instance;
    await prefs.load();

    final auth = CognitoAuthService.instance;
    if (!auth.isGuestSession &&
        auth.authState.value == StartupAuthState.authenticated) {
      try {
        final me = await PlatformApi().get('/me');
        final user = me is Map ? me['user'] : null;
        if (user is Map) {
          final completed = user['onboardingCompleted'] == true;
          final categories =
              (user['interestedCategories'] as List?)
                  ?.map((e) => e.toString())
                  .where((e) => e.isNotEmpty)
                  .toList() ??
              const <String>[];
          await prefs.applyRemoteProfile(
            name: user['displayName']?.toString(),
            destinationCity: user['destinationCity']?.toString(),
            categories: categories,
            completed: completed ? true : null,
          );
          if (completed) {
            final name = user['displayName']?.toString();
            if (name != null && name.trim().isNotEmpty) {
              await auth.updateCachedName(name);
            }
          }
        }
      } catch (_) {
        // Offline / API not migrated yet — fall back to local flag.
      }
    }

    if (!mounted) return;
    setState(() {
      _needsOnboarding = !prefs.onboardingCompleted;
      _ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final Widget child;
    final Key key;
    if (!_ready) {
      key = const ValueKey('onboarding-boot');
      child = ColoredBox(
        color: theme.background,
        child: Center(
          child: CustomLoader(
            size: 36,
            color: theme.textPrimary.withValues(alpha: 0.72),
          ),
        ),
      );
    } else if (_needsOnboarding) {
      key = const ValueKey('onboarding-flow');
      child = const DiscoveryOnboardingScreen();
    } else {
      key = const ValueKey('onboarding-main');
      child = widget.child;
    }

    return ColoredBox(
      color: theme.background,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 560),
        reverseDuration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          final fade = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.035),
            end: Offset.zero,
          ).animate(fade);
          final scale = Tween<double>(begin: 0.985, end: 1).animate(fade);
          return FadeTransition(
            opacity: fade,
            child: SlideTransition(
              position: slide,
              child: ScaleTransition(scale: scale, child: child),
            ),
          );
        },
        child: KeyedSubtree(key: key, child: child),
      ),
    );
  }
}

class DiscoveryOnboardingScreen extends StatefulWidget {
  const DiscoveryOnboardingScreen({super.key});

  @override
  State<DiscoveryOnboardingScreen> createState() =>
      _DiscoveryOnboardingScreenState();
}

class _DiscoveryOnboardingScreenState extends State<DiscoveryOnboardingScreen> {
  static const _steps = 3;

  final _nameController = TextEditingController();
  final _nameFocus = FocusNode();
  final _selectedInterests = <String>{};

  int _step = 0;
  String? _city;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final prefs = DiscoveryPreferences.instance;
    final cached = CognitoAuthService.instance.cachedUserProfile.value;
    final seedName = prefs.displayName ?? cached?.name;
    if (seedName != null && seedName.trim().isNotEmpty) {
      _nameController.text = seedName.trim();
    }
    _city = prefs.city;
    _selectedInterests.addAll(prefs.interestedCategories);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  bool get _canContinue {
    switch (_step) {
      case 0:
        return _nameController.text.trim().length >= 2;
      case 1:
        return _city != null && _city!.trim().isNotEmpty;
      case 2:
        return _selectedInterests.isNotEmpty;
      default:
        return false;
    }
  }

  Future<void> _next() async {
    if (!_canContinue || _saving) return;
    if (_step < _steps - 1) {
      setState(() {
        _step += 1;
        _error = null;
      });
      return;
    }
    await _finish();
  }

  void _back() {
    if (_saving) return;
    if (_step == 0) return;
    setState(() {
      _step -= 1;
      _error = null;
    });
  }

  Future<void> _finish() async {
    final name = _nameController.text.trim();
    final city = _city!.trim();
    final categories = _selectedInterests.toList(growable: false);

    setState(() {
      _saving = true;
      _error = null;
    });

    final prefs = DiscoveryPreferences.instance;
    await prefs.completeOnboarding(
      name: name,
      destinationCity: city,
      categories: categories,
    );

    final auth = CognitoAuthService.instance;
    if (!auth.isGuestSession) {
      try {
        await PlatformApi().patch(
          '/me',
          body: {
            'displayName': name,
            'destinationCity': city,
            'interestedCategories': categories,
            'onboardingCompleted': true,
          },
        );
        await auth.updateCachedName(name);
      } catch (_) {
        // Local completion still unlocks the app; sync can retry later.
      }
    }

    // Keep the finish CTA in a loading state until the gate swaps to main.
    if (!mounted) return;
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final strings = AppStrings.of(context);
    final media = MediaQuery.of(context);
    // SafeArea already clears the home indicator; only add keyboard inset here.
    final bottomPad = 16.0 + media.viewInsets.bottom;

    return ColoredBox(
      color: theme.background,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: _StepDots(current: _step, total: _steps)),
              const SizedBox(height: 12),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: KeyedSubtree(
                    key: ValueKey<int>(_step),
                    child: _buildStep(theme, strings),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: theme.text.caption.copyWith(
                    color: const Color(0xFFBE123C),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (_step > 0) ...[
                    AppBackButton(
                      onTap: _back,
                      size: 52,
                      borderRadius: 14,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: LiquidGlassCtaButton(
                      text: _step == _steps - 1
                          ? strings.onboardingFinish
                          : strings.onboardingContinue,
                      icon: HugeIcons.strokeRoundedArrowRight01,
                      // Enabled: black on light / white on dark.
                      // Disabled: keep a softer glass fill until the step is valid.
                      light: _canContinue ? theme.isDark : !theme.isDark,
                      solidFill: true,
                      opaqueFill: _canContinue,
                      isLoading: _saving,
                      onTap: _canContinue ? _next : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep(AppThemeData theme, AppStrings strings) {
    switch (_step) {
      case 0:
        return _NameStep(
          controller: _nameController,
          focusNode: _nameFocus,
          onChanged: () => setState(() {}),
          title: strings.onboardingNameTitle,
          subtitle: strings.onboardingNameSubtitle,
          placeholder: strings.onboardingNamePlaceholder,
        );
      case 1:
        return _CityStep(
          title: strings.onboardingCityTitle,
          subtitle: strings.onboardingCitySubtitle,
          selected: _city,
          onSelect: (city) => setState(() => _city = city),
        );
      default:
        return _InterestsStep(
          title: strings.onboardingInterestsTitle,
          subtitle: strings.onboardingInterestsSubtitle,
          selected: _selectedInterests,
          onToggle: (slug) {
            setState(() {
              if (_selectedInterests.contains(slug)) {
                _selectedInterests.remove(slug);
              } else {
                _selectedInterests.add(slug);
              }
            });
          },
        );
    }
  }
}

class _StepDots extends StatelessWidget {
  final int current;
  final int total;

  const _StepDots({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(total, (index) {
        final active = index == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: active ? 22 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active
                ? theme.textPrimary.withValues(alpha: 0.88)
                : theme.textSecondary.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(99),
          ),
        );
      }),
    );
  }
}

class _NameStep extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onChanged;
  final String title;
  final String subtitle;
  final String placeholder;

  const _NameStep({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.title,
    required this.subtitle,
    required this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ListView(
      children: [
        Text(title, style: theme.text.screenTitle.copyWith(fontSize: 28)),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: theme.text.body.copyWith(color: theme.textSecondary),
        ),
        const SizedBox(height: 28),
        LiquidGlassCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: _GlassNameField(
            controller: controller,
            focusNode: focusNode,
            placeholder: placeholder,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _GlassNameField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String placeholder;
  final VoidCallback onChanged;

  const _GlassNameField({
    required this.controller,
    required this.focusNode,
    required this.placeholder,
    required this.onChanged,
  });

  @override
  State<_GlassNameField> createState() => _GlassNameFieldState();
}

class _GlassNameFieldState extends State<_GlassNameField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handle);
    widget.focusNode.addListener(_handle);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handle);
    widget.focusNode.removeListener(_handle);
    super.dispose();
  }

  void _handle() {
    widget.onChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final empty = widget.controller.text.isEmpty;
    return SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          if (empty)
            Text(
              widget.placeholder,
              style: theme.text.body.copyWith(color: theme.textSecondary),
            ),
          EditableText(
            controller: widget.controller,
            focusNode: widget.focusNode,
            style: theme.text.title.copyWith(fontSize: 18),
            cursorColor: theme.accent,
            backgroundCursorColor: theme.textSecondary,
            keyboardType: TextInputType.name,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.words,
            maxLines: 1,
            inputFormatters: [LengthLimitingTextInputFormatter(60)],
          ),
        ],
      ),
    );
  }
}

class _CityStep extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? selected;
  final ValueChanged<String> onSelect;

  const _CityStep({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = (width - 50) / 2;
    return ListView(
      children: [
        Text(title, style: theme.text.screenTitle.copyWith(fontSize: 28)),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: theme.text.body.copyWith(color: theme.textSecondary),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final city in kDiscoveryDestinationCities)
              SizedBox(
                width: cardWidth,
                child: _OnboardingPhotoCard(
                  label: discoveryCityLabel(city),
                  imageAsset: kDiscoveryDestinationCityImages[city]!,
                  selected: selected == city,
                  fallbackIcon: HugeIcons.strokeRoundedCity01,
                  onTap: () => onSelect(city),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _OnboardingPhotoCard extends StatelessWidget {
  final String label;
  final String imageAsset;
  final bool selected;
  final List<List<dynamic>> fallbackIcon;
  final VoidCallback onTap;

  const _OnboardingPhotoCard({
    required this.label,
    required this.imageAsset,
    required this.selected,
    required this.fallbackIcon,
    required this.onTap,
  });

  static const _greyscale = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    const outerRadius = 22.0;
    final borderWidth = selected ? 2.0 : 0.8;
    // Keep clip inside the border so corners are never shaved off.
    final innerRadius = (outerRadius - borderWidth).clamp(0.0, outerRadius);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        height: 128,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(outerRadius),
          border: Border.all(
            color: selected ? theme.textPrimary : theme.glassBorder,
            width: borderWidth,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.shadow.withValues(alpha: theme.isDark ? 0.28 : 0.08),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(borderWidth),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(innerRadius),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Builder(
                  builder: (context) {
                    final photo = Image.asset(
                      imageAsset,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: theme.glassCard,
                        child: Center(
                          child: HugeIcon(
                            icon: fallbackIcon,
                            size: 28,
                            color: theme.textSecondary,
                          ),
                        ),
                      ),
                    );
                    if (selected) return photo;
                    return ColorFiltered(
                      colorFilter: _greyscale,
                      child: photo,
                    );
                  },
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00000000),
                        Color(0x99000000),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.text.label.copyWith(
                            color: const Color(0xFFFFFFFF),
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (selected)
                        const HugeIcon(
                          icon: HugeIcons.strokeRoundedTick02,
                          size: 18,
                          color: Color(0xFFFFFFFF),
                        ),
                    ],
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

class _InterestsStep extends StatelessWidget {
  final String title;
  final String subtitle;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  const _InterestsStep({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = (width - 50) / 2;
    return ListView(
      children: [
        Text(title, style: theme.text.screenTitle.copyWith(fontSize: 28)),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: theme.text.body.copyWith(color: theme.textSecondary),
        ),
        const SizedBox(height: 22),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final interest in kDiscoveryInterests)
              SizedBox(
                width: cardWidth,
                child: _OnboardingPhotoCard(
                  label: interest.labelFor(
                    DiscoveryPreferences.instance.language,
                  ),
                  imageAsset: interest.imageAsset,
                  selected: selected.contains(interest.slug),
                  fallbackIcon: interest.icon,
                  onTap: () => onToggle(interest.slug),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
