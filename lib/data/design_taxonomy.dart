import 'package:hugeicons/hugeicons.dart';

class DesignTaxonomyOption {
  final String value;
  final String label;
  final String? subtitle;
  final String? image;
  final List<List<dynamic>>? icon;
  final List<String> aliases;

  const DesignTaxonomyOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.image,
    this.icon,
    this.aliases = const [],
  });
}

typedef IconOption = DesignTaxonomyOption;
typedef StyleOption = DesignTaxonomyOption;
typedef BudgetOption = DesignTaxonomyOption;

class DesignTaxonomy {
  DesignTaxonomy._();

  static const List<List<dynamic>> budgetChipIcon =
      HugeIcons.strokeRoundedDollarCircle;

  static const List<DesignTaxonomyOption> roomOptions = [
    DesignTaxonomyOption(
      value: 'Living Room',
      label: 'Living Room',
      image: 'assets/onboarding/questions_image/room/living_room-card.webp',
      icon: HugeIcons.strokeRoundedSofa01,
    ),
    DesignTaxonomyOption(
      value: 'Bedroom',
      label: 'Bedroom',
      image: 'assets/onboarding/questions_image/room/bedroom-card.webp',
      icon: HugeIcons.strokeRoundedBedDouble,
    ),
    DesignTaxonomyOption(
      value: 'Kitchen',
      label: 'Kitchen',
      image: 'assets/onboarding/questions_image/room/kitchen-card.webp',
      icon: HugeIcons.strokeRoundedKitchenUtensils,
    ),
    DesignTaxonomyOption(
      value: 'Bathroom',
      label: 'Bathroom',
      image: 'assets/onboarding/questions_image/room/bathroom-card.webp',
      icon: HugeIcons.strokeRoundedBathtub01,
    ),
    DesignTaxonomyOption(
      value: 'Office',
      label: 'Office',
      image: 'assets/onboarding/questions_image/room/office-card.webp',
      icon: HugeIcons.strokeRoundedOffice,
    ),
    DesignTaxonomyOption(
      value: 'Dining Room',
      label: 'Dining Room',
      image: 'assets/onboarding/questions_image/room/dining_room-card.webp',
      icon: HugeIcons.strokeRoundedChair01,
    ),
    DesignTaxonomyOption(
      value: 'Dorm Room',
      label: 'Dorm Room',
      image: 'assets/onboarding/questions_image/room/dorm-card.webp',
      icon: HugeIcons.strokeRoundedBedBunk,
      aliases: ['Dorm', 'Dorms', 'Student Room'],
    ),
  ];

  static const List<DesignTaxonomyOption> styleOptions = [
    DesignTaxonomyOption(
      value: 'Modern',
      label: 'Modern',
      image: 'assets/onboarding/questions_image/style/modern-card.webp',
      icon: HugeIcons.strokeRoundedHouse04,
    ),
    DesignTaxonomyOption(
      value: 'Minimalist',
      label: 'Minimalist',
      image: 'assets/onboarding/questions_image/style/minimalist-card.webp',
      icon: HugeIcons.strokeRoundedCube,
    ),
    DesignTaxonomyOption(
      value: 'Industrial',
      label: 'Industrial',
      image: 'assets/onboarding/questions_image/style/industrial-card.webp',
      icon: HugeIcons.strokeRoundedFactory,
    ),
    DesignTaxonomyOption(
      value: 'Scandinavian',
      label: 'Scandinavian',
      image: 'assets/onboarding/questions_image/style/scandinavian-card.webp',
      icon: HugeIcons.strokeRoundedSun03,
    ),
    DesignTaxonomyOption(
      value: 'Bohemian',
      label: 'Bohemian',
      image: 'assets/onboarding/questions_image/style/boho-card.webp',
      icon: HugeIcons.strokeRoundedPaintBrush01,
    ),
    DesignTaxonomyOption(
      value: 'Classic',
      label: 'Classic',
      image: 'assets/onboarding/questions_image/style/classic-card.webp',
      icon: HugeIcons.strokeRoundedCrown,
    ),
  ];

