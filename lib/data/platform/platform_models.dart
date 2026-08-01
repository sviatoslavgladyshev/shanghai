import '../../features/discovery/app_language.dart';
import '../../features/discovery/discovery_preferences.dart';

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

enum CouponUiState { available, saved, used, expired, unavailable }

class CouponSummary {
  final String id;
  final String status;
  final DateTime expiresAt;
  final bool claimed;
  final double? discountPercentage;
  final int? discountMinor;
  final String currency;
  final String? businessId;
  final String? type;
  final String? claimStatus;
  final String? code;
  final DateTime? startsAt;
  final DateTime? claimedAt;
  final DateTime? redeemedAt;
  final int? minimumSpendMinor;
  final int? maximumDiscountMinor;
  final int? perCustomerLimit;
  final int? totalRedemptionLimit;
  final bool? combinable;
  final dynamic _titleRaw;
  final dynamic _descriptionRaw;
  final dynamic _businessNameRaw;
  final dynamic _termsRaw;

  const CouponSummary({
    required this.id,
    required dynamic title,
    required this.status,
    required this.expiresAt,
    required this.claimed,
    this.discountPercentage,
    this.discountMinor,
    this.currency = 'CNY',
    this.businessId,
    dynamic businessName,
    dynamic description,
    dynamic terms,
    this.type,
    this.claimStatus,
    this.code,
    this.startsAt,
    this.claimedAt,
    this.redeemedAt,
    this.minimumSpendMinor,
    this.maximumDiscountMinor,
    this.perCustomerLimit,
    this.totalRedemptionLimit,
    this.combinable,
  }) : _titleRaw = title,
       _descriptionRaw = description,
       _businessNameRaw = businessName,
       _termsRaw = terms;

  factory CouponSummary.fromJson(Map<String, dynamic> j) {
    final percentageRaw = j['discount_percentage'] ?? j['discountPercentage'];
    final minorRaw = j['discount_minor'] ?? j['discountMinor'];
    final minSpend = j['minimum_spend_minor'] ?? j['minimumSpendMinor'];
    final maxDiscount =
        j['maximum_discount_minor'] ?? j['maximumDiscountMinor'];
    final perCustomer = j['per_customer_limit'] ?? j['perCustomerLimit'];
    final totalLimit = j['total_redemption_limit'] ?? j['totalRedemptionLimit'];
    final startsRaw = j['starts_at'] ?? j['startsAt'];
    final claimedRaw = j['claimed_at'] ?? j['claimedAt'];
    final redeemedRaw = j['redeemed_at'] ?? j['redeemedAt'];
    final codeRaw = j['code']?.toString().trim();
    return CouponSummary(
      id: j['id'].toString(),
      title: j['title'],
      status: (j['status'] ?? 'ACTIVE').toString(),
      expiresAt: DateTime.parse(j['expires_at'].toString()),
      claimed:
          j['claimed'] == true ||
          (j['claim_status'] ?? j['claimStatus']) != null,
      discountPercentage: percentageRaw == null
          ? null
          : double.tryParse(percentageRaw.toString()),
      discountMinor: minorRaw == null
          ? null
          : int.tryParse(minorRaw.toString()),
      currency: (j['currency'] ?? 'CNY').toString(),
      businessId: (j['business_id'] ?? j['businessId'])?.toString(),
      businessName:
          j['business_name'] ??
          j['businessName'] ??
          j['business_name_i18n'] ??
          j['businessNameI18n'],
      description: j['description'],
      terms: j['terms'],
      type: (j['type'] ?? j['coupon_type'])?.toString(),
      claimStatus: (j['claim_status'] ?? j['claimStatus'])?.toString(),
      code: codeRaw == null || codeRaw.isEmpty ? null : codeRaw,
      startsAt: startsRaw == null
          ? null
          : DateTime.tryParse(startsRaw.toString()),
      claimedAt: claimedRaw == null
          ? null
          : DateTime.tryParse(claimedRaw.toString()),
      redeemedAt: redeemedRaw == null
          ? null
          : DateTime.tryParse(redeemedRaw.toString()),
      minimumSpendMinor: minSpend == null
          ? null
          : int.tryParse(minSpend.toString()),
      maximumDiscountMinor: maxDiscount == null
          ? null
          : int.tryParse(maxDiscount.toString()),
      perCustomerLimit: perCustomer == null
          ? null
          : int.tryParse(perCustomer.toString()),
      totalRedemptionLimit: totalLimit == null
          ? null
          : int.tryParse(totalLimit.toString()),
      combinable: j['combinable'] is bool ? j['combinable'] as bool : null,
    );
  }

  CouponSummary copyWith({
    bool? claimed,
    String? claimStatus,
    String? status,
    DateTime? claimedAt,
    DateTime? redeemedAt,
  }) {
    return CouponSummary(
      id: id,
      title: _titleRaw,
      status: status ?? this.status,
      expiresAt: expiresAt,
      claimed: claimed ?? this.claimed,
      discountPercentage: discountPercentage,
      discountMinor: discountMinor,
      currency: currency,
      businessId: businessId,
      businessName: _businessNameRaw,
      description: _descriptionRaw,
      terms: _termsRaw,
      type: type,
      claimStatus: claimStatus ?? this.claimStatus,
      code: code,
      startsAt: startsAt,
      claimedAt: claimedAt ?? this.claimedAt,
      redeemedAt: redeemedAt ?? this.redeemedAt,
      minimumSpendMinor: minimumSpendMinor,
      maximumDiscountMinor: maximumDiscountMinor,
      perCustomerLimit: perCustomerLimit,
      totalRedemptionLimit: totalRedemptionLimit,
      combinable: combinable,
    );
  }

