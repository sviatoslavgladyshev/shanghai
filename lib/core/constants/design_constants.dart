import 'package:hugeicons/hugeicons.dart';

/// Centralises the budget label ↔ value ↔ display-range mappings used
/// by the scan flow and result screens.
class BudgetUtils {
  BudgetUtils._();

  /// Maps a UI budget label to a numeric string for the API.
  static String? labelToApiValue(String? label) {
    switch (label) {
      case 'Low':
        return '1000';
      case 'Medium':
        return '5000';
      case 'High':
        return '15000';
      case 'Premium':
        return '50000';
      default:
        return null;
    }
  }

  /// Maps a UI budget label to the upper bound for analyze-and-generate.
  /// Example: a medium range of 500-1000 should send 1000.
  static int? labelToAnalyzeMaxBudget(String? label) {
    switch (label) {
      case 'Low':
        return 500;
      case 'Medium':
        return 1000;
      case 'High':
        return 5000;
      case 'Premium':
        return 15000;
      default:
        return null;
    }
  }

  /// Returns a compact range label for badges / tags.
  static String rangeLabel(String budget) {
    switch (budget) {
      case 'Low':
        return '<\$1k';
      case 'Medium':
        return '\$1k–5k';
      case 'High':
        return '\$5k–15k';
      case 'Premium':
        return '>\$15k';
      default:
        return budget;
    }
  }

  /// Converts a raw budget value (e.g. "\$500", "\$5000") to a
  /// user-friendly range label (e.g. "<\$1k", "\$1k–5k").
  static String displayLabel(String budget) {
    final cleaned = budget.replaceAll(RegExp(r'[^\d.]'), '');
    final amount = double.tryParse(cleaned);
    if (amount == null) return budget;
    if (amount < 1000) return '<\$1k';
    if (amount < 5000) return '\$1k–5k';
    if (amount < 15000) return '\$5k–15k';
    return '>\$15k';
  }
}

enum ScaleOfChange { refresh, reimagine }

extension ScaleOfChangeX on ScaleOfChange {
  bool get usesFullyMode => this == ScaleOfChange.reimagine;
}

/// Fallback number of design concepts a single Reimagine run produces, used
/// only until the real value is fetched from the backend (see
/// `UsageStats.reimagineConceptsPerRun`, sourced from interra_backend's
/// `ATENO_REIMAGINE_CONCEPT_COUNT` env var). Kept in sync manually as a
/// last-resort default for cold start / offline paywall copy.
const int defaultReimagineConceptsPerRun = 3;

class ScaleOfChangeOptionData {
  final ScaleOfChange value;
  final String label;
  final String subtitle;
  final List<List<dynamic>> icon;
  final String image;

  const ScaleOfChangeOptionData({
    required this.value,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.image,
  });
}

const List<ScaleOfChangeOptionData> scaleOfChangeOptions = [
  ScaleOfChangeOptionData(
    value: ScaleOfChange.refresh,
    label: 'Refresh',
    subtitle: 'One focused update.',
    icon: HugeIcons.strokeRoundedSofa01,
    image: 'assets/onboarding/questions_image/scale/refresh-card.webp',
  ),
  ScaleOfChangeOptionData(
    value: ScaleOfChange.reimagine,
    label: 'Reimagine',
    subtitle: 'Three broader concepts.',
    icon: HugeIcons.strokeRoundedSparkles,
    image: 'assets/onboarding/questions_image/scale/reimagine-card.webp',
  ),
];

/// Maps room / style labels to their HugeIcons constants.
class DesignIcons {
  DesignIcons._();

  /// Returns the icon data for a room type label, or `null`.
  static List<List<dynamic>>? forRoom(String? room) {
    switch (room?.trim().toLowerCase()) {
      case 'living room':
        return HugeIcons.strokeRoundedSofa01;
      case 'bedroom':
        return HugeIcons.strokeRoundedBedDouble;
      case 'kitchen':
        return HugeIcons.strokeRoundedKitchenUtensils;
      case 'bathroom':
        return HugeIcons.strokeRoundedBathtub01;
      case 'office':
        return HugeIcons.strokeRoundedOffice;
      case 'dining room':
        return HugeIcons.strokeRoundedChair01;
      default:
        return null;
    }
  }

  /// Returns the icon data for a design style label, or `null`.
  static List<List<dynamic>>? forStyle(String? style) {
    switch (style?.trim().toLowerCase()) {
      case 'modern':
        return HugeIcons.strokeRoundedHouse04;
      case 'minimalist':
        return HugeIcons.strokeRoundedCube;
      case 'industrial':
        return HugeIcons.strokeRoundedFactory;
      case 'scandinavian':
        return HugeIcons.strokeRoundedSun03;
      case 'bohemian':
        return HugeIcons.strokeRoundedPaintBrush01;
      case 'classic':
        return HugeIcons.strokeRoundedCrown;
      default:
        return null;
    }
  }
}
