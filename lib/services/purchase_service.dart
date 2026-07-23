import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../core/config/api_config.dart';
import '../data/pricing_data.dart';
import 'authenticated_api_client.dart';
import 'auth_service.dart';
import 'subscription_service.dart';
import 'usage_service.dart';

enum PurchaseFlowState {
  idle,
  loading,
  purchasing,
  restoring,
  pending,
  purchased,
  unavailable,
  error,
}

class PurchaseService extends ChangeNotifier {
  PurchaseService._();

  static final PurchaseService instance = PurchaseService._();
  static const Set<String> productIds = {
    'ateno_pro_annual',
    'ateno_pro_monthly',
  };

  final InAppPurchase _iap = InAppPurchase.instance;
  final Map<String, ProductDetails> _productsById = {};

  StreamSubscription<List<PurchaseDetails>>? _subscription;
  PurchaseFlowState _state = PurchaseFlowState.idle;
  String? _message;
  bool _available = false;
  bool _started = false;
  Timer? _restoreTimeoutTimer;
  static const Duration _restoreTimeout = Duration(seconds: 8);

  PurchaseFlowState get state => _state;
  String? get message => _message;
  bool get isAvailable => _available;
  bool get isBusy =>
      _state == PurchaseFlowState.loading ||
      _state == PurchaseFlowState.purchasing ||
      _state == PurchaseFlowState.restoring ||
      _state == PurchaseFlowState.pending;
  List<ProductDetails> get products => List.unmodifiable(_productsById.values);

  ProductDetails? productForPlan(PricingPlan plan) {
    return _productsById[plan.productId];
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _subscription = _iap.purchaseStream.listen(
      _handlePurchaseUpdates,
      onError: (Object error) {
        _setState(PurchaseFlowState.error, error.toString());
      },
    );
    await loadProducts();
  }

  Future<void> loadProducts() async {
    _setState(PurchaseFlowState.loading, null);
    _available = await _iap.isAvailable();
    if (!_available) {
      _setState(
        PurchaseFlowState.unavailable,
        'Purchases are not available on this device.',
      );
      return;
    }

    final response = await _iap.queryProductDetails(productIds);
    _productsById
      ..clear()
      ..addEntries(response.productDetails.map((p) => MapEntry(p.id, p)));

    if (response.error != null) {
      _setState(PurchaseFlowState.error, response.error!.message);
      return;
    }

    if (_productsById.isEmpty) {
      _setState(
        PurchaseFlowState.unavailable,
        'Ateno Pro plans are not configured in the store yet.',
      );
      return;
    }

    _setState(PurchaseFlowState.idle, null);
  }

  Future<void> buy(PricingPlan plan) async {
    await AuthService.ensureGuestAuthSession();
    await start();
    final product = _productsById[plan.productId];
    if (product == null) {
      _setState(
        PurchaseFlowState.error,
        'This Ateno Pro plan is not available in the store yet.',
      );
      return;
    }

    _setState(PurchaseFlowState.purchasing, null);
    final param = PurchaseParam(productDetails: product);
    final started = await _iap.buyNonConsumable(purchaseParam: param);
    if (!started) {
      _setState(PurchaseFlowState.error, 'The purchase could not be started.');
    }
  }

  Future<void> restore() async {
    await AuthService.ensureGuestAuthSession();
    await start();
    _setState(PurchaseFlowState.restoring, null);

    // The purchase stream stays silent when there's nothing to restore, so
    // without a timeout the UI would spin forever. If no purchase update
    // arrives in time, tell the user there was nothing found.
    _restoreTimeoutTimer?.cancel();
    _restoreTimeoutTimer = Timer(_restoreTimeout, () {
      if (_state == PurchaseFlowState.restoring) {
        _setState(
          PurchaseFlowState.idle,
          'No previous purchases found to restore.',
        );
      }
    });

    await _iap.restorePurchases();
  }

  Future<void> _handlePurchaseUpdates(
    List<PurchaseDetails> purchaseDetailsList,
  ) async {
    if (purchaseDetailsList.isNotEmpty) {
      _restoreTimeoutTimer?.cancel();
    }

    for (final purchase in purchaseDetailsList) {
      if (purchase.status == PurchaseStatus.pending) {
        _setState(PurchaseFlowState.pending, 'Waiting for store approval.');
        continue;
      }

      // Only acknowledge the purchase with the store once we're confident
      // it's been handled. If recording it with our backend fails, leave it
      // unfinished so the store redelivers it next launch/restore instead of
      // silently losing the entitlement on what may be a transient failure.
      var shouldCompletePurchase = true;

      if (purchase.status == PurchaseStatus.error) {
        _setState(
          PurchaseFlowState.error,
          purchase.error?.message ?? 'The purchase failed.',
        );
      } else if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        try {
          await _recordPurchase(purchase);
          UsageService.clearCache();
          SubscriptionService.clearCache();
          _setState(PurchaseFlowState.purchased, null);
        } catch (error) {
          shouldCompletePurchase = false;
          _setState(PurchaseFlowState.error, error.toString());
        }
      } else if (purchase.status == PurchaseStatus.canceled) {
        _setState(PurchaseFlowState.idle, null);
      }

      if (shouldCompletePurchase && purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
  }

  Future<void> _recordPurchase(PurchaseDetails purchase) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sign in before purchasing Ateno Pro.');
    }

    final response = await AuthenticatedApiClient.post(
      Uri.parse(ApiConfig.endpoint('/payments/verify')),
      user: user,
      body: jsonEncode({
        'productId': purchase.productID,
        'purchaseId': purchase.purchaseID,
        'status': purchase.status.name,
        'transactionDate': purchase.transactionDate,
        'verificationData': {
          'source': purchase.verificationData.source,
          'localVerificationData':
              purchase.verificationData.localVerificationData,
          'serverVerificationData':
              purchase.verificationData.serverVerificationData,
        },
      }),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Payment verification failed (${response.statusCode}).');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is Map && decoded['success'] == false) {
      throw Exception(
        decoded['error']?.toString() ?? 'Payment verification failed.',
      );
    }
  }

  void _setState(PurchaseFlowState state, String? message) {
    _state = state;
    _message = message;
    notifyListeners();
  }

  Future<void> disposeService() async {
    _restoreTimeoutTimer?.cancel();
    _restoreTimeoutTimer = null;
    await _subscription?.cancel();
    _subscription = null;
    _started = false;
  }
}
