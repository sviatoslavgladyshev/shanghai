import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/platform/platform_api.dart';

enum AppleWalletAddResult {
  addedOrDismissed,
  alreadyAdded,
  cancelled,
  unsupported,
  notConfigured,
  networkError,
  expiredOrInvalid,
  previewSkipped,
  unknown,
}

class WalletPassOutcome {
  final String message;
  final AppleWalletAddResult result;

  const WalletPassOutcome({required this.message, required this.result});

  /// True when Wallet already contains this pass.
  bool get isConfirmedInWallet => result == AppleWalletAddResult.alreadyAdded;
}

class WalletPassService {
  WalletPassService._();
  static final instance = WalletPassService._();
  final _api = PlatformApi();
  static const _appleWallet = MethodChannel('com.ateno/apple_wallet');

  static bool get isAppleWalletPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Android uses Google Wallet (no Apple Wallet).
  static bool get isGoogleWalletPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// True when any native wallet UI should be offered on this device.
  static bool get isWalletPlatform =>
      isAppleWalletPlatform || isGoogleWalletPlatform;

  /// Google Wallet API remains gated until issuer credentials are configured
  /// on the backend (`googleAvailable` from status). The Android UI still shows
  /// the Google Wallet control so users can attempt add / see a clear status.
  static bool get isGoogleWalletEnabled => isGoogleWalletPlatform;

