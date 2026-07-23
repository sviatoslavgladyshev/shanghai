/// Utilities for normalizing Firebase Storage / GCS URLs.
///
/// Shared by [Design.fromFirestore], [RoomService] response parsing,
/// and the scan-flow screen.
class StorageUrlUtils {
  StorageUrlUtils._();

  static final RegExp _imageExtPattern = RegExp(
    r'\.(png|jpe?g|webp|gif|bmp|heic|heif|avif)(\?|#|$)',
    caseSensitive: false,
  );

  /// Converts `gs://` URLs to public HTTPS URLs and trims whitespace.
  /// Returns `null` for empty or null input.
  static String? normalize(String? value) {
    if (value == null) return null;
    final cleaned = value.trim().replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) return null;
    final lower = cleaned.toLowerCase();
    if (lower == 'null' ||
        lower == 'undefined' ||
        lower == 'none' ||
        lower == 'n/a') {
      return null;
    }

    if (cleaned.startsWith('gs://')) {
      final withoutScheme = cleaned.substring('gs://'.length);
      final slashIdx = withoutScheme.indexOf('/');
      if (slashIdx > 0) {
        final bucket = withoutScheme.substring(0, slashIdx);
        final objectPath = withoutScheme.substring(slashIdx + 1);
        return 'https://storage.googleapis.com/$bucket/${Uri.encodeFull(objectPath)}';
      }
    }

    return cleaned;
  }

  /// True when [value] appears to be a usable image source.
  ///
  /// This filters product-page links (for example Amazon `/dp/...`) that should
  /// never be passed to image providers/precache calls.
  static bool isLikelyImageSource(String? value) {
    final normalized = normalize(value);
    if (normalized == null || normalized.isEmpty) return false;

    if (normalized.startsWith('data:image/')) return true;
    if (normalized.startsWith('gs://')) return true;
    if (!normalized.startsWith('http://') &&
        !normalized.startsWith('https://')) {
      return false;
    }

    final uri = Uri.tryParse(normalized);
    if (uri == null) return false;

    final host = uri.host.toLowerCase();
    final decoded = Uri.decodeFull(normalized).toLowerCase();
    final path = uri.path.toLowerCase();

    // Common product pages that are not image assets.
    if (host.contains('amazon.')) {
      if (path.contains('/dp/') || path.contains('/gp/product/')) {
        return false;
      }
    }

    if (_imageExtPattern.hasMatch(decoded)) return true;

    final query = uri.query.toLowerCase();
    if (query.contains('format=jpg') ||
        query.contains('format=jpeg') ||
        query.contains('format=png') ||
        query.contains('format=webp') ||
        query.contains('fm=jpg') ||
        query.contains('fm=jpeg') ||
        query.contains('fm=png') ||
        query.contains('fm=webp')) {
      return true;
    }

    return false;
  }

  /// Capitalizes each word while preserving whitespace between words.
  static String titleCaseWords(String? value) {
    if (value == null) return '';
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';

    final words = trimmed.split(RegExp(r'\s+'));
    final transformed = words.map((word) {
      if (word.isEmpty) return word;
      if (word.length == 1) return word.toUpperCase();
      return '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}';
    });
    return transformed.join(' ');
  }

  /// Recursively searches a JSON response for a storage URL using common key
  /// names. Mirrors the backend's `extractStorageUrl` helper.
  static String? extractFromResponse(dynamic result) {
    if (result == null) return null;

    if (result is List) {
      for (final item in result) {
        final value = extractFromResponse(item);
        if (value != null) return value;
      }
      return null;
    }

    if (result is! Map) return null;

    // Direct key names, preferring explicit storage keys first.
    const directKeys = [
      'storageUrl',
      'storageURL',
      'signed_url',
      'signedUrl',
      'rgb_spz_gs_path',
      'spz_gs_path',
      'spz_url',
      'spzUrl',
      'rgb_glb_gs_path',
      'firebase_gs_path',
      'scene_url',
      'sceneUrl',
      'storageLink',
      'firebaseStorageUrl',
      'downloadUrl',
      'fileUrl',
      'modelUrl',
      'gcsUrl',
      'url',
    ];

    for (final key in directKeys) {
      final value = result[key];
      if (value is String) {
        final normalized = normalize(value);
        if (normalized != null && normalized.isNotEmpty) {
          return normalized;
        }
      }
    }

    // Nested containers.
    const nestedKeys = [
      'scene',
      'data',
      'result',
      'output',
      'payload',
      'images',
      'media_asset',
      'mediaAsset',
      'upload_info',
      'uploadInfo',
    ];
    for (final key in nestedKeys) {
      final nested = extractFromResponse(result[key]);
      if (nested != null) return nested;
    }

    return null;
  }
}
