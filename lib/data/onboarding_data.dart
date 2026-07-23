import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

import 'design_taxonomy.dart';
export 'design_taxonomy.dart';

// ── Models ─────────────────────────────────────────────────────────────────

class QuestionData {
  final String title;
  final String subtitle;

  const QuestionData({required this.title, required this.subtitle});
}

class PaletteOption {
  final String label;
  final List<Color> colors;

  const PaletteOption({required this.label, required this.colors});
}

class SatisfactionOption {
  final String label;
  final List<List<dynamic>> icon;
  final Color color;

  const SatisfactionOption({
    required this.label,
    required this.icon,
    required this.color,
  });
}

// ── Data Lists ─────────────────────────────────────────────────────────────

const List<QuestionData> onboardingQuestions = [
  // ── First 4 – required for API (room, budget, style, scale) ───────────
  QuestionData(
    title: 'Which room are you designing?',
    subtitle: 'Select the room you want to redesign.',
  ),
  QuestionData(
    title: "What's your budget for this project?",
    subtitle: 'Set a comfortable range.',
  ),
  QuestionData(
    title: 'Which interior style speaks to you?',
    subtitle: 'Pick up to 3 styles that inspire you.',
  ),
  QuestionData(
    title: 'How big of a change do you want?',
    subtitle: 'Choose between one focused refresh or three broader concepts.',
  ),
  // ── Remaining questions (sent while API runs in background) ────────────
  QuestionData(
    title: 'How do you organize your space?',
    subtitle: 'Help us understand your habits.',
  ),
  QuestionData(
    title: 'What color palette feels most "you"?',
    subtitle: 'Choose colors that feel like home.',
  ),
  QuestionData(
    title: 'What matters most when decorating?',
    subtitle: 'Select up to 3 top priorities.',
  ),
  QuestionData(
    title: 'Where do you usually shop?',
    subtitle: 'Pick your usual spots — optional.',
  ),
  QuestionData(
    title: 'Rate your current room',
    subtitle: 'Drag to rate your current space.',
  ),
  QuestionData(
    title: 'How can Ateno help you today?',
    subtitle: 'This will help us personalize your experience.',
  ),
];

const List<StyleOption> interiorStyles = DesignTaxonomy.styleOptions;

const List<IconOption> roomOptions = DesignTaxonomy.roomOptions;

const List<BudgetOption> budgetOptions = DesignTaxonomy.budgetOptions;

const List<PaletteOption> colorPalettes = [
  PaletteOption(
    label: 'Warm Earth',
    colors: [
      Color(0xFFC4785A),
      Color(0xFFE8C9A0),
      Color(0xFF8B5E3C),
      Color(0xFFF5ECD7),
    ],
  ),
  PaletteOption(
    label: 'Cool Blues',
    colors: [
      Color(0xFF1B3A5C),
      Color(0xFF4A90B8),
      Color(0xFF8FB8D0),
      Color(0xFFEDF4F8),
    ],
  ),
  PaletteOption(
    label: 'Monochrome',
    colors: [
      Color(0xFF1A1A1A),
      Color(0xFF4A4A4A),
      Color(0xFFA0A0A0),
      Color(0xFFF0F0F0),
    ],
  ),
  PaletteOption(
    label: 'Forest',
    colors: [
      Color(0xFF2D5016),
      Color(0xFF6B8F47),
      Color(0xFFB5C99A),
      Color(0xFFF2ECD8),
    ],
  ),
  PaletteOption(
    label: 'Blush & Gold',
    colors: [
      Color(0xFFE8B4B8),
      Color(0xFFD4AF37),
      Color(0xFFF7E7CE),
      Color(0xFFFAF0F0),
    ],
  ),
  PaletteOption(
    label: 'Ocean',
    colors: [
      Color(0xFF006D77),
      Color(0xFF43B5C0),
      Color(0xFFB5D8DC),
      Color(0xFFF0F8F9),
    ],
  ),
];

const List<DesignTaxonomyOption> organizeOptions = [
  DesignTaxonomyOption(
    value: 'Minimal and clean',
    label: 'Minimal and clean',
    icon: HugeIcons.strokeRoundedHouse04,
  ),
  DesignTaxonomyOption(
    value: 'Gets messy easily',
    label: 'Gets messy easily',
    icon: HugeIcons.strokeRoundedDeliveryBox02,
  ),
  DesignTaxonomyOption(
    value: 'Comfort over looks',
    label: 'Comfort over looks',
    icon: HugeIcons.strokeRoundedStars,
  ),
  DesignTaxonomyOption(
    value: 'Organize by function',
    label: 'Organize by function',
    icon: HugeIcons.strokeRoundedTarget01,
  ),
  DesignTaxonomyOption(
    value: 'No system yet',
    label: 'No system yet',
    icon: HugeIcons.strokeRoundedIdea01,
  ),
];

