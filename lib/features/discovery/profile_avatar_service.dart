import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../core/auth/cognito_auth_service.dart';
import '../../data/platform/platform_api.dart';

/// Shared avatar upload/preview state for Profile + Account screens.
class AvatarSessionState {
  final Uint8List? previewBytes;
  final bool uploading;
  final String? errorMessage;

  const AvatarSessionState({
    this.previewBytes,
    this.uploading = false,
    this.errorMessage,
  });

  static const idle = AvatarSessionState();

  AvatarSessionState copyWith({
    Uint8List? previewBytes,
    bool clearPreview = false,
    bool? uploading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AvatarSessionState(
      previewBytes: clearPreview ? null : (previewBytes ?? this.previewBytes),
      uploading: uploading ?? this.uploading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Picks, processes, and uploads a profile avatar to the platform API.
///
/// Crop limitation: without an interactive crop dependency, images are
/// center-cropped to a square and resized to 512×512 before upload. A
/// circular preview confirms the result before the user saves.
class ProfileAvatarService {
  ProfileAvatarService._();
  static final instance = ProfileAvatarService._();

  static const targetSize = 512;
  static const jpegQuality = 85;
  static const maxUploadBytes = 5 * 1024 * 1024;

  final _api = PlatformApi();
  final _picker = ImagePicker();
  final ValueNotifier<AvatarSessionState> session = ValueNotifier(
    AvatarSessionState.idle,
  );

  Future<XFile?> pickImage(ImageSource source) {
    return _picker.pickImage(
      source: source,
      // Keep source reasonably sized; final encode happens in [processForAvatar].
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 95,
      requestFullMetadata: true,
    );
  }

  /// Decodes, orients, center-crops to square, and encodes JPEG at [targetSize].
  Uint8List processForAvatar(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw const PlatformApiException(
        'IMAGE_DECODE_FAILED',
        'Не удалось прочитать изображение.',
        400,
      );
    }

    var oriented = img.bakeOrientation(decoded);
    final side = math.min(oriented.width, oriented.height);
    if (side <= 0) {
      throw const PlatformApiException(
        'IMAGE_INVALID',
        'Изображение слишком маленькое.',
        400,
      );
    }
    final x = (oriented.width - side) ~/ 2;
    final y = (oriented.height - side) ~/ 2;
    final cropped = img.copyCrop(
      oriented,
      x: x,
      y: y,
      width: side,
      height: side,
    );
    final resized = img.copyResize(
      cropped,
      width: targetSize,
      height: targetSize,
      interpolation: img.Interpolation.average,
    );
    final encoded = Uint8List.fromList(
      img.encodeJpg(resized, quality: jpegQuality),
    );
    if (encoded.lengthInBytes > maxUploadBytes) {
      throw const PlatformApiException(
        'IMAGE_TOO_LARGE',
        'Фото слишком большое. Выберите другое изображение.',
        413,
      );
    }
    return encoded;
  }

  Future<String> uploadProcessed(Uint8List jpegBytes) async {
    session.value = session.value.copyWith(
      previewBytes: jpegBytes,
      uploading: true,
      clearError: true,
    );

    try {
      const mimeType = 'image/jpeg';
      final previous = CognitoAuthService.instance.cachedUserProfile.value;

      final presign = await _api.post(
        '/me/avatar/presign',
        body: {'contentType': mimeType, 'sizeBytes': jpegBytes.length},
      );
      final uploadUrl = presign['uploadUrl']?.toString();
      final key = presign['key']?.toString();
      if (uploadUrl == null ||
          uploadUrl.isEmpty ||
          key == null ||
          key.isEmpty) {
        throw const PlatformApiException(
          'INVALID_PRESIGN',
          'Не удалось подготовить загрузку фото.',
          500,
        );
      }

      final put = await http.put(
        Uri.parse(uploadUrl),
        headers: {'content-type': mimeType},
        body: jpegBytes,
      );
      if (put.statusCode >= 300) {
        throw const PlatformApiException(
          'UPLOAD_FAILED',
          'Не удалось загрузить фото. Попробуйте ещё раз.',
          502,
        );
      }

      final completed = await _api.put(
        '/me/avatar',
        body: {'key': key, 'contentType': mimeType},
      );
      final avatarUrl =
          completed['avatarUrl']?.toString() ??
          completed['picture']?.toString();
      if (avatarUrl == null || avatarUrl.isEmpty) {
        throw const PlatformApiException(
          'INVALID_AVATAR',
          'Не удалось сохранить фото профиля.',
          500,
        );
      }

      final busted = withCacheBust(avatarUrl);
      await CognitoAuthService.instance.updateCachedPicture(busted);
      session.value = AvatarSessionState.idle;
      // Keep previous reference for logging only.
      assert(() {
        debugPrint(
          '[Avatar] uploaded ok; previous=${previous?.picture != null}',
        );
        return true;
      }());
      return busted;
    } catch (e) {
      session.value = session.value.copyWith(
        uploading: false,
        errorMessage: _friendlyError(e),
      );
      rethrow;
    }
  }

  Future<void> remove() async {
    session.value = session.value.copyWith(uploading: true, clearError: true);
    try {
      await _api.delete('/me/avatar');
      await CognitoAuthService.instance.updateCachedPicture(null);
      session.value = AvatarSessionState.idle;
    } catch (e) {
      session.value = session.value.copyWith(
        uploading: false,
        errorMessage: _friendlyError(e),
      );
      rethrow;
    }
  }

  void clearPreview() {
    session.value = AvatarSessionState.idle;
  }

  void restoreAfterFailedUpload() {
    session.value = AvatarSessionState.idle;
  }

  /// Adds/replaces a cache-busting query param so Image.network refreshes.
  static String withCacheBust(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return url;
    final params = Map<String, String>.from(uri.queryParameters);
    params['v'] = DateTime.now().millisecondsSinceEpoch.toString();
    return uri.replace(queryParameters: params).toString();
  }

  static String _friendlyError(Object error) {
    if (error is PlatformApiException) return error.message;
    return 'Не удалось обновить фото профиля. Попробуйте ещё раз.';
  }
}
