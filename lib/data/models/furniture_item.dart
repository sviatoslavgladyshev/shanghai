import 'package:hugeicons/hugeicons.dart';
// SELF-IMPORT REMOVED: import '../data/models/furniture_item.dart';

/// Represents a single piece of furniture used in a design.
class FurnitureItem {
  final String name;
  final String? shortName;
  final String brand;
  final String price;
  final String category;
  final List<List<dynamic>> icon;
  final String? imageUrl;
  final String? productUrl;
  final String? instructions;

  /// Optional list of image URLs for carousel display.
  final List<String>? images;

  const FurnitureItem({
    required this.name,
    this.shortName,
    required this.brand,
    required this.price,
    required this.category,
    required this.icon,
    this.imageUrl,
    this.productUrl,
    this.instructions,
    this.images,
  });

  /// Get all available images (from images list or fallback to imageUrl).
  List<String> get allImages {
    if (images != null && images!.isNotEmpty) return images!;
    if (imageUrl != null && imageUrl!.isNotEmpty) return [imageUrl!];
    return [];
  }

  String get displayName {
    final value = shortName?.trim();
    if (value != null && value.isNotEmpty) return value;
    return name;
  }
}

/// Mock furniture data for different room designs.
class MockFurnitureData {
  MockFurnitureData._();

  static const modernLivingRoom = [
    FurnitureItem(
      name: 'Velvet Sofa',
      brand: 'West Elm',
      price: '\$1,299',
      category: 'Seating',
      icon: HugeIcons.strokeRoundedSofa01,
    ),
    FurnitureItem(
      name: 'Walnut Coffee Table',
      brand: 'Article',
      price: '\$549',
      category: 'Tables',
      icon: HugeIcons.strokeRoundedTableRound,
    ),
    FurnitureItem(
      name: 'Floor Lamp',
      brand: 'CB2',
      price: '\$199',
      category: 'Lighting',
      icon: HugeIcons.strokeRoundedLamp,
    ),
    FurnitureItem(
      name: 'Area Rug 8x10',
      brand: 'Ruggable',
      price: '\$449',
      category: 'Decor',
      icon: HugeIcons.strokeRoundedDiamond,
    ),
    FurnitureItem(
      name: 'Media Console',
      brand: 'IKEA',
      price: '\$349',
      category: 'Storage',
      icon: HugeIcons.strokeRoundedTv01,
    ),
    FurnitureItem(
      name: 'Throw Pillows (Set of 4)',
      brand: 'Crate & Barrel',
      price: '\$120',
      category: 'Decor',
      icon: HugeIcons.strokeRoundedSofa01,
    ),
  ];

  static const cozyBedroom = [
    FurnitureItem(
      name: 'Platform Bed Frame',
      brand: 'Thuma',
      price: '\$895',
      category: 'Bed',
      icon: HugeIcons.strokeRoundedBedDouble,
    ),
    FurnitureItem(
      name: 'Nightstand (Pair)',
      brand: 'West Elm',
      price: '\$598',
      category: 'Tables',
      icon: HugeIcons.strokeRoundedTableRound,
    ),
    FurnitureItem(
      name: 'Linen Duvet Set',
      brand: 'Brooklinen',
      price: '\$289',
      category: 'Bedding',
      icon: HugeIcons.strokeRoundedDiamond,
    ),
    FurnitureItem(
      name: 'Table Lamp',
      brand: 'Muuto',
      price: '\$175',
      category: 'Lighting',
      icon: HugeIcons.strokeRoundedLamp,
    ),
    FurnitureItem(
      name: 'Dresser',
      brand: 'IKEA',
      price: '\$499',
      category: 'Storage',
      icon: HugeIcons.strokeRoundedArchive,
    ),
  ];

  static const minimalOffice = [
    FurnitureItem(
      name: 'Standing Desk',
      brand: 'Uplift',
      price: '\$599',
      category: 'Desk',
      icon: HugeIcons.strokeRoundedTableRound,
    ),
    FurnitureItem(
      name: 'Ergonomic Chair',
      brand: 'Herman Miller',
      price: '\$1,395',
      category: 'Seating',
      icon: HugeIcons.strokeRoundedChair01,
    ),
    FurnitureItem(
      name: 'Monitor Arm',
      brand: 'Fully',
      price: '\$149',
      category: 'Accessories',
      icon: HugeIcons.strokeRoundedComputer,
    ),
    FurnitureItem(
      name: 'Desk Lamp',
      brand: 'BenQ',
      price: '\$109',
      category: 'Lighting',
      icon: HugeIcons.strokeRoundedLamp,
    ),
    FurnitureItem(
      name: 'Bookshelf',
      brand: 'Muji',
      price: '\$320',
      category: 'Storage',
      icon: HugeIcons.strokeRoundedBook01,
    ),
  ];

  /// Generic furniture list for scan-flow generated designs.
  static List<FurnitureItem> forDesign(String roomType, String style) {
    // In a real app this would come from the AI backend.
    // For now return curated mock data based on room type.
    switch (roomType) {
      case 'Bedroom':
        return cozyBedroom;
      case 'Office':
        return minimalOffice;
      default:
        return modernLivingRoom;
    }
  }
}
