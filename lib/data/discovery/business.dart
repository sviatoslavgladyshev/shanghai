import '../../features/discovery/app_language.dart';
import '../../features/discovery/discovery_preferences.dart';

enum VerificationStatus { unverified, pending, verified }

class LocalizedText {
  final String ru;
  final String zhHans;
  final String en;

  const LocalizedText({
    required this.ru,
    required this.zhHans,
    required this.en,
  });

  /// Resolves copy for the active (or provided) app language.
  String resolve([AppLanguage? language]) {
    final lang = language ?? DiscoveryPreferences.instance.language;
    final primary = switch (lang) {
      AppLanguage.en => en,
      AppLanguage.zh => zhHans,
      AppLanguage.ru => ru,
    };
    final trimmed = primary.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (ru.trim().isNotEmpty) return ru.trim();
    if (en.trim().isNotEmpty) return en.trim();
    return zhHans.trim();
  }

  /// Original / map name under the preferred title when it differs (AMap-style).
  String? secondaryOriginal([AppLanguage? language]) {
    final primary = resolve(language);
    if (primary.isEmpty) return null;
    for (final candidate in [zhHans, en, ru]) {
      final value = candidate.trim();
      if (value.isNotEmpty && value != primary) return value;
    }
    return null;
  }
}

class BusinessRequirement {
  final bool foreignersAccepted;
  final bool passportRequired;
  final bool chinesePhoneRequired;
  final bool chineseIdRequired;
  final bool reservationRequired;

  const BusinessRequirement({
    required this.foreignersAccepted,
    this.passportRequired = false,
    this.chinesePhoneRequired = false,
    this.chineseIdRequired = false,
    this.reservationRequired = false,
  });
}

class Business {
  final String id;
  final LocalizedText name;
  final LocalizedText description;
  final String category;
  final String city;
  final String district;
  final String chineseAddress;
  final String translatedAddress;
  final String metro;
  final double rating;
  final int reviewCount;
  final int likeCount;
  final double peerRating;
  final int peerReviewCount;
  final int peerLikeCount;
  final double? score;
  final int impressions7d;
  final int clicks7d;
  final int converts7d;
  final double velocity7d;
  final String priceRange;
  final double distanceKm;
  final double latitude;
  final double longitude;
  final bool openNow;
  final bool russianSpeaking;
  final bool englishSpeaking;
  final List<String> paymentMethods;
  final List<String> tags;
  final BusinessRequirement requirements;
  final VerificationStatus verification;
  final String? phone;
  final String? telegramHandle;
  final String? whatsappNumber;
  final String? wechatId;
  final String? logoUrl;
  final String? bannerUrl;
  final List<String> bannerUrls;
  final List<int> metroLines;

  const Business({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.city,
    required this.district,
    required this.chineseAddress,
    required this.translatedAddress,
    required this.metro,
    required this.rating,
    required this.reviewCount,
    this.likeCount = 0,
    this.peerRating = 0,
    this.peerReviewCount = 0,
    this.peerLikeCount = 0,
    this.score,
    this.impressions7d = 0,
    this.clicks7d = 0,
    this.converts7d = 0,
    this.velocity7d = 0,
    required this.priceRange,
    required this.distanceKm,
    required this.latitude,
    required this.longitude,
    required this.openNow,
    required this.russianSpeaking,
    required this.englishSpeaking,
    required this.paymentMethods,
    required this.tags,
    required this.requirements,
    this.verification = VerificationStatus.unverified,
    this.phone,
    this.telegramHandle,
    this.whatsappNumber,
    this.wechatId,
    this.logoUrl,
    this.bannerUrl,
    this.bannerUrls = const [],
    this.metroLines = const [],
  });

  /// Prefer [bannerUrls]; fall back to a single-item list from [bannerUrl].
  List<String> get resolvedBannerUrls {
    if (bannerUrls.isNotEmpty) return bannerUrls;
    final single = bannerUrl?.trim() ?? '';
    if (single.isNotEmpty) return [single];
    return const [];
  }

  bool get hasExternalContacts =>
      (phone != null && phone!.trim().isNotEmpty) ||
      (telegramHandle != null && telegramHandle!.trim().isNotEmpty) ||
      (whatsappNumber != null && whatsappNumber!.trim().isNotEmpty) ||
      (wechatId != null && wechatId!.trim().isNotEmpty);

  Business copyWith({
    double? rating,
    int? reviewCount,
    int? likeCount,
    double? peerRating,
    int? peerReviewCount,
    int? peerLikeCount,
    double? score,
    int? impressions7d,
    int? clicks7d,
    int? converts7d,
    double? velocity7d,
    double? distanceKm,
    String? phone,
    String? telegramHandle,
    String? whatsappNumber,
    String? wechatId,
    String? logoUrl,
    String? bannerUrl,
    List<String>? bannerUrls,
    List<int>? metroLines,
  }) {
    return Business(
      id: id,
      name: name,
      description: description,
      category: category,
      city: city,
      district: district,
      chineseAddress: chineseAddress,
      translatedAddress: translatedAddress,
      metro: metro,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      likeCount: likeCount ?? this.likeCount,
      peerRating: peerRating ?? this.peerRating,
      peerReviewCount: peerReviewCount ?? this.peerReviewCount,
      peerLikeCount: peerLikeCount ?? this.peerLikeCount,
      score: score ?? this.score,
      impressions7d: impressions7d ?? this.impressions7d,
      clicks7d: clicks7d ?? this.clicks7d,
      converts7d: converts7d ?? this.converts7d,
      velocity7d: velocity7d ?? this.velocity7d,
      priceRange: priceRange,
      distanceKm: distanceKm ?? this.distanceKm,
      latitude: latitude,
      longitude: longitude,
      openNow: openNow,
      russianSpeaking: russianSpeaking,
      englishSpeaking: englishSpeaking,
      paymentMethods: paymentMethods,
      tags: tags,
      requirements: requirements,
      verification: verification,
      phone: phone ?? this.phone,
      telegramHandle: telegramHandle ?? this.telegramHandle,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      wechatId: wechatId ?? this.wechatId,
      logoUrl: logoUrl ?? this.logoUrl,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      bannerUrls: bannerUrls ?? this.bannerUrls,
      metroLines: metroLines ?? this.metroLines,
    );
  }
}