  Future<Map<String, dynamic>> bookingStatus(String bookingId) async {
    final data = await _api.get('/wallet/bookings/$bookingId');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> couponStatus(String couponId) async {
    final data = await _api.get('/wallet/coupons/$couponId');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<WalletPassOutcome> addBookingToAppleWallet(String bookingId) async {
    return _outcomeFor(
      await _addApplePass(
        statusLoader: () => bookingStatus(bookingId),
        downloadPath: '/wallet/bookings/$bookingId/apple.pkpass',
        fileName: 'ateno-booking-$bookingId.pkpass',
      ),
      kind: 'бронирование',
    );
  }

  Future<WalletPassOutcome> addCouponToAppleWallet(String couponId) async {
    return _outcomeFor(
      await _addApplePass(
        statusLoader: () => couponStatus(couponId),
        downloadPath: '/wallet/coupons/$couponId/apple.pkpass',
        fileName: 'ateno-coupon-$couponId.pkpass',
      ),
      kind: 'купон',
    );
  }

  Future<WalletPassOutcome> addBookingToGoogleWallet(String bookingId) async {
    return _outcomeForGoogle(
      await _addGooglePass(googlePath: '/wallet/bookings/$bookingId/google'),
      kind: 'бронирование',
    );
  }

  Future<WalletPassOutcome> addCouponToGoogleWallet(String couponId) async {
    return _outcomeForGoogle(
      await _addGooglePass(googlePath: '/wallet/coupons/$couponId/google'),
      kind: 'купон',
    );
  }

  Future<({AppleWalletAddResult result, String? detail})> _addGooglePass({
    required String googlePath,
  }) async {
    if (!isGoogleWalletPlatform) {
      return (
        result: AppleWalletAddResult.unsupported,
        detail: 'Google Wallet доступен на Android.',
      );
    }
    try {
      final statusPath = googlePath.replaceFirst(RegExp(r'/google$'), '');
      final status = await _api.get(statusPath);
      final map = Map<String, dynamic>.from(status as Map);
      if (map['googleAvailable'] != true) {
        return (result: AppleWalletAddResult.notConfigured, detail: null);
      }
      final data = await _api.get(googlePath);
      final saveUrl = (data is Map ? data['saveUrl'] : null)?.toString();
      if (saveUrl == null || saveUrl.isEmpty) {
        return (
          result: AppleWalletAddResult.expiredOrInvalid,
          detail: 'Пустая ссылка Google Wallet.',
        );
      }
      final launched = await launchUrl(
        Uri.parse(saveUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        return (
          result: AppleWalletAddResult.unknown,
          detail: 'Не удалось открыть Google Wallet.',
        );
      }
      return (result: AppleWalletAddResult.addedOrDismissed, detail: null);
    } on PlatformApiException catch (error) {
      if (error.code == 'GOOGLE_WALLET_NOT_CONFIGURED') {
        return (
          result: AppleWalletAddResult.notConfigured,
          detail: error.message,
        );
      }
      if (error.status >= 500) {
        return (
          result: AppleWalletAddResult.networkError,
          detail: error.message,
        );
      }
      return (result: AppleWalletAddResult.unknown, detail: error.message);
    } catch (error) {
      return (result: AppleWalletAddResult.unknown, detail: '$error');
    }
  }

  WalletPassOutcome _outcomeForGoogle(
    ({AppleWalletAddResult result, String? detail}) value, {
    required String kind,
  }) {
    switch (value.result) {
      case AppleWalletAddResult.addedOrDismissed:
        return WalletPassOutcome(
          message: 'Открыт Google Wallet для $kind.',
          result: value.result,
        );
      case AppleWalletAddResult.alreadyAdded:
        return WalletPassOutcome(
          message: 'Уже в Google Wallet.',
          result: value.result,
        );
      case AppleWalletAddResult.notConfigured:
        return WalletPassOutcome(
          message:
              value.detail ??
              'Google Wallet ещё не настроен на сервере (нужны credentials).',
          result: value.result,
        );
      case AppleWalletAddResult.unsupported:
        return WalletPassOutcome(
          message: value.detail ?? 'Google Wallet недоступен на этом устройстве.',
          result: value.result,
        );
      case AppleWalletAddResult.networkError:
        return WalletPassOutcome(
          message: value.detail ?? 'Сеть недоступна. Попробуйте позже.',
          result: value.result,
        );
      case AppleWalletAddResult.expiredOrInvalid:
      case AppleWalletAddResult.cancelled:
      case AppleWalletAddResult.previewSkipped:
      case AppleWalletAddResult.unknown:
        return WalletPassOutcome(
          message: value.detail ?? 'Не удалось добавить в Google Wallet.',
          result: value.result,
        );
    }
  }

  Future<({AppleWalletAddResult result, String? detail})> _addApplePass({
    required Future<Map<String, dynamic>> Function() statusLoader,
    required String downloadPath,
    required String fileName,
  }) async {
    if (!isAppleWalletPlatform) {
      return (
        result: AppleWalletAddResult.unsupported,
        detail: 'Apple Wallet доступен только на iPhone.',
      );
    }

    try {
      final status = await statusLoader();
      if (status['appleConfigured'] != true) {
        return (result: AppleWalletAddResult.notConfigured, detail: null);
      }

      final supported =
          await _appleWallet.invokeMethod<bool>('isSupported') ?? false;
      if (!supported) {
        return (
          result: AppleWalletAddResult.unsupported,
          detail:
              'Симулятор и некоторые устройства не умеют добавлять карты. Нужен физический iPhone.',
        );
      }

      final bytes = await _api.getBytes(downloadPath);
      if (bytes.isEmpty) {
        return (
          result: AppleWalletAddResult.expiredOrInvalid,
          detail: 'Пустой .pkpass файл.',
        );
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);

      final native = await _appleWallet.invokeMethod<String>(
        'addPass',
        Uint8List.fromList(bytes),
      );
      if (native == 'already_added') {
        return (result: AppleWalletAddResult.alreadyAdded, detail: null);
      }
      return (result: AppleWalletAddResult.addedOrDismissed, detail: null);
    } on PlatformApiException catch (error) {
      switch (error.code) {
        case 'APPLE_WALLET_NOT_CONFIGURED':
          return (
            result: AppleWalletAddResult.notConfigured,
            detail: error.message,
          );
        case 'BOOKING_NOT_FOUND':
        case 'COUPON_NOT_FOUND':
          return (
            result: AppleWalletAddResult.expiredOrInvalid,
            detail: error.message,
          );
        default:
          if (error.status >= 500) {
            return (
              result: AppleWalletAddResult.networkError,
              detail: error.message,
            );
          }
          if (error.status == 404) {
            return (
              result: AppleWalletAddResult.expiredOrInvalid,
              detail: error.message,
            );
          }
          return (result: AppleWalletAddResult.unknown, detail: error.message);
      }
    } on MissingPluginException catch (error) {
      debugPrint('Apple Wallet MissingPluginException: $error');
      return (
        result: AppleWalletAddResult.unknown,
        detail:
            'Нативный канал Apple Wallet не зарегистрирован. Сделайте полный rebuild приложения.',
      );
    } on PlatformException catch (error) {
      debugPrint(
        'Apple Wallet PlatformException: ${error.code} ${error.message}',
      );
      switch (error.code) {
        case 'unsupported':
          return (
            result: AppleWalletAddResult.unsupported,
            detail: error.message,
          );
        case 'invalid_pass':
          return (
            result: AppleWalletAddResult.expiredOrInvalid,
            detail: error.message,
          );
        default:
          return (
            result: AppleWalletAddResult.unknown,
            detail: error.message ?? error.code,
          );
      }
    } on SocketException catch (error) {
      return (result: AppleWalletAddResult.networkError, detail: '$error');
    } catch (error, stack) {
      debugPrint('Apple Wallet unexpected: $error\n$stack');
      return (result: AppleWalletAddResult.unknown, detail: '$error');
    }
  }

  WalletPassOutcome _outcomeFor(
    ({AppleWalletAddResult result, String? detail}) value, {
    required String kind,
  }) {
    final base = _messageFor(value.result, kind: kind);
    final detail = value.detail?.trim();
    if (detail == null || detail.isEmpty) {
      return WalletPassOutcome(message: base, result: value.result);
    }
    // Keep base message for known cases; append detail when it adds signal.
    if (value.result == AppleWalletAddResult.unsupported ||
        value.result == AppleWalletAddResult.unknown ||
        value.result == AppleWalletAddResult.expiredOrInvalid) {
      return WalletPassOutcome(message: '$base\n$detail', result: value.result);
    }
    return WalletPassOutcome(message: base, result: value.result);
  }

  String _messageFor(AppleWalletAddResult result, {required String kind}) {
    switch (result) {
      case AppleWalletAddResult.addedOrDismissed:
        return 'Готово. Если вы подтвердили добавление, $kind появится в Apple Wallet.';
      case AppleWalletAddResult.alreadyAdded:
        return 'Этот $kind уже есть в Apple Wallet.';
      case AppleWalletAddResult.cancelled:
        return 'Добавление в Apple Wallet отменено.';
      case AppleWalletAddResult.unsupported:
        return 'Apple Wallet недоступен на этом устройстве.';
      case AppleWalletAddResult.notConfigured:
        return 'Apple Wallet ещё не настроен на сервере.';
      case AppleWalletAddResult.networkError:
        return 'Не удалось скачать карту — проверьте сеть и попробуйте снова.';
      case AppleWalletAddResult.expiredOrInvalid:
        return 'Карта недоступна (истекла, удалена или недействительна).';
      case AppleWalletAddResult.previewSkipped:
        return 'Preview mode: Apple Wallet is skipped — no real pass is created.';
      case AppleWalletAddResult.unknown:
        return 'Не удалось добавить в Apple Wallet.';
    }
  }
}
