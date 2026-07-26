import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../data/platform/platform_api.dart';

enum AppleWalletAddResult {
  addedOrDismissed,
  alreadyAdded,
  cancelled,
  unsupported,
  notConfigured,
  networkError,
  expiredOrInvalid,
  unknown,
}

class WalletPassService {
  WalletPassService._();
  static final instance = WalletPassService._();
  final _api = PlatformApi();
  static const _appleWallet = MethodChannel('com.ateno/apple_wallet');

  static bool get isAppleWalletPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Google Wallet UI/API remain disabled until credentials are provided.
  static bool get isGoogleWalletEnabled => false;

  Future<Map<String, dynamic>> bookingStatus(String bookingId) async {
    final data = await _api.get('/wallet/bookings/$bookingId');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> couponStatus(String couponId) async {
    final data = await _api.get('/wallet/coupons/$couponId');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<String> addBookingToAppleWallet(String bookingId) async {
    final result = await _addApplePass(
      statusLoader: () => bookingStatus(bookingId),
      downloadPath: '/wallet/bookings/$bookingId/apple.pkpass',
      fileName: 'ateno-booking-$bookingId.pkpass',
    );
    return _messageFor(result, kind: 'бронирование');
  }

  Future<String> addCouponToAppleWallet(String couponId) async {
    final result = await _addApplePass(
      statusLoader: () => couponStatus(couponId),
      downloadPath: '/wallet/coupons/$couponId/apple.pkpass',
      fileName: 'ateno-coupon-$couponId.pkpass',
    );
    return _messageFor(result, kind: 'купон');
  }

  Future<String> addBookingToGoogleWallet(String bookingId) async {
    return 'Google Wallet пока отключён — credentials ещё не подключены.';
  }

  Future<String> addCouponToGoogleWallet(String couponId) async {
    return 'Google Wallet пока отключён — credentials ещё не подключены.';
  }

  Future<AppleWalletAddResult> _addApplePass({
    required Future<Map<String, dynamic>> Function() statusLoader,
    required String downloadPath,
    required String fileName,
  }) async {
    if (!isAppleWalletPlatform) {
      return AppleWalletAddResult.unsupported;
    }

    try {
      final status = await statusLoader();
      if (status['appleConfigured'] != true) {
        return AppleWalletAddResult.notConfigured;
      }

      final supported =
          await _appleWallet.invokeMethod<bool>('isSupported') ?? false;
      if (!supported) {
        return AppleWalletAddResult.unsupported;
      }

      final bytes = await _api.getBytes(downloadPath);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);

      final native = await _appleWallet.invokeMethod<String>(
        'addPass',
        Uint8List.fromList(bytes),
      );
      if (native == 'already_added') {
        return AppleWalletAddResult.alreadyAdded;
      }
      return AppleWalletAddResult.addedOrDismissed;
    } on PlatformApiException catch (error) {
      switch (error.code) {
        case 'APPLE_WALLET_NOT_CONFIGURED':
          return AppleWalletAddResult.notConfigured;
        case 'BOOKING_NOT_FOUND':
        case 'COUPON_NOT_FOUND':
          return AppleWalletAddResult.expiredOrInvalid;
        default:
          if (error.status >= 500) return AppleWalletAddResult.networkError;
          if (error.status == 404) return AppleWalletAddResult.expiredOrInvalid;
          return AppleWalletAddResult.unknown;
      }
    } on PlatformException catch (error) {
      switch (error.code) {
        case 'unsupported':
          return AppleWalletAddResult.unsupported;
        case 'invalid_pass':
          return AppleWalletAddResult.expiredOrInvalid;
        default:
          return AppleWalletAddResult.unknown;
      }
    } on SocketException {
      return AppleWalletAddResult.networkError;
    } catch (_) {
      return AppleWalletAddResult.unknown;
    }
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
      case AppleWalletAddResult.unknown:
        return 'Не удалось добавить в Apple Wallet.';
    }
  }
}
