import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
// SELF-IMPORT REMOVED: import '../ui/widgets/misc/action_footer.dart';

/// Flexible footer component for bottom action buttons.
///
/// Supports:
/// - Single or multiple buttons
/// - Optional back button
/// - Custom padding
/// - With or without top border
class ActionFooter extends StatelessWidget {
  /// Primary action button
  final Widget primaryButton;

  /// Optional secondary button (displayed below primary)
  final Widget? secondaryButton;

  /// Optional back button (displayed to the left of primary)
  final Widget? backButton;

  /// Padding around the footer content
  final EdgeInsets padding;

  /// Whether to show top border
  final bool showBorder;

  /// Background color
  final Color? backgroundColor;

  const ActionFooter({
    super.key,
    required this.primaryButton,
    this.secondaryButton,
    this.backButton,
    this.padding = const EdgeInsets.fromLTRB(24, 0, 24, 24),
    this.showBorder = false,
    this.backgroundColor,
  });

  /// Factory constructor for single button footer (most common case)
  factory ActionFooter.single({
    Key? key,
    required Widget button,
    EdgeInsets? padding,
    bool showBorder = false,
    Color? backgroundColor,
  }) {
    return ActionFooter(
      key: key,
      primaryButton: button,
      padding: padding ?? const EdgeInsets.fromLTRB(24, 0, 24, 24),
      showBorder: showBorder,
      backgroundColor: backgroundColor,
    );
  }

  /// Factory constructor for footer with back button
  factory ActionFooter.withBack({
    Key? key,
    required Widget primaryButton,
    required Widget backButton,
    EdgeInsets? padding,
    bool showBorder = true,
    Color? backgroundColor,
  }) {
    return ActionFooter(
      key: key,
      primaryButton: primaryButton,
      backButton: backButton,
      padding: padding ?? const EdgeInsets.all(16),
      showBorder: showBorder,
      backgroundColor: backgroundColor,
    );
  }

  /// Factory constructor for footer with secondary button
  factory ActionFooter.withSecondary({
    Key? key,
    required Widget primaryButton,
    required Widget secondaryButton,
    EdgeInsets? padding,
    bool showBorder = false,
    Color? backgroundColor,
  }) {
    return ActionFooter(
      key: key,
      primaryButton: primaryButton,
      secondaryButton: secondaryButton,
      padding: padding ?? const EdgeInsets.fromLTRB(24, 0, 24, 24),
      showBorder: showBorder,
      backgroundColor: backgroundColor,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    Widget content;

    if (secondaryButton != null) {
      // Multiple buttons stacked vertically
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [primaryButton, const SizedBox(height: 12), secondaryButton!],
      );
    } else if (backButton != null) {
      // Back button + primary button horizontally
      content = Row(
        children: [
          backButton!,
          const SizedBox(width: 12),
          Expanded(child: primaryButton),
        ],
      );
    } else {
      // Single button
      content = primaryButton;
    }

    final container = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? theme.card,
        border: showBorder
            ? Border(top: BorderSide(color: theme.border, width: 1))
            : null,
      ),
      child: content,
    );

    return container;
  }
}
