import 'package:flutter/services.dart' show TextInputAction, TextInputType;
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import '../../../core/theme/theme.dart';

class AppleSearchBar extends StatefulWidget {
  final Function(String) onChanged;
  final String placeholder;
  final double height;
  final double radius;

  const AppleSearchBar({
    super.key,
    required this.onChanged,
    this.placeholder = 'Search designs',
    this.height = 38,
    this.radius = 10,
  });

  @override
  State<AppleSearchBar> createState() => _AppleSearchBarState();
}

class _AppleSearchBarState extends State<AppleSearchBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
    _focusNode.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final bool isEmpty = _controller.text.isEmpty;
    final bool isFocused = _focusNode.hasFocus;

    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [
                BoxShadow(
                  color: theme.shadow.withValues(
                    alpha: theme.isDark ? 0.26 : 0.1,
                  ),
                  blurRadius: theme.isDark ? 18 : 20,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              border: Border.all(
                color: theme.isDark
                    ? const Color(0x66FFFFFF)
                    : const Color(0xFFE6EDF5),
                width: 1.15,
              ),
            ),
            child: LiquidGlass.withOwnLayer(
              settings: LiquidGlassSettings(
                thickness: theme.isDark ? 24 : 20,
                blur: theme.isDark ? 20 : 18,
                glassColor: theme.isDark
                    ? const Color(0x3AFFFFFF)
                    : const Color(0xD8FFFFFF),
                lightIntensity: theme.isDark ? 1.16 : 1.82,
                ambientStrength: theme.isDark ? 0.5 : 0.34,
                saturation: theme.isDark ? 1.12 : 1.24,
              ),
              shape: LiquidRoundedSuperellipse(borderRadius: widget.radius),
              clipBehavior: Clip.none,
              child: Container(
                height: widget.height,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 2.0, right: 8.0),
                      child: HugeIcon(
                        icon: HugeIcons.strokeRoundedSearch01,
                        size: 19,
                        color: theme.textSecondary,
                      ),
                    ),
                    Expanded(
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          if (isEmpty)
                            Text(
                              widget.placeholder,
                              style: TextStyle(
                                color: theme.textMuted,
                                fontSize: 17,
                                letterSpacing: -0.4,
                                fontWeight: FontWeight.w400,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          EditableText(
                            controller: _controller,
                            focusNode: _focusNode,
                            onChanged: widget.onChanged,
                            style: TextStyle(
                              color: theme.textPrimary,
                              fontSize: 17,
                              letterSpacing: -0.4,
                              fontWeight: FontWeight.w400,
                              decoration: TextDecoration.none,
                            ),
                            cursorColor: theme.primary,
                            backgroundCursorColor: theme.textMuted,
                            keyboardType: TextInputType.text,
                            maxLines: 1,
                            textInputAction: TextInputAction.search,
                          ),
                        ],
                      ),
                    ),
                    if (!isEmpty)
                      GestureDetector(
                        onTap: () {
                          _controller.clear();
                          widget.onChanged('');
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4.0),
                          child: HugeIcon(
                            icon: HugeIcons.strokeRoundedCancel01,
                            size: 18,
                            color: theme.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          width: isFocused ? 75 : 0,
          height: widget.height,
          child: ClipRect(
            child: OverflowBox(
              minWidth: 75,
              maxWidth: 75,
              alignment: Alignment.centerRight,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: isFocused ? 1 : 0,
                child: GestureDetector(
                  onTap: () {
                    _controller.clear();
                    widget.onChanged('');
                    _focusNode.unfocus();
                  },
                  behavior: HitTestBehavior.opaque,
                  child: Center(
                    child: Text(
                      'Cancel',
                      style: TextStyle(
                        color: theme.primary,
                        fontSize: 17,
                        fontWeight: FontWeight.w400,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
