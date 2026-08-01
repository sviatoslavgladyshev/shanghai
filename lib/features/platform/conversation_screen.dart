import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/theme.dart';
import '../../data/discovery/discovery_repository.dart';
import '../../features/discovery/user_location.dart';
import '../../l10n/app_strings.dart';
import '../../ui/widgets/buttons/back_button.dart';
import 'business_navigation.dart';
import 'conversation_controller.dart';
import 'conversation_message_helpers.dart';
import 'conversation_message_list.dart';
import 'messaging_sheets.dart';
import 'messaging_ui.dart';

class ConversationScreen extends StatefulWidget {
  final String id;
  const ConversationScreen(this.id, {super.key});
  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  late final ConversationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = ConversationController(conversationId: widget.id);
    _controller.init();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _shareLocation() async {
    if (_controller.sharingLocation || _controller.sending) return;
    _controller.setSharingLocation(true);
    final strings = AppStrings.of(context);
    try {
      final cached = UserLocation.instance.hasFix
          ? ManualLocationPick(
              lat: UserLocation.instance.latitude!,
              lng: UserLocation.instance.longitude!,
              label: strings.chatLocationMyLabel,
            )
          : null;
      final pick = await showLocationPickerSheet(context, initial: cached);
      if (pick == null || !mounted) return;
      await _controller.sendLocation(
        lat: pick.lat,
        lng: pick.lng,
        label: pick.label,
      );
    } finally {
      if (mounted) _controller.setSharingLocation(false);
    }
  }

  Future<void> _onMessageLongPress(
    Map message, {
    required Offset anchor,
  }) async {
    if (conversationMessageIsDeleted(message)) return;
    final mine = conversationMessageIsMine(message);
    final action = await showMessageContextMenu(
      context,
      anchor: anchor,
      canEditDelete: mine,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case MessageContextAction.copy:
        final body = (message['body'] ?? '').toString();
        if (body.isNotEmpty) {
          await Clipboard.setData(ClipboardData(text: body));
        }
      case MessageContextAction.edit:
        _controller.beginEdit(message);
      case MessageContextAction.delete:
        await _controller.deleteMessage(message);
      case MessageContextAction.report:
        break;
      case MessageContextAction.businessInfo:
        break;
    }
  }