const List<DesignTaxonomyOption> priorityOptions = [
  DesignTaxonomyOption(
    value: 'Comfort & function',
    label: 'Comfort & function',
    icon: HugeIcons.strokeRoundedSofa01,
  ),
  DesignTaxonomyOption(
    value: 'Aesthetics first',
    label: 'Aesthetics first',
    icon: HugeIcons.strokeRoundedStars,
  ),
  DesignTaxonomyOption(
    value: 'Budget-friendly',
    label: 'Budget-friendly',
    icon: HugeIcons.strokeRoundedMoneyBag01,
  ),
  DesignTaxonomyOption(
    value: 'Timeless quality',
    label: 'Timeless quality',
    icon: HugeIcons.strokeRoundedCrown,
  ),
  DesignTaxonomyOption(
    value: 'Eco-friendly',
    label: 'Eco-friendly',
    icon: HugeIcons.strokeRoundedLeaf01,
  ),
  DesignTaxonomyOption(
    value: 'Easy maintenance',
    label: 'Easy maintenance',
    icon: HugeIcons.strokeRoundedCleaningBucket,
  ),
];

const List<DesignTaxonomyOption> shopOptions = [
  DesignTaxonomyOption(
    value: 'IKEA',
    label: 'IKEA',
    icon: HugeIcons.strokeRoundedStore01,
  ),
  DesignTaxonomyOption(
    value: 'Amazon',
    label: 'Amazon',
    icon: HugeIcons.strokeRoundedDeliveryBox01,
  ),
  DesignTaxonomyOption(
    value: 'Local boutiques',
    label: 'Local boutiques',
    icon: HugeIcons.strokeRoundedShoppingBag01,
  ),
  DesignTaxonomyOption(
    value: 'Vintage / Thrift',
    label: 'Vintage / Thrift',
    icon: HugeIcons.strokeRoundedRecycle01,
  ),
  DesignTaxonomyOption(
    value: 'Designer stores',
    label: 'Designer stores',
    icon: HugeIcons.strokeRoundedDiamond01,
  ),
  DesignTaxonomyOption(
    value: 'Online / Pinterest',
    label: 'Online / Pinterest',
    icon: HugeIcons.strokeRoundedGlobe02,
  ),
];

const List<DesignTaxonomyOption> goalOptions = [
  DesignTaxonomyOption(
    value: 'Redesign a room',
    label: 'Redesign a room',
    icon: HugeIcons.strokeRoundedPaintBoard,
  ),
  DesignTaxonomyOption(
    value: 'Get furniture ideas',
    label: 'Get furniture ideas',
    icon: HugeIcons.strokeRoundedSofa01,
  ),
  DesignTaxonomyOption(
    value: 'Find my style',
    label: 'Find my style',
    icon: HugeIcons.strokeRoundedSparkles,
  ),
  DesignTaxonomyOption(
    value: 'Plan a renovation',
    label: 'Plan a renovation',
    icon: HugeIcons.strokeRoundedPaintBrush01,
  ),
  DesignTaxonomyOption(
    value: 'Explore & discover',
    label: 'Explore & discover',
    icon: HugeIcons.strokeRoundedCompass01,
  ),
];

const List<SatisfactionOption> satisfactionOptions = [
  SatisfactionOption(
    label: 'Unsatisfied',
    icon: HugeIcons.strokeRoundedCrying,
    color: Color(0xFFEF4444),
  ),
  SatisfactionOption(
    label: 'A bit off',
    icon: HugeIcons.strokeRoundedAngry,
    color: Color(0xFFF97316),
  ),
  SatisfactionOption(
    label: 'Neutral',
    icon: HugeIcons.strokeRoundedFlushed,
    color: Color(0xFFEAB308),
  ),
  SatisfactionOption(
    label: 'Pretty good',
    icon: HugeIcons.strokeRoundedHappy01,
    color: Color(0xFF84CC16),
  ),
  SatisfactionOption(
    label: 'Amazing!',
    icon: HugeIcons.strokeRoundedInLove,
    color: Color(0xFF22C55E),
  ),
];
