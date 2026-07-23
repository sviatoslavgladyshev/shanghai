import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/colors.dart';

class SearchBar extends StatefulWidget {
  final String placeholder;
  final Function(String) onChanged;
  final Function(String)? onSubmitted;
  final TextEditingController? controller;
  final FocusNode? focusNode;

  const SearchBar({
    super.key,
    this.placeholder = 'Search...',
    required this.onChanged,
    this.onSubmitted,
    this.controller,
    this.focusNode,
  });

  @override
  State<SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<SearchBar> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  late final bool _ownsController;
  late final bool _ownsFocusNode;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TextEditingController();
    _ownsFocusNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode();

    _controller.addListener(_onTextChange);
  }

  void _onTextChange() {
    widget.onChanged(_controller.text);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChange);
    if (_ownsController) _controller.dispose();
    if (_ownsFocusNode) _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isEmpty = _controller.text.isEmpty;

    return Container(
      height: 36, // Standard iOS search bar height
      decoration: BoxDecoration(
        color: const Color(0xFFF2F2F7), // iOS System Gray 6
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4.0, right: 6.0),
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedSearch01,
              size: 18,
              color: Color(0xFF8E8E93), // iOS System Gray 1
            ),
          ),
          Expanded(
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                if (isEmpty)
                  Text(
                    widget.placeholder,
                    style: const TextStyle(
                      color: Color(0xFF8E8E93),
                      fontSize: 16,
                      letterSpacing: -0.4,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                EditableText(
                  controller: _controller,
                  focusNode: _focusNode,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -0.4,
                  ),
                  cursorColor: AppColors.primary,
                  backgroundCursorColor: AppColors.muted,
                  keyboardType: TextInputType.text,
                  maxLines: 1,
                  textInputAction: TextInputAction.search,
                  onSubmitted: widget.onSubmitted,
                ),
              ],
            ),
          ),
          // Close button intentionally removed
        ],
      ),
    );
  }
}
