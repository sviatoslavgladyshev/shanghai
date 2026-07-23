import 'package:flutter/cupertino.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/theme/theme.dart';
import './custom_loader.dart';

class TimelineStepData {
  final IconData icon;
  final String label;
  final String title;

  const TimelineStepData({
    required this.icon,
    required this.label,
    required this.title,
  });
}

enum TimelineProgressVariant { scanDesign, threeDGeneration }

class TimelineProgress extends StatelessWidget {
  final int stageIndex;
  final bool isFailed;
  final TimelineProgressVariant variant;
  final bool enableMotion;

  const TimelineProgress({
    super.key,
    required this.stageIndex,
    required this.isFailed,
    this.variant = TimelineProgressVariant.scanDesign,
    this.enableMotion = true,
  });

  static String titleForStage(
    int stageIndex, {
    bool isFailed = false,
    TimelineProgressVariant variant = TimelineProgressVariant.scanDesign,
  }) {
    if (isFailed) {
      return variant == TimelineProgressVariant.threeDGeneration
          ? '3D generation error'
          : 'Generation error';
    }
    final steps = _stepsFor(variant);
    final activeIndex = stageIndex.clamp(0, steps.length - 1);
    return steps[activeIndex].title;
  }

  static const List<TimelineStepData> _scanDesignSteps = [
    TimelineStepData(
      icon: CupertinoIcons.photo_camera_solid,
      label: 'Scan',
      title: 'Scanning space',
    ),
    TimelineStepData(
      icon: CupertinoIcons.sparkles,
      label: 'Design',
      title: 'Generating design',
    ),
    TimelineStepData(
      icon: CupertinoIcons.check_mark_circled_solid,
      label: 'Results',
      title: 'Opening results',
    ),
  ];

  static const List<TimelineStepData> _threeDGenerationSteps = [
    TimelineStepData(
      icon: CupertinoIcons.check_mark_circled_solid,
      label: 'Design',
      title: 'Design ready',
    ),
    TimelineStepData(
      icon: CupertinoIcons.cube_box_fill,
      label: '3D',
      title: 'Building spatial view',
    ),
    TimelineStepData(
      icon: CupertinoIcons.check_mark_circled_solid,
      label: 'Done',
      title: '3D ready',
    ),
  ];