  static const List<DesignTaxonomyOption> budgetOptions = [
    DesignTaxonomyOption(
      value: 'under \$1,000',
      label: '< \$1,000',
      image: 'assets/onboarding/questions_image/budget/low-centered.webp',
      aliases: [r'under $1,000', r'$1,000 and under', r'$0 - $999', 'low'],
    ),
    DesignTaxonomyOption(
      value: '\$1,000 - \$5,000',
      label: '\$1k - \$5k',
      image: 'assets/onboarding/questions_image/budget/medium-centered.webp',
      aliases: [
        '\$1,000 - \$3,000',
        '1,000 - 5,000',
        '\$1,000 to \$5,000',
        'medium',
      ],
    ),
    DesignTaxonomyOption(
      value: '\$5,000 - \$15,000',
      label: '\$5k - \$15k',
      image: 'assets/onboarding/questions_image/budget/high-centered.webp',
      aliases: ['\$3,000+', '\$5,000 to \$15,000', 'high'],
    ),
    DesignTaxonomyOption(
      value: '\$15,000+',
      label: '\$15k+',
      image: 'assets/onboarding/questions_image/budget/premium-centered.webp',
      aliases: ['\$15,000+', 'premium budget', 'premium'],
    ),
  ];

  static const List<DesignTaxonomyOption> scaleOptions = [
    DesignTaxonomyOption(
      value: 'refresh',
      label: 'Refresh',
      subtitle: 'Keep the room, update the furniture',
      image: 'assets/onboarding/questions_image/scale/refresh.webp',
      icon: HugeIcons.strokeRoundedSofa01,
      aliases: ['furniture refresh', 'small'],
    ),
    DesignTaxonomyOption(
      value: 'reimagine',
      label: 'Reimagine',
      subtitle: 'Explore a new direction for the space',
      image: 'assets/onboarding/questions_image/scale/reimagine.webp',
      icon: HugeIcons.strokeRoundedSparkles,
      aliases: ['reimagine the room', 'large', 'full'],
    ),
  ];

  static const List<DesignTaxonomyOption> dateOptions = [
    DesignTaxonomyOption(
      value: 'Newest First',
      label: 'Newest First',
      icon: HugeIcons.strokeRoundedArrowDown01,
    ),
    DesignTaxonomyOption(
      value: 'Oldest First',
      label: 'Oldest First',
      icon: HugeIcons.strokeRoundedArrowUp01,
    ),
  ];

  static List<String> labels(List<DesignTaxonomyOption> options) {
    return List<String>.unmodifiable(options.map((option) => option.label));
  }

  static DesignTaxonomyOption? optionFor(
    List<DesignTaxonomyOption> options,
    String? value,
  ) {
    if (value == null || value.isEmpty) return null;
    final normalizedValue = _normalize(value);
    for (final option in options) {
      if (_normalize(option.value) == normalizedValue ||
          _normalize(option.label) == normalizedValue ||
          option.aliases.any((alias) => _normalize(alias) == normalizedValue)) {
        return option;
      }
    }
    return null;
  }

  static String? labelFor(List<DesignTaxonomyOption> options, String? value) {
    return optionFor(options, value)?.label ?? value;
  }

  static String? subtitleFor(
    List<DesignTaxonomyOption> options,
    String? value,
  ) {
    return optionFor(options, value)?.subtitle;
  }

  static List<List<dynamic>>? iconFor(
    List<DesignTaxonomyOption> options,
    String? value,
  ) {
    return optionFor(options, value)?.icon;
  }

