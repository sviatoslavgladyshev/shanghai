class BookingSummary {
  final String id, status, confirmationCode, timezone;
  final DateTime startsAt;
  final int totalMinor, discountMinor, partySize;
  final String currency;
  const BookingSummary({
    required this.id,
    required this.status,
    required this.confirmationCode,
    required this.timezone,
    required this.startsAt,
    required this.totalMinor,
    required this.discountMinor,
    required this.partySize,
    required this.currency,
  });
  factory BookingSummary.fromJson(Map<String, dynamic> j) => BookingSummary(
    id: j['id'],
    status: j['status'],
    confirmationCode: j['confirmation_code'],
    timezone: j['timezone'],
    startsAt: DateTime.parse(j['starts_at']),
    totalMinor: int.parse(j['total_minor'].toString()),
    discountMinor: int.parse(j['discount_minor'].toString()),
    partySize: j['party_size'],
    currency: j['currency'],
  );
}

class CouponSummary {
  final String id, title, status;
  final DateTime expiresAt;
  final bool claimed;
  const CouponSummary({
    required this.id,
    required this.title,
    required this.status,
    required this.expiresAt,
    required this.claimed,
  });
  factory CouponSummary.fromJson(Map<String, dynamic> j) => CouponSummary(
    id: j['id'],
    title: (j['title']?['ru'] ?? j['title']?['en'] ?? 'Купон').toString(),
    status: j['status'],
    expiresAt: DateTime.parse(j['expires_at']),
    claimed: j['claimed'] == true,
  );
}

class ConversationSummary {
  final String id, status, category, lastMessage;
  final String? businessId, businessName, subject;
  final int unreadCount;
  final bool peerOnline;
  final DateTime? peerLastSeenAt;
  const ConversationSummary({
    required this.id,
    required this.status,
    required this.category,
    required this.lastMessage,
    required this.unreadCount,
    this.businessId,
    this.businessName,
    this.subject,
    this.peerOnline = false,
    this.peerLastSeenAt,
  });
  factory ConversationSummary.fromJson(Map<String, dynamic> j) =>
      ConversationSummary(
        id: j['id'],
        status: j['status'],
        category: j['category'],
        lastMessage: j['last_message']?.toString() ?? '',
        unreadCount: int.parse((j['unread_count'] ?? 0).toString()),
        businessId: (j['business_id'] ?? j['businessId'])?.toString(),
        businessName: j['business_name']?.toString(),
        subject: j['subject']?.toString(),
        peerOnline: j['peer_online'] == true,
        peerLastSeenAt: j['peer_last_seen_at'] == null
            ? null
            : DateTime.tryParse(j['peer_last_seen_at'].toString()),
      );

  String get title {
    final named = businessName?.trim();
    if (named != null && named.isNotEmpty) return named;
    final subjectName = subject?.trim();
    if (subjectName != null && subjectName.isNotEmpty) return subjectName;
    return category;
  }

  String get presenceLabel {
    if (peerOnline) return 'в сети';
    if (peerLastSeenAt == null) return 'не в сети';
    final local = peerLastSeenAt!.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return 'был(а) в $hh:$mm';
  }
}

class NotificationSummary {
  final String id, type, title, body;
  final DateTime createdAt;
  final bool read;
  final Map<String, dynamic> data;
  const NotificationSummary({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.read,
    required this.data,
  });
  factory NotificationSummary.fromJson(Map<String, dynamic> j) =>
      NotificationSummary(
        id: j['id'],
        type: j['type'],
        title: j['title'],
        body: j['body'],
        createdAt: DateTime.parse(j['created_at']),
        read: j['read_at'] != null,
        data: Map<String, dynamic>.from(j['data_json'] ?? {}),
      );
}
