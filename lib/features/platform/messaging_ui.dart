import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/theme/theme.dart';
import '../../data/platform/platform_models.dart';
import '../../l10n/app_strings.dart';
import 'liquid_platform_ui.dart';

/// Compact frosted surface for conversation rows — avoids per-row BackdropFilter.
class ConversationGlassSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final bool pressed;
  final bool unread;

  const ConversationGlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(14, 14, 14, 14),
    this.radius = 22,
    this.pressed = false,
    this.unread = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final fill = t.isDark
        ? AppColors.white.withValues(alpha: pressed ? 0.14 : 0.08)
        : AppColors.white.withValues(alpha: pressed ? 0.72 : 0.55);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: unread
              ? t.accent.withValues(alpha: t.isDark ? 0.45 : 0.28)
              : t.glassBorder.withValues(alpha: t.isDark ? 0.55 : 0.7),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: t.shadow.withValues(alpha: t.isDark ? 0.28 : 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class ConversationAvatar extends StatelessWidget {
  final String initials;
  final double size;
  final bool online;
  final bool showPresenceDot;

  const ConversationAvatar({
    super.key,
    required this.initials,
    this.size = 48,
    this.online = false,
    this.showPresenceDot = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final dot = (size * 0.28).clamp(10.0, 14.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.isDark
                    ? AppColors.white.withValues(alpha: 0.08)
                    : t.muted,
                border: Border.all(color: t.glassBorder, width: 0.8),
              ),
              child: Text(
                initials,
                style: t.text.label.copyWith(
                  color: t.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.32,
                ),
              ),
            ),
          ),
          if (showPresenceDot)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: online
                      ? const Color(0xFF22C55E)
                      : t.textMuted.withValues(alpha: 0.85),
                  border: Border.all(
                    color: t.isDark ? const Color(0xFF1C1C22) : AppColors.white,
                    width: 2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ConversationListCard extends StatefulWidget {
  final ConversationSummary conversation;
  final VoidCallback onTap;

  const ConversationListCard({
    super.key,
    required this.conversation,
    required this.onTap,
  });

  @override
  State<ConversationListCard> createState() => _ConversationListCardState();
}

class _ConversationListCardState extends State<ConversationListCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final s = AppStrings.of(context);
    final c = widget.conversation;
    final unread = c.unreadCount > 0;
    final presence = c.peerOnline
        ? s.chatOnline
        : (c.presenceLabel.trim().isEmpty ? s.chatOffline : c.presenceLabel);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      child: Semantics(
        button: true,
        label: [
          c.title,
          presence,
          if (c.lastMessage.isNotEmpty) c.lastMessage,
          if (unread) s.unreadBadgeLabel(c.unreadCount),
        ].where((e) => e.isNotEmpty).join(', '),
        child: ConversationGlassSurface(
          pressed: _pressed,
          unread: unread,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ConversationAvatar(
                initials: c.initials,
                online: c.peerOnline,
                showPresenceDot: c.peerOnline,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.text.title.copyWith(
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              fontSize: 16,
                              height: 1.2,
                            ),
                          ),
                        ),
                        if (c.pinned) ...[
                          const SizedBox(width: 6),
                          Icon(
                            CupertinoIcons.pin,
                            size: 15,
                            color: t.textSecondary,
                          ),
                        ],
                        if (c.timeLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            c.timeLabel,
                            style: t.text.caption.copyWith(
                              color: t.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (c.lastMessage.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        c.lastMessage,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.text.caption.copyWith(
                          color: unread ? t.textPrimary : t.textSecondary,
                          fontWeight: unread
                              ? FontWeight.w500
                              : FontWeight.w400,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (unread) ...[
                const SizedBox(width: 10),
                LiquidGlassUnreadBadge(c.unreadCount),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ConversationsSkeletonList extends StatefulWidget {
  const ConversationsSkeletonList({super.key});

  @override
  State<ConversationsSkeletonList> createState() =>
      _ConversationsSkeletonListState();
}

class _ConversationsSkeletonListState extends State<ConversationsSkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final opacity = 0.35 + (_pulse.value * 0.35);
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: 6,
          itemBuilder: (context, index) => Opacity(
            opacity: opacity,
            child: ConversationGlassSurface(
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.appTheme.border,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _bar(context, width: 140, height: 14),
                        const SizedBox(height: 8),
                        _bar(context, width: 72, height: 10),
                        const SizedBox(height: 10),
                        _bar(context, width: double.infinity, height: 10),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _bar(
    BuildContext context, {
    required double width,
    required double height,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.appTheme.border.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}

class EncryptionInfoRow extends StatelessWidget {
  const EncryptionInfoRow({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final s = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
      child: Row(
        children: [
          HugeIcon(
            icon: HugeIcons.strokeRoundedLock,
            size: 14,
            color: t.textSecondary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              s.messagesEncrypted,
              style: t.text.caption.copyWith(
                color: t.textSecondary,
                fontWeight: FontWeight.w400,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ConversationsEmptyState extends StatelessWidget {
  final String title;
  final String body;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool refreshing;

  const ConversationsEmptyState({
    super.key,
    required this.title,
    required this.body,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.refreshing = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 120),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: t.accent.withValues(alpha: 0.1),
              border: Border.all(color: t.accent.withValues(alpha: 0.22)),
            ),
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedMessageMultiple01,
              size: 28,
              color: t.accent,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: t.text.title.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: t.text.body.copyWith(color: t.textSecondary, height: 1.4),
          ),
          if (primaryLabel != null && onPrimary != null) ...[
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: LiquidGlassButton(
                label: primaryLabel!,
                onTap: refreshing ? null : onPrimary,
              ),
            ),
          ],
          if (secondaryLabel != null && onSecondary != null) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: LiquidGlassButton(
                label: secondaryLabel!,
                onTap: refreshing ? null : onSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ChatMessageBubbleStyle extends StatelessWidget {
  final bool mine;
  final Widget child;

  const ChatMessageBubbleStyle({
    super.key,
    required this.mine,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final fill = mine
        ? (t.isDark
              ? t.accent.withValues(alpha: 0.28)
              : t.accent.withValues(alpha: 0.14))
        : (t.isDark
              ? AppColors.white.withValues(alpha: 0.1)
              : AppColors.white.withValues(alpha: 0.62));
    final border = mine
        ? t.accent.withValues(alpha: t.isDark ? 0.4 : 0.22)
        : t.glassBorder.withValues(alpha: t.isDark ? 0.5 : 0.75);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(22),
          topRight: const Radius.circular(22),
          bottomLeft: Radius.circular(mine ? 22 : 8),
          bottomRight: Radius.circular(mine ? 8 : 22),
        ),
        border: Border.all(color: border, width: 0.9),
      ),
      child: child,
    );
  }
}

class CompactChatComposer extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
  final bool canSend;
  final bool editing;
  final bool showAttachTray;
  final String? editingLabel;
  final VoidCallback? onCancelEdit;
  final VoidCallback onToggleAttach;
  final VoidCallback? onDismissAttach;
  final VoidCallback onSend;
  final VoidCallback? onVoiceHoldStart;
  final VoidCallback? onVoiceHoldEnd;
  final bool recording;
  final Widget? attachTray;
  final Widget? pendingPreview;

  const CompactChatComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.sending,
    required this.canSend,
    required this.editing,
    required this.showAttachTray,
    required this.onToggleAttach,
    required this.onSend,
    this.onVoiceHoldStart,
    this.onVoiceHoldEnd,
    this.recording = false,
    this.editingLabel,
    this.onCancelEdit,
    this.onDismissAttach,
    this.attachTray,
    this.pendingPreview,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final s = AppStrings.of(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final padBottom = bottomInset > 0 ? bottomInset : 10.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 6, 12, padBottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (editing) ...[
            _ComposerGlassShell(
              radius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      editingLabel ?? s.chatEditing,
                      style: t.text.caption.copyWith(
                        color: t.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onCancelEdit,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(s.chatCancel, style: t.text.caption),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (pendingPreview != null) ...[
            pendingPreview!,
            const SizedBox(height: 8),
          ],
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: showAttachTray && attachTray != null
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 220),
                      opacity: showAttachTray ? 1 : 0,
                      child: attachTray!,
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          _ComposerGlassShell(
            radius: 28,
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AnimatedRotation(
                  turns: showAttachTray ? 0.125 : 0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  child: _ComposerGlassIconButton(
                    icon: HugeIcons.strokeRoundedAdd01,
                    semanticLabel: s.chatPhoto,
                    onTap: onToggleAttach,
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (showAttachTray) onDismissAttach?.call();
                      focusNode.requestFocus();
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 120),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: controller,
                              builder: (context, value, _) {
                                if (value.text.isNotEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return Text(
                                  s.chatMessageHint,
                                  style: t.text.body.copyWith(
                                    color: t.textMuted,
                                  ),
                                );
                              },
                            ),
                            EditableText(
                              controller: controller,
                              focusNode: focusNode,
                              style: t.text.body,
                              cursorColor: t.accent,
                              backgroundCursorColor: t.border,
                              maxLines: null,
                              minLines: 1,
                              textInputAction: TextInputAction.newline,
                              keyboardType: TextInputType.multiline,
                              onChanged: (_) {
                                if (showAttachTray) onDismissAttach?.call();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (controller.text.trim().isEmpty &&
                    !canSend &&
                    !editing &&
                    onVoiceHoldStart != null)
                  _ComposerMicButton(
                    recording: recording,
                    onLongPressStart: onVoiceHoldStart!,
                    onLongPressEnd: onVoiceHoldEnd,
                  )
                else
                  _ComposerSendButton(
                    semanticLabel: editing ? s.chatSaveEdit : s.chatSend,
                    enabled: canSend && !sending,
                    onTap: canSend && !sending
                        ? () {
                            if (showAttachTray) onDismissAttach?.call();
                            onSend();
                          }
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared frosted shell for composer bar / editing banner / attachment tray.
class _ComposerGlassShell extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsets padding;

  const _ComposerGlassShell({
    required this.child,
    required this.radius,
    required this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: t.shadow.withValues(alpha: t.isDark ? 0.28 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LiquidGlass.withOwnLayer(
        settings: LiquidGlassSettings(
          thickness: 18,
          blur: 20,
          glassColor: t.glassControl,
          lightIntensity: t.isDark ? 1.0 : t.glassLightIntensity,
          ambientStrength: t.isDark ? 0.5 : t.glassAmbientStrength,
          saturation: t.isDark ? 1.1 : 1.18,
        ),
        shape: LiquidRoundedSuperellipse(borderRadius: radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: t.glassControlOverlay,
            border: Border.all(color: t.glassControlBorder, width: 0.75),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _ComposerGlassIconButton extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String semanticLabel;
  final VoidCallback? onTap;

  const _ComposerGlassIconButton({
    required this.icon,
    required this.semanticLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onTap!();
              },
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: t.shadow.withValues(alpha: t.isDark ? 0.2 : 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: LiquidGlass.withOwnLayer(
                settings: LiquidGlassSettings(
                  thickness: 16,
                  blur: 14,
                  glassColor: t.glassControl,
                  lightIntensity: t.isDark ? 1.0 : t.glassLightIntensity,
                  ambientStrength: t.isDark ? 0.5 : t.glassAmbientStrength,
                  saturation: t.isDark ? 1.1 : 1.18,
                ),
                shape: const LiquidOval(),
                child: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: t.glassControlOverlay,
                    border: Border.all(
                      color: t.glassControlBorder,
                      width: 0.75,
                    ),
                  ),
                  child: HugeIcon(icon: icon, size: 18, color: t.textPrimary),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ComposerSendButton extends StatelessWidget {
  final String semanticLabel;
  final bool enabled;
  final VoidCallback? onTap;

  const _ComposerSendButton({
    required this.semanticLabel,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final active = enabled && onTap != null;
    return Semantics(
      button: true,
      label: semanticLabel,
      enabled: active,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: active
            ? () {
                HapticFeedback.lightImpact();
                onTap!();
              }
            : null,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 120),
              opacity: active ? 1 : 0.4,
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active
                      ? t.textPrimary
                      : t.textMuted.withValues(alpha: 0.22),
                  border: Border.all(
                    color: active
                        ? t.textPrimary.withValues(alpha: 0.35)
                        : t.glassControlBorder,
                    width: 0.75,
                  ),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: t.shadow.withValues(alpha: 0.18),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedSent,
                  size: 18,
                  color: active
                      ? (t.isDark ? const Color(0xFF0B1220) : AppColors.white)
                      : t.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ComposerMicButton extends StatelessWidget {
  const _ComposerMicButton({
    required this.recording,
    required this.onLongPressStart,
    this.onLongPressEnd,
  });

  final bool recording;
  final VoidCallback onLongPressStart;
  final VoidCallback? onLongPressEnd;

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return Semantics(
      button: true,
      label: 'Удерживайте для записи',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (_) {
          HapticFeedback.mediumImpact();
          onLongPressStart();
        },
        onLongPressEnd: (_) => onLongPressEnd?.call(),
        onLongPressCancel: onLongPressEnd,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: recording ? t.destructive : t.glassControlOverlay,
                border: Border.all(color: t.glassControlBorder, width: .75),
              ),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedMic01,
                size: 18,
                color: recording ? AppColors.white : t.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AttachmentTray extends StatelessWidget {
  final VoidCallback onPhoto;
  final VoidCallback onVideo;
  final VoidCallback onVoice;
  final VoidCallback onLocation;
  final bool recording;

  const AttachmentTray({
    super.key,
    required this.onPhoto,
    required this.onVideo,
    required this.onVoice,
    required this.onLocation,
    this.recording = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final s = AppStrings.of(context);
    // Single clean frosted surface — no nested LiquidGlass per icon (that
    // stacks blur and looks muddy).
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      decoration: BoxDecoration(
        color: t.isDark ? const Color(0xE8161616) : const Color(0xF5FFFFFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: t.isDark
              ? AppColors.white.withValues(alpha: 0.14)
              : const Color(0xFFE5E7EB),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: t.shadow.withValues(alpha: t.isDark ? 0.3 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _AttachAction(
            icon: HugeIcons.strokeRoundedImage01,
            label: s.chatPhoto,
            onTap: onPhoto,
          ),
          _AttachAction(
            icon: HugeIcons.strokeRoundedVideo01,
            label: s.chatVideo,
            onTap: onVideo,
          ),
          _AttachAction(
            icon: HugeIcons.strokeRoundedMic01,
            label: recording ? '…' : s.chatVoice,
            onTap: onVoice,
          ),
          _AttachAction(
            icon: HugeIcons.strokeRoundedLocation01,
            label: s.chatLocation,
            onTap: onLocation,
          ),
        ],
      ),
    );
  }
}

class _AttachAction extends StatelessWidget {
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  const _AttachAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.isDark
                    ? AppColors.white.withValues(alpha: 0.1)
                    : const Color(0xFFF0F1F3),
                border: Border.all(
                  color: t.isDark
                      ? AppColors.white.withValues(alpha: 0.14)
                      : const Color(0xFFE5E7EB),
                  width: 0.8,
                ),
              ),
              child: HugeIcon(icon: icon, size: 22, color: t.textPrimary),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.text.caption.copyWith(
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chat header title cluster: avatar + name + online status + lock, in one
/// liquid-glass capsule — same height as [AppBackButton] (42).
class BusinessChatTitlePill extends StatelessWidget {
  static const double height = 42;

  final String title;
  final String initials;
  final String presenceLabel;
  final bool online;
  final VoidCallback onSecurityTap;
  final VoidCallback? onTitleTap;

  const BusinessChatTitlePill({
    super.key,
    required this.title,
    required this.initials,
    required this.presenceLabel,
    required this.online,
    required this.onSecurityTap,
    this.onTitleTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final s = AppStrings.of(context);

    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: t.shadow.withValues(alpha: t.isDark ? 0.26 : 0.055),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: LiquidGlass.withOwnLayer(
          settings: LiquidGlassSettings(
            thickness: 18,
            blur: 18,
            glassColor: t.glassControl,
            lightIntensity: t.isDark ? 1.0 : t.glassLightIntensity,
            ambientStrength: t.isDark ? 0.5 : t.glassAmbientStrength,
            saturation: t.isDark ? 1.1 : 1.18,
          ),
          shape: const LiquidRoundedSuperellipse(borderRadius: 999),
          child: Container(
            height: height,
            padding: const EdgeInsets.fromLTRB(5, 0, 4, 0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: t.glassControlOverlay,
              border: Border.all(color: t.glassControlBorder, width: 0.75),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onTitleTap == null
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            onTitleTap!();
                          },
                    child: Row(
                      children: [
                        ConversationAvatar(initials: initials, size: 28),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: t.text.title.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  height: 1.1,
                                ),
                              ),
                              Row(
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: online
                                          ? const Color(0xFF22C55E)
                                          : t.textMuted,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      presenceLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.text.caption.copyWith(
                                        color: online
                                            ? const Color(0xFF16A34A)
                                            : t.textSecondary,
                                        fontSize: 10,
                                        height: 1.1,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: s.chatConnectionProtected,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onSecurityTap();
                    },
                    child: SizedBox(
                      width: 32,
                      height: height,
                      child: Center(
                        child: HugeIcon(
                          icon: HugeIcons.strokeRoundedLock,
                          size: 15,
                          color: t.textSecondary,
                        ),
                      ),
                    ),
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

/// Circular more control — same 42px glass chrome as [AppBackButton].
class AppGlassMoreButton extends StatelessWidget {
  static const double size = 42;

  final ValueChanged<Offset> onTapAt;
  final String semanticLabel;

  const AppGlassMoreButton({
    super.key,
    required this.onTapAt,
    this.semanticLabel = 'More',
  });

  Offset _buttonCenter(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return Offset.zero;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: theme.shadow.withValues(
                alpha: theme.isDark ? 0.26 : 0.055,
              ),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: GlassButton.custom(
          width: size,
          height: size,
          label: semanticLabel,
          useOwnLayer: true,
          shape: const LiquidOval(),
          settings: LiquidGlassSettings(
            thickness: 18,
            blur: 18,
            glassColor: theme.glassControl,
            lightIntensity: theme.isDark ? 1.0 : theme.glassLightIntensity,
            ambientStrength: theme.isDark ? 0.5 : theme.glassAmbientStrength,
            saturation: theme.isDark ? 1.1 : 1.18,
          ),
          interactionScale: 1.04,
          stretch: 0.18,
          glowColor: theme.glassHighlight.withValues(
            alpha: theme.isDark ? 0.12 : 0.35,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.glassControlOverlay,
              border: Border.all(color: theme.glassControlBorder, width: 0.75),
            ),
            child: Center(
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedMoreHorizontal,
                size: 20,
                color: theme.textPrimary,
              ),
            ),
          ),
          onTap: () {
            HapticFeedback.lightImpact();
            onTapAt(_buttonCenter(context));
          },
        ),
      ),
    );
  }
}

enum MessageContextAction { copy, edit, delete, report, businessInfo }

/// Same blooming [GlassMenu] pattern as [showDesignContextMenu] /
/// RecentDesignCard overflow. Host route has zero transition so only the
/// GlassMenu morphFromZero animation is visible (matches MVP).
Future<MessageContextAction?> showMessageContextMenu(
  BuildContext context, {
  required Offset anchor,
  required bool canEditDelete,
  bool showReport = false,
  bool showBusinessInfo = false,
}) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<MessageContextAction>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Message actions',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    // Identity transition — do not fade/scale the host route; GlassMenu
    // owns the open/close morph animation (same as design context menu).
    transitionBuilder: (context, animation, secondaryAnimation, child) => child,
    pageBuilder: (dialogContext, _, _) {
      return _MessageContextMenu(
        anchor: anchor,
        canEditDelete: canEditDelete,
        showReport: showReport,
        showBusinessInfo: showBusinessInfo,
      );
    },
  );
}

class _MessageContextMenu extends StatefulWidget {
  final Offset anchor;
  final bool canEditDelete;
  final bool showReport;
  final bool showBusinessInfo;

  const _MessageContextMenu({
    required this.anchor,
    required this.canEditDelete,
    required this.showReport,
    required this.showBusinessInfo,
  });

  @override
  State<_MessageContextMenu> createState() => _MessageContextMenuState();
}

class _MessageContextMenuState extends State<_MessageContextMenu> {
  final GlassMenuController _controller = GlassMenuController();
  MessageContextAction? _result;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.open();
    });
  }

  void _selectAction(MessageContextAction action) {
    HapticFeedback.lightImpact();
    _result = action;
  }

  void _handleClose() {
    if (_resolved) return;
    _resolved = true;
    Future.delayed(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      Navigator.of(context).pop(_result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final s = AppStrings.of(context);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final menuWidth = (viewportWidth - 24).clamp(208.0, 244.0).toDouble();

    TextStyle itemStyle({Color? color}) => TextStyle(
      color: color ?? theme.textPrimary,
      fontSize: 15,
      fontWeight: FontWeight.w600,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _controller.close();
      },
      child: Stack(
        children: [
          Positioned(
            left: widget.anchor.dx,
            top: widget.anchor.dy,
            child: GlassMenu(
              controller: _controller,
              morphFromZero: true,
              trigger: const SizedBox.shrink(),
              menuWidth: menuWidth,
              menuAlignment: GlassMenuAlignment.none,
              autoAdjustToScreen: true,
              menuPadding: const EdgeInsets.all(12),
              onClose: _handleClose,
              quality: GlassQuality.standard,
              settings: LiquidGlassSettings(
                thickness: theme.isDark ? 26 : 20,
                blur: theme.isDark ? 22 : 20,
                glassColor: theme.isDark
                    ? const Color(0xE8161616)
                    : const Color(0xF0FFFFFF),
                lightIntensity: theme.glassLightIntensity,
                ambientStrength: theme.glassAmbientStrength,
                saturation: theme.isDark ? 1.1 : 1.18,
              ),
              items: [
                if (widget.showBusinessInfo)
                  GlassMenuItem(
                    title: s.chatBusinessInfo,
                    icon: const HugeIcon(
                      icon: HugeIcons.strokeRoundedInformationCircle,
                    ),
                    iconColor: theme.textPrimary,
                    titleStyle: itemStyle(),
                    onTap: () =>
                        _selectAction(MessageContextAction.businessInfo),
                  ),
                GlassMenuItem(
                  title: s.chatCopy,
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedCopy01),
                  iconColor: theme.textPrimary,
                  titleStyle: itemStyle(),
                  onTap: () => _selectAction(MessageContextAction.copy),
                ),
                if (widget.canEditDelete) ...[
                  GlassMenuItem(
                    title: s.chatEdit,
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedEdit02),
                    iconColor: theme.textPrimary,
                    titleStyle: itemStyle(),
                    onTap: () => _selectAction(MessageContextAction.edit),
                  ),
                  GlassMenuItem(
                    title: s.chatDelete,
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedDelete02),
                    isDestructive: true,
                    iconColor: theme.destructive,
                    titleStyle: itemStyle(color: theme.destructive),
                    onTap: () => _selectAction(MessageContextAction.delete),
                  ),
                ],
                if (widget.showReport)
                  GlassMenuItem(
                    title: s.chatReport,
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedAlert02),
                    isDestructive: true,
                    iconColor: theme.destructive,
                    titleStyle: itemStyle(color: theme.destructive),
                    onTap: () => _selectAction(MessageContextAction.report),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
