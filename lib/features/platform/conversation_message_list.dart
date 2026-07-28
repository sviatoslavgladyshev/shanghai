import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/theme.dart';
import '../../l10n/app_strings.dart';
import 'conversation_message_helpers.dart';
import 'messaging_ui.dart';
import 'platform_error_widgets.dart';

class ConversationMessageList extends StatelessWidget {
  const ConversationMessageList({
    super.key,
    required this.loading,
    required this.error,
    required this.messages,
    required this.peerLastReadAt,
    required this.onRetry,
    required this.onMessageLongPress,
    required this.onOpenLocation,
  });

  final bool loading;
  final String? error;
  final List<dynamic> messages;
  final DateTime? peerLastReadAt;
  final VoidCallback onRetry;
  final void Function(Map message, {required Offset anchor}) onMessageLongPress;
  final void Function(Map<String, dynamic> location) onOpenLocation;

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final strings = AppStrings.of(context);

    if (loading) {
      return Center(
        child: Text(strings.messagesLoading, style: t.text.caption),
      );
    }
    if (error != null) {
      return platformErrorWidget(context, error, onRetry);
    }
    if (messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            strings.chatEmpty,
            textAlign: TextAlign.center,
            style: t.text.body.copyWith(color: t.textSecondary, height: 1.4),
          ),
        ),
      );
    }

    final chronological = messages
        .map((raw) => Map<String, dynamic>.from(raw as Map))
        .toList();
    final reversed = chronological.reversed.toList();

    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      itemCount: reversed.length,
      itemBuilder: (context, index) {
        final message = reversed[index];
        final older = index + 1 < reversed.length ? reversed[index + 1] : null;
        final day = conversationMessageDay(message);
        final olderDay = older == null ? null : conversationMessageDay(older);
        final showDate = day != null && day != olderDay;
        final groupedWithPrevious =
            older != null &&
            conversationSameSender(message, older) &&
            !showDate;
        return _ConversationMessageItem(
          message: message,
          showDate: showDate,
          groupedWithPrevious: groupedWithPrevious,
          peerLastReadAt: peerLastReadAt,
          onMessageLongPress: onMessageLongPress,
          onOpenLocation: onOpenLocation,
        );
      },
    );
  }
}

class _ConversationMessageItem extends StatelessWidget {
  const _ConversationMessageItem({
    required this.message,
    required this.showDate,
    required this.groupedWithPrevious,
    required this.peerLastReadAt,
    required this.onMessageLongPress,
    required this.onOpenLocation,
  });

  final Map<String, dynamic> message;
  final bool showDate;
  final bool groupedWithPrevious;
  final DateTime? peerLastReadAt;
  final void Function(Map message, {required Offset anchor}) onMessageLongPress;
  final void Function(Map<String, dynamic> location) onOpenLocation;

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final strings = AppStrings.of(context);
    final mine = conversationMessageIsMine(message);
    final deleted = conversationMessageIsDeleted(message);
    final edited = message['edited_at'] != null && !deleted;
    final location = deleted ? null : conversationLocationPayload(message);
    final sentAt = DateTime.tryParse(message['sent_at']?.toString() ?? '');

    return Column(
      key: ValueKey(message['id']?.toString() ?? message.hashCode),
      children: [
        if (showDate && sentAt != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              conversationDateSeparatorLabel(
                sentAt.toLocal(),
                today: strings.chatToday,
                yesterday: strings.chatYesterday,
              ),
              style: t.text.caption.copyWith(
                color: t.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(
              top: groupedWithPrevious ? 3 : 10,
              bottom: 2,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.76,
              ),
              child: GestureDetector(
                onLongPressStart: deleted
                    ? null
                    : (details) => onMessageLongPress(
                        message,
                        anchor: details.globalPosition,
                      ),
                child: ChatMessageBubbleStyle(
                  mine: mine,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (deleted)
                        Text(
                          strings.chatDeleted,
                          style: t.text.body.copyWith(
                            fontStyle: FontStyle.italic,
                            color: t.textSecondary,
                          ),
                        )
                      else if (location != null)
                        GestureDetector(
                          onTap: () => onOpenLocation(location),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (location['label'] ?? strings.chatLocation)
                                    .toString(),
                                style: t.text.body,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${location['lat']}, ${location['lng']}',
                                style: t.text.caption,
                              ),
                            ],
                          ),
                        )
                      else if ((message['body'] ?? '').toString().isNotEmpty)
                        Text(
                          message['body'].toString(),
                          softWrap: true,
                          style: t.text.body.copyWith(height: 1.35),
                        ),
                      if (!deleted)
                        ...(message['attachments'] as List? ?? [])
                            .whereType<Map>()
                            .map(
                              (attachment) => _AttachmentPreview(
                                Map<String, dynamic>.from(attachment),
                              ),
                            ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            conversationFormatMessageTime(message['sent_at']),
                            style: t.text.caption.copyWith(
                              color: t.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          if (edited) ...[
                            const SizedBox(width: 6),
                            Text(
                              strings.chatEdited,
                              style: t.text.caption.copyWith(
                                color: t.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                          if (mine && !deleted) ...[
                            const SizedBox(width: 6),
                            Text(
                              conversationMessageIsReadByPeer(
                                    message,
                                    peerLastReadAt,
                                  )
                                  ? strings.chatRead
                                  : strings.chatSent,
                              style: t.text.caption.copyWith(
                                color: t.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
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

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview(this.attachment);

  final Map<String, dynamic> attachment;

  @override
  Widget build(BuildContext context) {
    final mime = (attachment['mime_type'] ?? '').toString();
    final url = attachment['download_url']?.toString();
    final name = (attachment['file_name'] ?? 'файл').toString();
    if (mime.startsWith('image/') && url != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: CachedNetworkImage(
            imageUrl: url,
            width: 220,
            fit: BoxFit.cover,
          ),
        ),
      );
    }
    final label = mime.startsWith('video/')
        ? 'Видео'
        : mime.startsWith('audio/')
        ? 'Голосовое сообщение'
        : name;
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: GestureDetector(
        onTap: url == null ? null : () => launchUrl(Uri.parse(url)),
        child: Text(label, style: context.appTheme.text.caption),
      ),
    );
  }
}