  String get title => localizedMapText(
    _titleRaw,
    fallback: switch (DiscoveryPreferences.instance.language) {
      AppLanguage.en => 'Coupon',
      AppLanguage.zh => '优惠券',
      AppLanguage.ru => 'Купон',
    },
  );

  String? get description {
    if (_descriptionRaw == null) return null;
    final text = localizedMapText(_descriptionRaw, fallback: '');
    return text.trim().isEmpty ? null : text;
  }

  String? get businessName {
    if (_businessNameRaw == null) return null;
    final text = localizedMapText(_businessNameRaw, fallback: '');
    return text.trim().isEmpty ? null : text;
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
      return currency == 'CNY' ? '−¥$amount' : '−$amount $currency';
    }
    return null;
  }

  /// Offer line without repeating [valueLabel] when the API title embeds it.
  String get offerTitle {
    var text = title.trim();
    final value = valueLabel;
    if (value != null && value.isNotEmpty) {
      if (text.startsWith(value)) {
        text = text.substring(value.length).trim();
      }
      final bare = value.replaceFirst('−', '').trim();
      text = text.replaceFirst(
        RegExp('^(скидка\\s+)?$bare(\\s+off)?\\s*', caseSensitive: false),
        '',
      );
      text = text.replaceFirst(
        RegExp(r'^(на|off|的)\s*', caseSensitive: false),
        '',
      );
      text = text.replaceFirst(RegExp(r'^[-–—:]\s*'), '');
    }
    text = text.trim();
    if (text.isEmpty) return title;
    if (text.length == 1) return text.toUpperCase();
    return '${text[0].toUpperCase()}${text.substring(1)}';
  }

  String get initials {
    final source = (businessName ?? offerTitle).trim();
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

  CouponUiState get uiState {
    final claim = claimStatus?.toUpperCase();
    if (claim == 'REDEEMED' || claim == 'USED') {
      return CouponUiState.used;
    }
    final normalized = status.toUpperCase();
    if (normalized == 'EXPIRED' ||
        expiresAt.toLocal().isBefore(DateTime.now())) {
      return CouponUiState.expired;
    }
    if (normalized == 'REDEEMED' || normalized == 'USED') {
      return CouponUiState.used;
    }
    if (normalized != 'ACTIVE') {
      return CouponUiState.unavailable;
    }
    if (claimed || claim == 'CLAIMED') {
      return CouponUiState.saved;
    }
    return CouponUiState.available;
  }

  /// Free-text terms when the API stores localized copy under `terms`.
  String? get termsText {
    if (_termsRaw == null) return null;
    final raw = _termsRaw;
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      for (final key in const ['text', 'body']) {
        final value = map[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
        if (value != null) {
          final nested = localizedMapText(value, fallback: '');
          if (nested.trim().isNotEmpty) return nested;
        }
      }
      final localized = localizedMapText(map, fallback: '');
      return localized.trim().isEmpty ? null : localized;
    }
    final text = raw.toString().trim();
    return text.isEmpty ? null : text;
  }

  /// Wallet list order: active → used → expired/unavailable.
  int get walletSortRank => switch (uiState) {
    CouponUiState.saved || CouponUiState.available => 0,
    CouponUiState.used => 1,
    CouponUiState.expired || CouponUiState.unavailable => 2,
  };

  /// Redeem QR uses the existing staff-scanned claim payload (not a signed token).
  bool get canShowRedeemQr => uiState == CouponUiState.saved;

  String? redemptionQrPayload(String? userSub) {
    if (!canShowRedeemQr || userSub == null || userSub.isEmpty) return null;
    return 'ateno:coupon-claim:$id:$userSub';
  }

  static String formatMoneyMinor(int minor, String currency) {
    final major = minor / 100;
    final amount = major == major.roundToDouble()
        ? major.toInt().toString()
        : major.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    return currency == 'CNY' ? '¥$amount' : '$amount $currency';
  }

  static List<CouponSummary> sortForWallet(List<CouponSummary> input) {
    final copy = [...input];
    copy.sort((a, b) {
      final rank = a.walletSortRank.compareTo(b.walletSortRank);
      if (rank != 0) return rank;
      return a.expiresAt.compareTo(b.expiresAt);
    });
    return copy;
  }

  /// Picks a localized string using the active app language.
  static String localizedMapText(dynamic value, {required String fallback}) {
    if (value is Map) {
      final map = value.map(
        (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
      );
      final preferred = switch (DiscoveryPreferences.instance.language) {
        AppLanguage.en => const ['en', 'ru', 'zh-Hans', 'zh'],
        AppLanguage.zh => const ['zh-Hans', 'zh', 'en', 'ru'],
        AppLanguage.ru => const ['ru', 'en', 'zh-Hans', 'zh'],
      };
      for (final key in preferred) {
        final picked = map[key]?.trim();
        if (picked != null && picked.isNotEmpty) return picked;
      }
      for (final entry in map.values) {
        final picked = entry.trim();
        if (picked.isNotEmpty) return picked;
      }
    } else if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString().trim();
    }
    return fallback;
  }
}

class ConversationSummary {
  final String id, status, category, lastMessage;
  final String? businessId, businessName, subject;
  final int unreadCount;
  final bool peerOnline;
  final bool pinned;
  final bool archived;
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
    this.pinned = false,
    this.archived = false,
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
        pinned: j['pinned'] == true || j['is_pinned'] == true,
        archived: j['archived'] == true || j['is_archived'] == true,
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
