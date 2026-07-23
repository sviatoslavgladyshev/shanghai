// File: lib/components/onboarding_pages/processing_onboarding.dart

import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
import '../../widgets/misc/screen_scaffold.dart';
import '../../widgets/misc/immersive_loading_scene.dart';
import '../../widgets/misc/design_generation_stages.dart';

class ProcessingOnboarding extends StatefulWidget {
  final String? message;
  final int stageIndex;
  final bool isFailed;
  const ProcessingOnboarding({
    super.key,
    this.message,
    this.stageIndex = 0,
    this.isFailed = false,
  });

  @override
  State<ProcessingOnboarding> createState() => _ProcessingOnboardingState();
}

class _ProcessingOnboardingState extends State<ProcessingOnboarding> {
  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ScreenScaffold(
      bodyColor: theme.background,
      children: [
        Expanded(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AtenoLoadingScene(
                    title: widget.message ?? 'Building your design',
                  ),
                  const SizedBox(height: 18),
                  DesignGenerationStages(
                    stageIndex: widget.stageIndex,
                    isFailed: widget.isFailed,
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
