class BookingSummary {
  final String id, status, confirmationCode, timezone;
  final DateTime startsAt;
  final int totalMinor, discountMinor, partySize;
  final String currency;
  final String? businessId;
  final String? businessName;
  final String? locationName;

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
    this.businessId,
    this.businessName,
    this.locationName,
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
    businessId: (j['business_id'] ?? j['businessId'])?.toString(),
    businessName: j['business_name']?.toString(),
    locationName: j['location_name']?.toString(),
  );
}

class CouponSummary {
  final String id, title, status;
  final DateTime expiresAt;
  final bool claimed;
  final double? discountPercentage;
  final int? discountMinor;
  final String currency;

  const CouponSummary({
    required this.id,
    required this.title,
    required this.status,
    required this.expiresAt,
    required this.claimed,
    this.discountPercentage,
    this.discountMinor,
    this.currency = 'CNY',
  });

  factory CouponSummary.fromJson(Map<String, dynamic> j) {
    final percentageRaw = j['discount_percentage'] ?? j['discountPercentage'];
    final minorRaw = j['discount_minor'] ?? j['discountMinor'];
    return CouponSummary(
      id: j['id'],
      title: (j['title']?['ru'] ?? j['title']?['en'] ?? 'Купон').toString(),
      status: j['status'],
      expiresAt: DateTime.parse(j['expires_at']),
      claimed: j['claimed'] == true,
      discountPercentage: percentageRaw == null
          ? null
          : double.tryParse(percentageRaw.toString()),
      discountMinor: minorRaw == null
          ? null
          : int.tryParse(minorRaw.toString()),
      currency: (j['currency'] ?? 'CNY').toString(),
    );
  }

  /// Discount shown on coupon surfaces (bookings stay price-free).
  String? get valueLabel {
    final percentage = discountPercentage;
    if (percentage != null && percentage > 0) {
      final text = percentage == percentage.roundToDouble()
          ? percentage.toInt().toString()
          : percentage.toString();
      return '−$text%';
    }
    final minor = discountMinor;
    if (minor != null && minor > 0) {
      final major = minor / 100;
      final amount = major == major.roundToDouble()
          ? major.toInt().toString()
          : major.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
      return currency == 'CNY' ? '¥$amount' : '$amount $currency';
    }
    return null;
  }
}

class ConversationSummary {
  final String id, status, category, lastMessage;
  final String? businessId, businessName, subject;
  final int unreadCount;
  final bool peerOnline;
  final DateTime? peerLastSeenAt;
  final DateTime? lastMessageAt;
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
    this.lastMessageAt,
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
        lastMessageAt: j['last_message_at'] == null
            ? null
            : DateTime.tryParse(j['last_message_at'].toString()),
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

  String get initials {
    final source = title.trim();
    if (source.isEmpty) return '?';
    final parts = source
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final s = parts.first;
      final end = s.length >= 2 ? 2 : 1;
      return s.substring(0, end).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  String get timeLabel {
    final at = lastMessageAt?.toLocal();
    if (at == null) return '';
    final now = DateTime.now();
    final sameDay =
        at.year == now.year && at.month == now.month && at.day == now.day;
    final hh = at.hour.toString().padLeft(2, '0');
    final mm = at.minute.toString().padLeft(2, '0');
    if (sameDay) return '$hh:$mm';
    final yesterday = now.subtract(const Duration(days: 1));
    final isYesterday =
        at.year == yesterday.year &&
        at.month == yesterday.month &&
        at.day == yesterday.day;
    if (isYesterday) return 'Вчера';
    final dd = at.day.toString().padLeft(2, '0');
    final mo = at.month.toString().padLeft(2, '0');
    return '$dd.$mo';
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
