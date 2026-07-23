import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';
import '../../../services/scan_activity_service.dart';
import '../../../services/scan_recovery_service.dart';
import '../../widgets/misc/header_app.dart';
import '../../widgets/misc/screen_scaffold.dart';

class ScanActivityScreen extends StatefulWidget {
  const ScanActivityScreen({super.key});

  @override
  State<ScanActivityScreen> createState() => _ScanActivityScreenState();
}

class _ScanActivityScreenState extends State<ScanActivityScreen> {
  bool _isCancelling = false;
  String? _cancelError;

  Future<void> _cancelActiveScan() async {
    if (_isCancelling) return;
    setState(() {
      _isCancelling = true;
      _cancelError = null;
    });

    try {
      final designId = ScanRecoveryService.currentState.designId.trim();
      if (designId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isCancelling = false;
        });
        return;
      }
      await ScanRecoveryService.cancelPendingJob(designId: designId);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isCancelling = false;
        _cancelError = 'Couldn\'t cancel right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return ScreenScaffold(
      bodyColor: theme.background,
      header: AppHeader(
        showBackButton: true,
        title: 'Room Scan Activity',
        showBorder: false,
        onBack: () => Navigator.of(context).pop(),
        backgroundColor: theme.background,
      ),
      children: [
        Expanded(
          child: ValueListenableBuilder<ScanActivityState>(
            valueListenable: ScanActivityService.notifier,
            builder: (context, state, _) {
              if (!state.hasWidget) {
                return const Center(
                  child: Text(
                    'No active scan yet.',
                    style: TextStyle(fontSize: 14),
                  ),
                );
              }

              final icon = _iconForStage(state.stage);
              final iconColor = _colorForStage(state.stage, theme);
              final progress = state.progress.clamp(0.0, 1.0);

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.border, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          HugeIcon(icon: icon, size: 22, color: iconColor),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              state.title,
                              style: TextStyle(
                                color: theme.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            state.statusLabel,
                            style: TextStyle(
                              color: iconColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        state.message.isEmpty
                            ? 'Waiting for updates...'
                            : state.message,
                        style: TextStyle(
                          color: theme.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: theme.shadow.withValues(
                                alpha: theme.isDark ? 0.2 : 0.08,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: GlassContainer(
                          useOwnLayer: true,
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: const LiquidRoundedSuperellipse(
                            borderRadius: 999,
                          ),
                          settings: LiquidGlassSettings(
                            thickness: 18,
                            blur: 16,
                            glassColor: theme.isDark
                                ? const Color(0x22000000)
                                : const Color(0x70FFFFFF),
                            lightIntensity: theme.isDark ? 1.0 : 1.45,
                            ambientStrength: theme.isDark
                                ? 0.48
                                : theme.glassAmbientStrength,
                            saturation: 1.0,
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              return Center(
                                child: SizedBox(
                                  width: constraints.maxWidth,
                                  height: 8,
                                  child: GlassProgressIndicator.linear(
                                    value: progress,
                                    height: 8,
                                    minWidth: 1,
                                    color: iconColor,
                                    backgroundColor: theme.isDark
                                        ? const Color(0x24FFFFFF)
                                        : const Color(0x14000000),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${(progress * 100).round()}%',
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (state.isActive) ...[
                        const SizedBox(height: 16),
                        GestureDetector(
                          onTap: _isCancelling ? null : _cancelActiveScan,
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: double.infinity,
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: theme.destructiveMuted,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: theme.destructive.withValues(
                                  alpha: theme.isDark ? 0.72 : 0.28,
                                ),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              _isCancelling ? 'Cancelling...' : 'Cancel design',
                              style: TextStyle(
                                color: theme.destructive,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (_cancelError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _cancelError!,
                          style: TextStyle(
                            color: theme.destructive,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  List<List<dynamic>> _iconForStage(ScanActivityStage stage) {
    switch (stage) {
      case ScanActivityStage.generating2D:
      case ScanActivityStage.generating3D:
        return HugeIcons.strokeRoundedRefresh;
      case ScanActivityStage.done:
        return HugeIcons.strokeRoundedTick02;
      case ScanActivityStage.failed:
        return HugeIcons.strokeRoundedAlert02;
      case ScanActivityStage.idle:
        return HugeIcons.strokeRoundedActivity01;
    }
  }

  Color _colorForStage(ScanActivityStage stage, AppThemeData theme) {
    switch (stage) {
      case ScanActivityStage.done:
        return const Color(0xFF1FA36A);
      case ScanActivityStage.failed:
        return theme.accent;
      case ScanActivityStage.generating2D:
      case ScanActivityStage.generating3D:
        return theme.primary;
      case ScanActivityStage.idle:
        return theme.textMuted;
    }
  }
}
