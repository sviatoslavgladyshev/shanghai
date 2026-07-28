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
    return switch (lang) {
      AppLanguage.en => en,
      AppLanguage.zh => zhHans,
      AppLanguage.ru => ru,
    };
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
  });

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
    );
  }
}
