import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/storage_url_utils.dart';

// SELF-IMPORT REMOVED: import '../data/models/design.dart';
/// Represents a design stored in Firestore.
class Design {
  final String id;
  final String roomType;
  final String style;
  final String budget;
  final String? generationStatus;
  final String? generationError;
  final DateTime? generationRequestedAt;
  final DateTime? generationStartedAt;
  final DateTime? generationCompletedAt;
  final DateTime? generationFailedAt;
  final String? modelUrl;
  final String? sourceImageUrl;
  final String? threeDStatus;
  final String? threeDSourceImage;
  final int threeDAttempts;
  final String? threeDLastError;
  final DateTime? threeDRequestedAt;
  final DateTime? threeDStartedAt;
  final DateTime? threeDCompletedAt;
  final String? customName;
  final DateTime createdAt;
  final List<DesignFurnitureItem> furniture;
  final List<Map<String, dynamic>> generatedConceptsData;
  final String? thumbnailUrl;
  final String? summary;
  final String? scaleOfChange;
  final String? aspectRatio;
  final String? resolution;
  final String? analysisResult;
  final bool isFavorite;
  final DesignReactionCounts overallReactionCounts;
  final Map<int, DesignReactionCounts> conceptReactionCounts;

  const Design({
    required this.id,
    required this.roomType,
    required this.style,
    required this.budget,
    this.generationStatus,
    this.generationError,
    this.generationRequestedAt,
    this.generationStartedAt,
    this.generationCompletedAt,
    this.generationFailedAt,
    this.modelUrl,
    this.sourceImageUrl,
    this.threeDStatus,
    this.threeDSourceImage,
    this.threeDAttempts = 0,
    this.threeDLastError,
    this.threeDRequestedAt,
    this.threeDStartedAt,
    this.threeDCompletedAt,
    this.customName,
    required this.createdAt,
    this.furniture = const [],
    this.generatedConceptsData = const [],
    this.thumbnailUrl,
    this.summary,
    this.scaleOfChange,
    this.aspectRatio,
    this.resolution,
    this.analysisResult,
    this.isFavorite = false,
    this.overallReactionCounts = const DesignReactionCounts(),
    this.conceptReactionCounts = const {},
  });

  /// Copies the design, preserving every field not explicitly overridden.
  /// Pass [clearCustomName] to reset [customName] to null (a plain null
  /// argument means "keep the current value").
  Design copyWith({
    bool? isFavorite,
    String? customName,
    bool clearCustomName = false,
    String? modelUrl,
    String? sourceImageUrl,
    DateTime? createdAt,
  }) {
    return Design(
      id: id,
      roomType: roomType,
      style: style,
      budget: budget,
      generationStatus: generationStatus,
      generationError: generationError,
      generationRequestedAt: generationRequestedAt,
      generationStartedAt: generationStartedAt,
      generationCompletedAt: generationCompletedAt,
      generationFailedAt: generationFailedAt,
      modelUrl: modelUrl ?? this.modelUrl,
      sourceImageUrl: sourceImageUrl ?? this.sourceImageUrl,
      threeDStatus: threeDStatus,
      threeDSourceImage: threeDSourceImage,
      threeDAttempts: threeDAttempts,
      threeDLastError: threeDLastError,
      threeDRequestedAt: threeDRequestedAt,
      threeDStartedAt: threeDStartedAt,
      threeDCompletedAt: threeDCompletedAt,
      customName: clearCustomName ? null : (customName ?? this.customName),
      createdAt: createdAt ?? this.createdAt,
      furniture: furniture,
      generatedConceptsData: generatedConceptsData,
      thumbnailUrl: thumbnailUrl,
      summary: summary,
      scaleOfChange: scaleOfChange,
      aspectRatio: aspectRatio,
      resolution: resolution,
      analysisResult: analysisResult,
      isFavorite: isFavorite ?? this.isFavorite,
      overallReactionCounts: overallReactionCounts,
      conceptReactionCounts: conceptReactionCounts,
    );
  }

  /// Combined like/dislike counts across every concept, for contexts (e.g.
  /// the home screen's recent-designs cards) that summarize a design as a
  /// whole rather than showing one concept at a time.
  DesignReactionCounts get combinedReactionCounts {
    if (conceptReactionCounts.isEmpty) return overallReactionCounts;
    var likes = 0;
    var dislikes = 0;
    for (final counts in conceptReactionCounts.values) {
      likes += counts.likes;
      dislikes += counts.dislikes;
    }
    return DesignReactionCounts(likes: likes, dislikes: dislikes);
  }