  static List<TimelineStepData> _stepsFor(TimelineProgressVariant variant) {
    switch (variant) {
      case TimelineProgressVariant.threeDGeneration:
        return _threeDGenerationSteps;
      case TimelineProgressVariant.scanDesign:
        return _scanDesignSteps;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final completedColor = theme.success;
    final inProgressColor = theme.accent;
    final errorColor = theme.destructive;
    final inactiveColor = theme.border;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : MediaQuery.of(context).size.height;

        final steps = _stepsFor(variant);
        final stepWidth = width / steps.length;
        final nodeSize = (stepWidth * 0.46).clamp(24.0, 42.0);
        final connectorThickness = (width * 0.018).clamp(4.0, 7.0);
        final fontSize = (stepWidth * 0.11).clamp(9.0, 12.0);

        final baseIconSize = (nodeSize * 0.42).clamp(11.0, 16.0);
        final unifiedIconSize = (baseIconSize * 1.5).clamp(16.0, 24.0);

        final loaderSize = (nodeSize * 0.34).clamp(8.0, 14.0);

        final verticalGap = (height.isFinite ? height * 0.06 : 8.0).clamp(
          6.0,
          10.0,
        );

        final activeIndex = stageIndex.clamp(0, steps.length - 1);

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(steps.length, (index) {
            final isCompleted = !isFailed && index < activeIndex;
            final isCurrent = index == activeIndex;
            final isLast = index == steps.length - 1;

            Color nodeColor;
            if (isFailed && isCurrent) {
              nodeColor = errorColor;
            } else if (isCompleted || (!isFailed && isCurrent && isLast)) {
              nodeColor = completedColor;
            } else if (isCurrent) {
              nodeColor = inProgressColor;
            } else {
              nodeColor = inactiveColor;
            }

            final leftLineColor = index == 0
                ? CupertinoColors.transparent
                : (index - 1 < activeIndex
                      ? (isFailed ? errorColor : completedColor)
                      : inactiveColor);

            final rightLineColor = index == steps.length - 1
                ? CupertinoColors.transparent
                : (index < activeIndex
                      ? (isFailed ? errorColor : completedColor)
                      : inactiveColor);

            return Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: nodeSize + verticalGap,
                    child: Row(
                      children: [
                        Expanded(
                          child: index == 0
                              ? const SizedBox.shrink()
                              : Container(
                                  height: connectorThickness,
                                  color: leftLineColor,
                                ),
                        ),

                        /// NODE
                        Container(
                          width: nodeSize,
                          height: nodeSize,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: nodeColor.withValues(
                                  alpha: theme.isDark ? 0.45 : 0.26,
                                ),
                                blurRadius: isCurrent ? 14 : 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: _buildNodeSurface(
                            context,
                            isCurrent: isCurrent,
                            isLast: isLast,
                            nodeColor: nodeColor,
                            child: _buildNodeIcon(
                              index,
                              activeIndex,
                              steps,
                              loaderSize,
                              unifiedIconSize,
                              nodeColor,
                              theme.isDark,
                            ),
                          ),
                        ),

                        Expanded(
                          child: index == steps.length - 1
                              ? const SizedBox.shrink()
                              : Container(
                                  height: connectorThickness,
                                  color: rightLineColor,
                                ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: verticalGap),

                  Text(
                    steps[index].label,
                    style: TextStyle(
                      color: (isCompleted || isCurrent)
                          ? theme.textPrimary
                          : theme.textSecondary,
                      fontSize: fontSize,
                      fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            );
          }),
        );
      },
    );
  }

  /// 🔥 Bold icon helper (consistent style)
  Widget _boldIcon(IconData icon, Color color, double size) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Icon(icon, color: color, size: size),
        Transform.translate(
          offset: const Offset(0.5, 0.5),
          child: Icon(icon, color: color, size: size),
        ),
      ],
    );
  }

  Widget _buildNodeSurface(
    BuildContext context, {
    required bool isCurrent,
    required bool isLast,
    required Color nodeColor,
    required Widget child,
  }) {
    final theme = context.appTheme;
    final fillAlpha = isCurrent && !isLast ? 0.18 : 0.34;

    final nodeBody = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: nodeColor.withValues(alpha: fillAlpha),
      ),
      child: child,
    );

    if (!enableMotion) return nodeBody;

    return LiquidGlass.withOwnLayer(
      settings: LiquidGlassSettings(
        thickness: isCurrent ? 22 : 16,
        blur: isCurrent ? 18 : 14,
        glassColor: theme.isDark ? const Color(0x26000000) : theme.glassControl,
        lightIntensity: theme.isDark ? 1.0 : theme.glassLightIntensity,
        ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
        saturation: theme.isDark ? 1.1 : 1.18,
      ),
      shape: const LiquidOval(),
      child: nodeBody,
    );
  }

  Widget _buildNodeIcon(
    int index,
    int activeIndex,
    List<TimelineStepData> steps,
    double loaderSize,
    double iconSize,
    Color nodeColor,
    bool isDark,
  ) {
    final isCompleted = index < activeIndex;
    final isCurrent = index == activeIndex;
    final isLast = index == steps.length - 1;
    final isScan = index == 0;
    final fillAlpha = isCurrent && !isLast ? 0.18 : 0.34;
    final fg = _foregroundFor(nodeColor, fillAlpha, isDark);
    final completedFg = AppColors.white;

    // ❌ ERROR
    if (isFailed && isCurrent) {
      return _boldIcon(CupertinoIcons.xmark, fg, iconSize);
    }

    // ✅ DONE → checkmark ONLY here
    if (!isFailed && isCurrent && isLast) {
      return _boldIcon(CupertinoIcons.checkmark_alt, completedFg, iconSize);
    }

    // 🟡 CURRENT
    if (isCurrent) {
      if (!enableMotion) {
        return _boldIcon(
          steps[index].icon,
          fg,
          isScan ? iconSize * 0.82 : iconSize,
        );
      }

      return Center(
        child: CustomLoader(size: loaderSize, color: nodeColor, strokeWidth: 2),
      );
    }

    // 🔵 OTHER STEPS
    return _boldIcon(
      steps[index].icon,
      isCompleted ? completedFg : CupertinoColors.systemGrey,
      isScan ? iconSize * 0.82 : iconSize, // 👈 smaller camera
    );
  }

  Color _foregroundFor(Color nodeColor, double fillAlpha, bool isDark) {
    final glassBase = isDark ? AppColors.black : AppColors.white;
    final blended = Color.lerp(glassBase, nodeColor, fillAlpha) ?? nodeColor;
    return blended.computeLuminance() > 0.45
        ? AppColors.black
        : AppColors.white;
  }
}