  static bool matchesRoom(Iterable<String> selectedValues, String? roomType) {
    if (selectedValues.isEmpty) return true;
    final normalizedRoom = _normalize(roomType);
    for (final selectedValue in selectedValues) {
      final selected = labelFor(roomOptions, selectedValue) ?? selectedValue;
      if (normalizedRoom == _normalize(selected)) return true;
    }
    return false;
  }

  static bool matchesStyle(Iterable<String> selectedValues, String? style) {
    if (selectedValues.isEmpty) return true;
    final normalizedStyle = _normalize(style);
    for (final selectedValue in selectedValues) {
      final selected = labelFor(styleOptions, selectedValue) ?? selectedValue;
      if (normalizedStyle == _normalize(selected)) return true;
    }
    return false;
  }

  static bool matchesScale(
    Iterable<String> selectedValues,
    String? scaleOfChange,
  ) {
    if (selectedValues.isEmpty) return true;
    final normalizedScale = _normalize(scaleOfChange);
    for (final selectedValue in selectedValues) {
      final selected = labelFor(scaleOptions, selectedValue) ?? selectedValue;
      if (normalizedScale == _normalize(selected)) return true;
      // Also match against the raw enum value.
      final option = optionFor(scaleOptions, selectedValue);
      if (option != null && normalizedScale == _normalize(option.value)) {
        return true;
      }
    }
    return false;
  }

  static bool matchesBudget(Iterable<String> selectedValues, String? budget) {
    if (selectedValues.isEmpty) return true;
    for (final selectedValue in selectedValues) {
      if (_matchesBudgetValue(selectedValue, budget)) return true;
    }
    return false;
  }

  static bool _matchesBudgetValue(String selectedValue, String? budget) {
    final selected = optionFor(budgetOptions, selectedValue);
    if (selected == null) {
      return _normalize(budget) == _normalize(selectedValue);
    }

    final selectedBand = selected.label;
    final budgetBand = budgetBandFor(budget);
    if (budgetBand != null) {
      final budgetBandLabel =
          optionFor(budgetOptions, budgetBand)?.label ?? budgetBand;
      return _normalize(budgetBandLabel) == _normalize(selectedBand);
    }
    return _normalize(budget) == _normalize(selectedBand);
  }

  static String? budgetBandFor(String? budget) {
    final option = optionFor(budgetOptions, budget);
    if (option != null) return option.label;

    final amount = _extractAmount(budget);
    if (amount != null) {
      if (amount < 1000) return 'Low';
      if (amount < 5000) return 'Medium';
      if (amount < 15000) return 'High';
      return 'Premium';
    }

    final normalized = _normalize(budget) ?? '';
    if (normalized.contains('low') || normalized.contains('under')) {
      return 'Low';
    }
    if (normalized.contains('medium') || normalized.contains('1,000')) {
      return 'Medium';
    }
    if (normalized.contains('high') || normalized.contains('5,000')) {
      return 'High';
    }
    if (normalized.contains('premium') || normalized.contains('15,000')) {
      return 'Premium';
    }
    return null;
  }

  static String? selectedDateSort(String? selectedValue) {
    final selected = optionFor(dateOptions, selectedValue);
    return selected?.label;
  }

  static String selectedDateSortFor(Iterable<String> selectedValues) {
    final resolvedLabels = selectedValues
        .map((value) => optionFor(dateOptions, value)?.label ?? value)
        .map(_normalize)
        .whereType<String>()
        .toSet();
    final oldest = _normalize('Oldest First');
    final newest = _normalize('Newest First');
    if (resolvedLabels.contains(oldest) && !resolvedLabels.contains(newest)) {
      return 'Oldest First';
    }
    return 'Newest First';
  }

  static String? _normalize(String? value) {
    return value?.trim().toLowerCase();
  }

  static double? _extractAmount(String? budget) {
    if (budget == null || budget.isEmpty) return null;
    final normalized = budget.replaceAll(',', '');
    final match = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(normalized);
    if (match == null) return null;
    return double.tryParse(match.group(1)!);
  }
}