  bool get hasRenderablePreview =>
      ((thumbnailUrl ?? '').trim().isNotEmpty) ||
      _firstGeneratedConceptImage(generatedConceptsData) != null;

  bool get isGenerationProcessing {
    final normalized = generationStatus?.trim().toLowerCase();
    return normalized == 'queued' ||
        normalized == 'processing' ||
        normalized == 'pending' ||
        normalized == 'running' ||
        normalized == 'in_progress';
  }

  bool get hasFailedGeneration {
    final normalized = generationStatus?.trim().toLowerCase();
    return normalized == 'failed' ||
        normalized == 'error' ||
        normalized == 'cancelled';
  }

  static DateTime _parseCreatedAt(dynamic raw) {
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      final secondsRaw = map['seconds'] ?? map['_seconds'] ?? map['sec'];
      final nanosRaw =
          map['nanoseconds'] ?? map['_nanoseconds'] ?? map['nanos'];
      if (secondsRaw is num) {
        final millis =
            (secondsRaw.toInt() * 1000) +
            ((nanosRaw is num ? nanosRaw.toInt() : 0) ~/ 1000000);
        return DateTime.fromMillisecondsSinceEpoch(millis);
      }

      final dateRaw = map[r'$date'] ?? map['date'];
      if (dateRaw != null) {
        return _parseCreatedAt(dateRaw);
      }
    }

    if (raw is Timestamp) {
      return raw.toDate();
    }
    if (raw is DateTime) {
      return raw;
    }
    if (raw is double) {
      raw = raw.toInt();
    }
    if (raw is int) {
      final isMillis = raw > 9999999999;
      return DateTime.fromMillisecondsSinceEpoch(isMillis ? raw : raw * 1000);
    }
    if (raw is String && raw.trim().isNotEmpty) {
      final parsedInt = int.tryParse(raw);
      if (parsedInt != null) {
        final isMillis = parsedInt > 9999999999;
        return DateTime.fromMillisecondsSinceEpoch(
          isMillis ? parsedInt : parsedInt * 1000,
        );
      }
      final parsedDate = DateTime.tryParse(raw);
      if (parsedDate != null) return parsedDate;
    }
    // Unknown/empty timestamp should sort to the end, not appear as newest.
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  static String _formatBudget(dynamic budgetData) {
    if (budgetData is int) {
      return '\$$budgetData';
    }
    if (budgetData is double) {
      return '\$${budgetData.toInt()}';
    }
    if (budgetData is String) {
      final trimmed = budgetData.trim();
      return trimmed.isEmpty ? '\$' : trimmed;
    }
    return '\$';
  }

  static String _resolveBudget({
    required Map<String, dynamic> data,
    Map<String, dynamic>? summaryMap,
    Map<String, dynamic>? metadataMap,
    required List<DesignFurnitureItem> furnitureList,
  }) {
    final selectedParams = metadataMap?['selectedParameters'];
    final selectedParamsMap = selectedParams is Map
        ? Map<String, dynamic>.from(selectedParams)
        : null;

    final rawBudget = _firstNonNull([
      data['budget'],
      data['budgetLabel'],
      data['budget_label'],
      data['selectedBudget'],
      data['selected_budget'],
      data['maxBudget'],
      data['max_budget'],
      data['analyzeMaxBudget'],
      data['analyze_max_budget'],
      summaryMap?['budget'],
      summaryMap?['budgetLabel'],
      summaryMap?['budget_label'],
      metadataMap?['budget'],
      metadataMap?['budgetLabel'],
      metadataMap?['budget_label'],
      metadataMap?['selectedBudget'],
      metadataMap?['selected_budget'],
      selectedParamsMap?['Budget'],
      selectedParamsMap?['budget'],
    ]);

    final formatted = _formatBudget(rawBudget);
    if (formatted != '\$') return formatted;

    final estimated = _estimateBudgetFromFurniture(furnitureList);
    return estimated ?? '\$';
  }

