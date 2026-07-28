import 'package:flutter/widgets.dart';

import '../../../core/theme/theme.dart';
import '../buttons/back_button.dart';

/// Standard pushed-screen header: glass back control + compact title.
///
/// Use this for every detail/list screen that sits on top of a tab —
/// never [AppTextStyles.screenTitle] next to a back button (that size is
/// for tab root titles only).
class AppNavHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final List<Widget>? trailing;
  final EdgeInsetsGeometry padding;

  const AppNavHeader({
    super.key,
    required this.title,
    this.onBack,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          AppBackButton(
            onTap: onBack ?? () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.text.navTitle,
            ),
          ),
          ...?trailing,
        ],
      ),
    );
  }
}
