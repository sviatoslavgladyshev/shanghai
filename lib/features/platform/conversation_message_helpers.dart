import 'dart:convert';
import 'dart:math';

class PendingAttachment {
  final List<int> bytes;
  final String fileName;
  final String mimeType;
  final String messageType;
  const PendingAttachment({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
    required this.messageType,
  });
}

bool conversationMessageIsMine(Map message) =>
    (message['sender_role']?.toString() ?? '') == 'CUSTOMER';

bool conversationMessageIsDeleted(Map message) =>
    message['deleted'] == true || message['deleted_at'] != null;

bool conversationMessageIsReadByPeer(Map message, DateTime? peerLastReadAt) {
  if (!conversationMessageIsMine(message) || peerLastReadAt == null) {
    return false;
  }
  final sent = DateTime.tryParse(message['sent_at']?.toString() ?? '');
  if (sent == null) return false;
  return !sent.isAfter(peerLastReadAt);
}

String conversationFormatMessageTime(dynamic value) {
  final dt = DateTime.tryParse(value?.toString() ?? '');
  if (dt == null) return '';
  final local = dt.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

String conversationDateSeparatorLabel(
  DateTime local, {
  required String today,
  required String yesterday,
}) {
  final now = DateTime.now();
  final todayDate = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = todayDate.difference(day).inDays;
  if (diff == 0) return today;
  if (diff == 1) return yesterday;
  final dd = local.day.toString().padLeft(2, '0');
  final mm = local.month.toString().padLeft(2, '0');
  return '$dd.$mm.${local.year}';
}

DateTime? conversationMessageDay(Map message) {
  final dt = DateTime.tryParse(message['sent_at']?.toString() ?? '');
  if (dt == null) return null;
  final local = dt.toLocal();
  return DateTime(local.year, local.month, local.day);
}

bool conversationSameSender(Map a, Map b) =>
    (a['sender_role']?.toString() ?? '') ==
    (b['sender_role']?.toString() ?? '');

Map<String, dynamic>? conversationLocationPayload(Map message) {
  if ((message['message_type']?.toString() ?? '') != 'LOCATION') return null;
  try {
    final parsed = jsonDecode((message['body'] ?? '').toString());
    if (parsed is Map) return Map<String, dynamic>.from(parsed);
  } catch (_) {}
  return null;
}

bool conversationCanSend({
  required String text,
  required List<PendingAttachment> pending,
  required bool sending,
}) {
  if (sending) return false;
  return text.trim().isNotEmpty || pending.isNotEmpty;
}

String conversationClientMessageId({required String prefix}) =>
    '$prefix-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(9999)}';