  static String? _estimateBudgetFromFurniture(
    List<DesignFurnitureItem> furnitureList,
  ) {
    var total = 0.0;
    var counted = 0;
    for (final item in furnitureList) {
      final cleaned = item.price.replaceAll(RegExp(r'[^\d.]'), '');
      final value = double.tryParse(cleaned);
      if (value == null) continue;
      total += value;
      counted += 1;
    }

    if (counted == 0) return null;
    return '\$${total.round()}';
  }

  static String? _firstNonEmptyString(List<dynamic> values) {
    for (final value in values) {
      if (value is String && value.trim().isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  static dynamic _firstNonNull(List<dynamic> values) {
    for (final value in values) {
      if (value != null) return value;
    }
    return null;
  }

  static String? _firstGeneratedConceptImage(
    List<Map<String, dynamic>> concepts,
  ) {
    for (final concept in concepts) {
      final image = StorageUrlUtils.normalize(
        _firstNonEmptyString([
          concept['thumbnailUrl'],
          concept['generatedImage'],
          concept['roomImage_resultUrl'],
          concept['image'],
          concept['imageUrl'],
        ]),
      );
      if (image != null) return image;
    }
    return null;
  }

  static bool _looksLikeModelSource(String? value) {
    final normalized = StorageUrlUtils.normalize(value);
    if (normalized == null || normalized.isEmpty) return false;

    if (StorageUrlUtils.isLikelyImageSource(normalized)) {
      return false;
    }

    final lower = normalized.toLowerCase();
    return lower.contains('.spz') ||
        lower.contains('.ply') ||
        lower.contains('.glb') ||
        lower.contains('.gltf') ||
        lower.contains('/spz') ||
        lower.contains('_spz_') ||
        lower.contains('spz_url') ||
        lower.contains('model');
  }

  static int _parseIntOrZero(dynamic raw) {
    if (raw == null) return 0;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  static DateTime? _parseOptionalDate(dynamic raw) {
    if (raw == null) return null;
    final parsed = _parseCreatedAt(raw);
    if (parsed.millisecondsSinceEpoch <= 0) return null;
    return parsed;
  }

  factory Design.fromMap(Map<String, dynamic> data, {String? fallbackId}) {
    final id =
        (data['id'] ?? data['designId'] ?? data['design_id'] ?? fallbackId)
            ?.toString() ??
        '';

    final furnitureList = <DesignFurnitureItem>[];
    final furnitureData = data['furniture'];
    if (furnitureData is List) {
      for (final item in furnitureData) {
        if (item is Map<String, dynamic>) {
          furnitureList.add(DesignFurnitureItem.fromMap(item));
        } else if (item is Map) {
          final cast = Map<String, dynamic>.from(item);
          furnitureList.add(DesignFurnitureItem.fromMap(cast));
        }
      }
    }

    final styleRaw = (data['designStyle'] ?? data['style'] ?? data['design'])
        ?.toString();
    final styleLabel = StorageUrlUtils.titleCaseWords(styleRaw);
    final style = styleLabel.isNotEmpty ? styleLabel : 'Unknown';

    final roomTypeRaw = (data['roomType'] ?? data['room_type'])?.toString();
    final roomTypeLabel = StorageUrlUtils.titleCaseWords(roomTypeRaw);
    final roomType = roomTypeLabel.isNotEmpty ? roomTypeLabel : 'Unknown';

    final rawModelUrl = _firstNonEmptyString([
      data['storageUrl'],
      data['storageURL'],
      data['spzUrl'],
      data['spz_url'],
      data['rgb_spz_gs_path'],
      data['spz_gs_path'],
      data['signedUrl'],
      data['signed_url'],
      data['modelUrl'],
      data['model_url'],
      data['sceneUrl'],
      data['scene_url'],
      data['fileUrl'],
      data['file_url'],
    ]);

    String? modelUrl = StorageUrlUtils.normalize(rawModelUrl);
    if (!_looksLikeModelSource(modelUrl)) {
      final extracted = StorageUrlUtils.extractFromResponse(data);
      if (_looksLikeModelSource(extracted)) {
        modelUrl = extracted;
      } else {
        modelUrl = null;
      }
    }

    final summaryData = data['summary'];
    final summaryMap = summaryData is Map
        ? Map<String, dynamic>.from(summaryData)
        : null;
    final analysisResultData = data['analysisResult'];
    final analysisResultMap = analysisResultData is Map
        ? Map<String, dynamic>.from(analysisResultData)
        : null;
    final metadataData = data['metadata'];
    final metadataMap = metadataData is Map
        ? Map<String, dynamic>.from(metadataData)
        : null;
    final generatedConceptsData = <Map<String, dynamic>>[];
    final rawGeneratedConcepts =
        data['generatedConcepts'] ??
        metadataMap?['generatedConcepts'] ??
        summaryMap?['generatedConcepts'] ??
        analysisResultMap?['generatedConcepts'];
    if (rawGeneratedConcepts is List) {
      for (final item in rawGeneratedConcepts) {
        if (item is Map<String, dynamic>) {
          generatedConceptsData.add(item);
        } else if (item is Map) {
          generatedConceptsData.add(Map<String, dynamic>.from(item));
        }
      }
    }
    final generatedConceptImage = _firstGeneratedConceptImage(
      generatedConceptsData,
    );

    final thumbnailUrl = StorageUrlUtils.normalize(
      (data['thumbnailUrl'] ??
              data['generatedImage'] ??
              data['roomImage_resultUrl'] ??
              generatedConceptImage ??
              data['baseImageUrl'] ??
              data['roomImageUrl'] ??
              summaryMap?['generatedImage'] ??
              summaryMap?['roomImage_resultUrl'] ??
              summaryMap?['thumbnailUrl'] ??
              summaryMap?['image'] ??
              analysisResultMap?['generatedImage'] ??
              analysisResultMap?['roomImage_resultUrl'])
          ?.toString(),
    );

    final createdAtRaw = _firstNonNull([
      data['createdAt'],
      data['created_at'],
      data['createdAtMs'],
      data['created_at_ms'],
      data['createdTimestamp'],
      data['created_timestamp'],
      data['timestamp'],
      data['time'],
      data['date'],
      summaryMap?['createdAt'],
      summaryMap?['created_at'],
      // Fallbacks when only update time exists.
      data['updatedAt'],
      data['updated_at'],
    ]);

    return Design(
      id: id,
      roomType: roomType,
      style: style,
      budget: _resolveBudget(
        data: data,
        summaryMap: summaryMap,
        metadataMap: metadataMap,
        furnitureList: furnitureList,
      ),
      generationStatus: _firstNonEmptyString([
        data['generationStatus'],
        data['generation_status'],
        data['designStatus'],
        data['design_status'],
        summaryMap?['generationStatus'],
        summaryMap?['generation_status'],
      ]),
      generationError: _firstNonEmptyString([
        data['generationError'],
        data['generation_error'],
        data['designError'],
        data['design_error'],
        data['failureReason'],
        data['failure_reason'],
        data['error'],
        summaryMap?['generationError'],
        summaryMap?['generation_error'],
        summaryMap?['error'],
      ]),
      generationRequestedAt: _parseOptionalDate(
        _firstNonNull([
          data['generationRequestedAt'],
          data['generation_requested_at'],
          data['requestedAt'],
          data['requested_at'],
        ]),
      ),
      generationStartedAt: _parseOptionalDate(
        _firstNonNull([
          data['generationStartedAt'],
          data['generation_started_at'],
          data['startedAt'],
          data['started_at'],
        ]),
      ),
      generationCompletedAt: _parseOptionalDate(
        _firstNonNull([
          data['generationCompletedAt'],
          data['generation_completed_at'],
          data['completedAt'],
          data['completed_at'],
        ]),
      ),
      generationFailedAt: _parseOptionalDate(
        _firstNonNull([
          data['generationFailedAt'],
          data['generation_failed_at'],
          data['failedAt'],
          data['failed_at'],
        ]),
      ),
      modelUrl: modelUrl,
      sourceImageUrl: StorageUrlUtils.normalize(
        _firstNonEmptyString([
          data['sourceImageUrl'],
          data['source_image_url'],
          data['roomImageUrl'],
          data['room_image_url'],
          data['originalImageUrl'],
          data['original_image_url'],
          data['roomImage'],
          summaryMap?['sourceImageUrl'],
          summaryMap?['source_image_url'],
          summaryMap?['roomImageUrl'],
          summaryMap?['room_image_url'],
          analysisResultMap?['sourceImageUrl'],
          analysisResultMap?['source_image_url'],
          analysisResultMap?['roomImageUrl'],
          analysisResultMap?['room_image_url'],
        ]),
      ),
      threeDStatus: _firstNonEmptyString([
        data['threeDStatus'],
        data['three_d_status'],
      ]),
      threeDSourceImage: _firstNonEmptyString([
        data['threeDSourceImage'],
        data['three_d_source_image'],
      ]),
      threeDAttempts: _parseIntOrZero(
        _firstNonNull([data['threeDAttempts'], data['three_d_attempts']]),
      ),
      threeDLastError: _firstNonEmptyString([
        data['threeDLastError'],
        data['three_d_last_error'],
      ]),
      threeDRequestedAt: _parseOptionalDate(
        _firstNonNull([
          data['threeDRequestedAt'],
          data['three_d_requested_at'],
        ]),
      ),
      threeDStartedAt: _parseOptionalDate(
        _firstNonNull([data['threeDStartedAt'], data['three_d_started_at']]),
      ),
      threeDCompletedAt: _parseOptionalDate(
        _firstNonNull([
          data['threeDCompletedAt'],
          data['three_d_completed_at'],
        ]),
      ),
      customName: (data['customName'] ?? data['name'] ?? data['title'])
          ?.toString(),
      createdAt: _parseCreatedAt(createdAtRaw),
      furniture: furnitureList,
      generatedConceptsData: generatedConceptsData,
      thumbnailUrl: thumbnailUrl,
      summary: data['summary']?.toString(),
      scaleOfChange: _firstNonEmptyString([
        data['scaleOfChange'],
        data['scale_of_change'],
        metadataMap?['scaleOfChange'],
        metadataMap?['scale_of_change'],
      ]),
      aspectRatio: data['aspectRatio']?.toString(),
      resolution: data['resolution']?.toString(),
      analysisResult: data['analysisResult']?.toString(),
      isFavorite:
          data['isFavorite'] == true ||
          data['is_favorite'] == true ||
          data['favorite'] == true,
      overallReactionCounts: DesignReactionCounts.fromMap(
        _asStringMap(_asStringMap(data['webReactions'])?['overall']),
      ),
      conceptReactionCounts: _parseConceptReactionCounts(data['webReactions']),
    );
  }

  static Map<String, dynamic>? _asStringMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  static Map<int, DesignReactionCounts> _parseConceptReactionCounts(
    dynamic webReactions,
  ) {
    final concepts = _asStringMap(webReactions)?['concepts'];
    if (concepts is! Map) return const {};

    final result = <int, DesignReactionCounts>{};
    concepts.forEach((key, value) {
      final index = int.tryParse(key.toString());
      final counts = _asStringMap(value);
      if (index != null && counts != null) {
        result[index] = DesignReactionCounts.fromMap(counts);
      }
    });
    return result;
  }

  /// Create from Firestore document
  factory Design.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Design.fromMap(data, fallbackId: doc.id);
  }

  /// Convert to Firestore document data
  Map<String, dynamic> toFirestore() {
    return {
      'roomType': roomType,
      'style': style,
      'budget': budget,
      'generationStatus': generationStatus,
      'generationError': generationError,
      if (generationRequestedAt != null)
        'generationRequestedAt': Timestamp.fromDate(generationRequestedAt!),
      if (generationStartedAt != null)
        'generationStartedAt': Timestamp.fromDate(generationStartedAt!),
      if (generationCompletedAt != null)
        'generationCompletedAt': Timestamp.fromDate(generationCompletedAt!),
      if (generationFailedAt != null)
        'generationFailedAt': Timestamp.fromDate(generationFailedAt!),
      'modelUrl': modelUrl,
      'sourceImageUrl': sourceImageUrl,
      'threeDStatus': threeDStatus,
      'threeDSourceImage': threeDSourceImage,
      'threeDAttempts': threeDAttempts,
      'threeDLastError': threeDLastError,
      if (threeDRequestedAt != null)
        'threeDRequestedAt': Timestamp.fromDate(threeDRequestedAt!),
      if (threeDStartedAt != null)
        'threeDStartedAt': Timestamp.fromDate(threeDStartedAt!),
      if (threeDCompletedAt != null)
        'threeDCompletedAt': Timestamp.fromDate(threeDCompletedAt!),
      'customName': customName,
      'createdAt': Timestamp.fromDate(createdAt),
      'furniture': furniture.map((f) => f.toMap()).toList(),
      'generatedConcepts': generatedConceptsData,
      'thumbnailUrl': thumbnailUrl,
      'scaleOfChange': scaleOfChange,
      'isFavorite': isFavorite,
    };
  }
}

/// Simple furniture item for Firestore storage (without icons)
class DesignFurnitureItem {
  final String name;
  final String? shortName;
  final String brand;
  final String price;
  final String category;
  final String? imageUrl;
  final List<String> imageUrls;
  final String? url;
  final String? originalUrl;
  final String? asin;
  final String? instructions;

  const DesignFurnitureItem({
    required this.name,
    this.shortName,
    required this.brand,
    required this.price,
    required this.category,
    this.imageUrl,
    this.imageUrls = const [],
    this.url,
    this.originalUrl,
    this.asin,
    this.instructions,
  });

  static List<String> _extractImageUrls(Map<String, dynamic> map) {
    final urls = <String>[];

    void add(dynamic value) {
      if (value is! String) return;
      final normalized = StorageUrlUtils.normalize(value);
      if (normalized == null || normalized.isEmpty) return;
      if (!StorageUrlUtils.isLikelyImageSource(normalized)) return;
      if (!urls.contains(normalized)) {
        urls.add(normalized);
      }
    }

    void addFromList(dynamic value) {
      if (value is! List) return;
      for (final item in value) {
        if (item is String) {
          add(item);
        } else if (item is Map) {
          add(item['url']);
          add(item['src']);
          add(item['image']);
          add(item['imageUrl']);
        }
      }
    }

    addFromList(map['imageUrls']);
    addFromList(map['images']);
    addFromList(map['pictures']);
    add(map['imageUrl']);
    add(map['image']);
    add(map['image_url']);
    add(map['thumbnail']);
    add(map['src']);

    return urls;
  }

  factory DesignFurnitureItem.fromMap(Map<String, dynamic> map) {
    final imageUrls = _extractImageUrls(map);
    final fallbackImageValue =
        map['imageUrl'] ?? map['image'] ?? map['image_url'] ?? map['thumbnail'];
    final primaryImage = imageUrls.isNotEmpty
        ? imageUrls.first
        : StorageUrlUtils.normalize(fallbackImageValue?.toString());
    final rawPrice =
        map['price'] ??
        map['formattedPrice'] ??
        map['salePrice'] ??
        map['originalPrice'] ??
        map['productPrice'] ??
        map['amount'] ??
        map['cost'];

    return DesignFurnitureItem(
      name: map['name'] as String? ?? '',
      shortName: (map['shortName'] ?? map['short_name'])?.toString(),
      brand:
          (map['brand'] ?? map['retailer'] ?? map['merchant'] ?? map['store'])
              ?.toString() ??
          '',
      price: rawPrice?.toString() ?? '',
      category: (map['category'] ?? map['furnitureType'])?.toString() ?? '',
      imageUrl: StorageUrlUtils.isLikelyImageSource(primaryImage)
          ? primaryImage
          : null,
      imageUrls: imageUrls,
      url:
          (map['url'] ??
                  map['productUrl'] ??
                  map['product_url'] ??
                  map['originalUrl'] ??
                  map['link'])
              ?.toString(),
      originalUrl: (map['originalUrl'] ?? map['original_url'])?.toString(),
      asin: map['asin']?.toString(),
      instructions: map['instructions']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'shortName': shortName,
      'brand': brand,
      'price': price,
      'category': category,
      'imageUrl': imageUrl,
      'imageUrls': imageUrls,
      'url': url,
      'originalUrl': originalUrl,
      'asin': asin,
      'instructions': instructions,
    };
  }
}

/// Like/dislike counts contributed by viewers of a design's public web share
/// page (see `webReactions` on the Firestore design doc, written by
/// interra_backend's `submitDesignReaction`).
class DesignReactionCounts {
  final int likes;
  final int dislikes;

  const DesignReactionCounts({this.likes = 0, this.dislikes = 0});

  factory DesignReactionCounts.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const DesignReactionCounts();
    return DesignReactionCounts(
      likes: _toInt(map['like']),
      dislikes: _toInt(map['dislike']),
    );
  }

  static int _toInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return 0;
  }

  bool get hasReactions => likes > 0 || dislikes > 0;
}
