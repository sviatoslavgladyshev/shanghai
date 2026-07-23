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
}
