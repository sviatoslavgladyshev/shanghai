import 'package:flutter/widgets.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';

class AtenoLoadingScene extends StatefulWidget {
  final String title;
  final String? subtitle;
  final bool compact;

  const AtenoLoadingScene({
    super.key,
    required this.title,
    this.subtitle,
    this.compact = false,
  });

  @override
  State<AtenoLoadingScene> createState() => _AtenoLoadingSceneState();
}

class _AtenoLoadingSceneState extends State<AtenoLoadingScene>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final Animation<double> _introOpacity;
  late final Animation<double> _introScale;

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: AppMotion.slow,
    )..forward();
    final introCurve = CurvedAnimation(
      parent: _introController,
      curve: AppMotion.emphasize,
      reverseCurve: AppMotion.exit,
    );
    _introOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(introCurve);
    _introScale = Tween<double>(begin: 0.985, end: 1.0).animate(introCurve);
  }

  @override
  void dispose() {
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return SizedBox.expand(
      child: Center(
        child: FadeTransition(
          opacity: _introOpacity,
          child: ScaleTransition(
            scale: _introScale,
            child: GlassProgressIndicator.circular(
              useOwnLayer: true,
              size: widget.compact ? 24 : 30,
              strokeWidth: 2.2,
              color: theme.primary,
            ),
          ),
        ),
      ),
    );
  }
}