  Future<void> _openLocation(Map<String, dynamic> location) async {
    final lat = location['lat'];
    final lng = location['lng'];
    if (lat == null || lng == null) return;
    final uri = Uri.parse(
      'https://uri.amap.com/marker?position=$lng,$lat&name=${Uri.encodeComponent((location['label'] ?? 'Геолокация').toString())}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _showOverflowMenu(Offset anchor) async {
    final action = await showMessageContextMenu(
      context,
      anchor: anchor,
      canEditDelete: false,
      showReport: true,
      showBusinessInfo:
          _controller.businessId != null && _controller.businessId!.isNotEmpty,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case MessageContextAction.report:
        await _controller.report();
      case MessageContextAction.businessInfo:
        await _openBusinessInfo();
      default:
        break;
    }
  }

  Future<void> _openBusinessInfo() async {
    final id = _controller.businessId;
    if (id == null || id.isEmpty || _controller.openingBusiness) return;
    _controller.setOpeningBusiness(true);
    try {
      final business = await DiscoveryRepositories.current.findBusinessById(id);
      if (!mounted) return;
      if (business == null) {
        _controller.setError(AppStrings.of(context).chatBusinessUnavailable);
        return;
      }
      final strings = AppStrings.of(context);
      await showBusinessInfoSheet(
        context,
        business: business,
        presenceLabel: _controller.peerOnline
            ? strings.chatOnline
            : _controller.presenceLabel,
        online: _controller.peerOnline,
        onOpenFullCard: (sheetContext) {
          Navigator.of(
            sheetContext,
          ).push(BusinessNavigation.detailRoute(business));
        },
        onOpenRoute: (sheetContext) {
          Navigator.of(
            sheetContext,
          ).push(BusinessNavigation.mapRoute(business));
        },
        onOpenReviews: (sheetContext) {
          Navigator.of(
            sheetContext,
          ).push(BusinessNavigation.detailRoute(business));
        },
        onSecurity: (sheetContext) {
          showEncryptionInfoSheet(sheetContext);
        },
        onReport: () {
          if (!mounted) return;
          _controller.report();
        },
      );
    } catch (e) {
      if (mounted) _controller.setError('$e');
    } finally {
      if (mounted) _controller.setOpeningBusiness(false);
    }
  }

  String _titleInitials(String title) {
    final source = title.trim();
    if (source.isEmpty) return '?';
    final parts = source
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length == 1) {
      final s = parts.first;
      return s.substring(0, s.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final strings = AppStrings.of(context);

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final c = _controller;
        return ColoredBox(
          color: t.background,
          child: SafeArea(
            bottom: false,
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: c.showAttachTray
                          ? () => c.setShowAttachTray(false)
                          : null,
                      child: Row(
                        children: [
                          AppBackButton(
                            onTap: () => Navigator.maybePop(context),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: BusinessChatTitlePill(
                              title: c.title,
                              initials: _titleInitials(c.title),
                              presenceLabel: c.peerTyping
                                  ? 'печатает…'
                                  : c.peerOnline
                                  ? strings.chatOnline
                                  : c.presenceLabel,
                              online: c.peerOnline || c.peerTyping,
                              onSecurityTap: () =>
                                  showEncryptionInfoSheet(context),
                              onTitleTap:
                                  c.businessId != null &&
                                      c.businessId!.isNotEmpty
                                  ? _openBusinessInfo
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 8),
                          AppGlassMoreButton(
                            semanticLabel: strings.chatReport,
                            onTapAt: _showOverflowMenu,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: c.showAttachTray
                          ? () => c.setShowAttachTray(false)
                          : null,
                      child: ConversationMessageList(
                        loading: c.loading,
                        error: c.error,
                        messages: c.messages,
                        peerLastReadAt: c.peerLastReadAt,
                        peerTyping: c.peerTyping,
                        onRetry: c.beginRetry,
                        onMessageLongPress: _onMessageLongPress,
                        onOpenLocation: _openLocation,
                      ),
                    ),
                  ),
                  CompactChatComposer(
                    controller: c.textController,
                    focusNode: c.focusNode,
                    sending: c.sending,
                    canSend: c.canSend,
                    editing: c.editingMessageId != null,
                    showAttachTray: c.showAttachTray,
                    editingLabel: strings.chatEditing,
                    onCancelEdit: c.cancelEdit,
                    onToggleAttach: c.toggleAttachTray,
                    onDismissAttach: () => c.setShowAttachTray(false),
                    onSend: c.send,
                    onVoiceHoldStart: c.startVoiceRecording,
                    onVoiceHoldEnd: c.stopVoiceRecording,
                    recording: c.recording,
                    pendingPreview: c.pending.isEmpty
                        ? null
                        : SizedBox(
                            height: 74,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: c.pending.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final attachment = c.pending[index];
                                final image = attachment.mimeType.startsWith(
                                  'image/',
                                );
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 74,
                                      height: 74,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: t.muted,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: image
                                          ? ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              child: Image.memory(
                                                Uint8List.fromList(
                                                  attachment.bytes,
                                                ),
                                                width: 74,
                                                height: 74,
                                                fit: BoxFit.cover,
                                              ),
                                            )
                                          : Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                HugeIcon(
                                                  icon:
                                                      attachment.mimeType
                                                          .startsWith('audio/')
                                                      ? HugeIcons
                                                            .strokeRoundedMic01
                                                      : attachment.mimeType
                                                            .startsWith(
                                                              'video/',
                                                            )
                                                      ? HugeIcons
                                                            .strokeRoundedVideo01
                                                      : HugeIcons
                                                            .strokeRoundedFile01,
                                                  size: 22,
                                                  color: t.textPrimary,
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  attachment.fileName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: t.text.caption
                                                      .copyWith(fontSize: 9),
                                                ),
                                              ],
                                            ),
                                    ),
                                    Positioned(
                                      right: -5,
                                      top: -5,
                                      child: GestureDetector(
                                        onTap: () => c.removePending(index),
                                        child: Container(
                                          width: 22,
                                          height: 22,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: t.destructive,
                                          ),
                                          child: const HugeIcon(
                                            icon:
                                                HugeIcons.strokeRoundedCancel01,
                                            size: 14,
                                            color: Color(0xFFFFFFFF),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                    attachTray: AttachmentTray(
                      onPhoto: () {
                        c.setShowAttachTray(false);
                        c.attachImage();
                      },
                      onVideo: () {
                        c.setShowAttachTray(false);
                        c.attachVideo();
                      },
                      onVoice: c.toggleVoice,
                      onLocation: () {
                        c.setShowAttachTray(false);
                        _shareLocation();
                      },
                      recording: c.recording,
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
}
