import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/config/api_config.dart';
import 'authenticated_api_client.dart';
import 'auth_service.dart';

enum SubscriptionManagementAction {
  manage,
  cancelSubscription,
  cancelTrial;

  String get apiValue {
    switch (this) {
      case SubscriptionManagementAction.manage:
        return 'manage';
      case SubscriptionManagementAction.cancelSubscription:
        return 'cancel_subscription';
      case SubscriptionManagementAction.cancelTrial:
        return 'cancel_trial';
    }
  }
}

class SubscriptionSummary {
  final bool isSubscribed;
  final bool isTrial;
  final String status;
  final String? plan;
  final String planLabel;
  final String statusLabel;
  final String detail;
  final String provider;
  final String providerLabel;
  final String? manageUrl;
  final String manageTitle;
  final String manageMessage;
  final bool canManage;
  final bool canCancelSubscription;
  final bool canCancelTrial;
  final DateTime? expiresAt;

  const SubscriptionSummary({
    required this.isSubscribed,
    required this.isTrial,
    required this.status,
    required this.plan,
    required this.planLabel,
    required this.statusLabel,
    required this.detail,
    required this.provider,
    required this.providerLabel,
    required this.manageUrl,
    required this.manageTitle,
    required this.manageMessage,
    required this.canManage,
    required this.canCancelSubscription,
    required this.canCancelTrial,
    required this.expiresAt,
  });

  bool get isFree => !isSubscribed;

  factory SubscriptionSummary.fromJson(Map<String, dynamic> json) {
    return SubscriptionSummary(
      isSubscribed: json['isSubscribed'] == true,
      isTrial: json['isTrial'] == true,
      status: json['status']?.toString() ?? 'none',
      plan: json['plan']?.toString(),
      planLabel: json['planLabel']?.toString() ?? 'Free',
      statusLabel: json['statusLabel']?.toString() ?? 'Free',
      detail: json['detail']?.toString() ?? '',
      provider: json['provider']?.toString() ?? 'store',
      providerLabel: json['providerLabel']?.toString() ?? 'Store',
      manageUrl: json['manageUrl']?.toString(),
      manageTitle: json['manageTitle']?.toString() ?? 'Manage subscription',
      manageMessage:
          json['manageMessage']?.toString() ??
          'Manage billing in your store settings.',
      canManage: json['canManage'] == true,
      canCancelSubscription: json['canCancelSubscription'] == true,
      canCancelTrial: json['canCancelTrial'] == true,
      expiresAt: _parseDate(json['expiresAt']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value);
  }
}

class SubscriptionManagementResult {
  final SubscriptionSummary subscription;
  final SubscriptionManagementAction action;
  final String title;
  final String subtitle;
  final String? url;

  const SubscriptionManagementResult({
    required this.subscription,
    required this.action,
    required this.title,
    required this.subtitle,
    required this.url,
  });

  factory SubscriptionManagementResult.fromJson(
    Map<String, dynamic> json, {
    required SubscriptionManagementAction action,
  }) {
    final subscriptionRaw = json['subscription'];
    final managementRaw = json['management'];

    if (subscriptionRaw is! Map<String, dynamic> ||
        managementRaw is! Map<String, dynamic>) {
      throw const FormatException('Invalid subscription management payload.');
    }

    return SubscriptionManagementResult(
      subscription: SubscriptionSummary.fromJson(subscriptionRaw),
      action: action,
      title: managementRaw['title']?.toString() ?? 'Manage subscription',
      subtitle:
          managementRaw['subtitle']?.toString() ??
          'Open your store settings to manage billing.',
      url: managementRaw['url']?.toString(),
    );
  }
}

class SubscriptionService {
  SubscriptionService._();

  static const Duration _cacheTtl = Duration(minutes: 5);

  static SubscriptionSummary? _cached;
  static String? _cachedUid;
  static DateTime? _cacheTimestamp;
  static Future<SubscriptionSummary?>? _ongoingFetch;
  static String? _ongoingFetchUid;

  /// Publishes cache changes so screens share the result of a single fetch.
  static final ValueNotifier<SubscriptionSummary?> notifier = ValueNotifier(
    null,
  );

  static SubscriptionSummary? get cachedSummary {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || _cachedUid != currentUid) {
      return null;
    }
    return _cached;
  }

  static bool hasFreshCache() {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || _cachedUid != currentUid) {
      return false;
    }
    final cached = _cached;
    final cacheTimestamp = _cacheTimestamp;
    if (cached == null || cacheTimestamp == null) {
      return false;
    }
    return DateTime.now().difference(cacheTimestamp) < _cacheTtl;
  }

  static void setCache(SubscriptionSummary summary) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) {
      clearCache();
      return;
    }
    _cached = summary;
    _cachedUid = currentUid;
    _cacheTimestamp = DateTime.now();
    notifier.value = summary;
  }

  static void clearCache() {
    _cached = null;
    _cachedUid = null;
    _cacheTimestamp = null;
    _ongoingFetch = null;
    _ongoingFetchUid = null;
    notifier.value = null;
  }

  static Future<SubscriptionSummary?> fetchSummary({
    bool forceRefresh = false,
  }) async {
    await AuthService.ensureGuestAuthSession();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      clearCache();
      return null;
    }

    if (_cachedUid != null && _cachedUid != user.uid) {
      clearCache();
    }

    if (!forceRefresh &&
        _cached != null &&
        _cachedUid == user.uid &&
        _cacheTimestamp != null &&
        DateTime.now().difference(_cacheTimestamp!) < _cacheTtl) {
      return _cached;
    }

    if (_ongoingFetch != null && _ongoingFetchUid == user.uid) {
      return _ongoingFetch!;
    }

    final fetch = () async {
      final response = await AuthenticatedApiClient.requestJson(
        method: 'GET',
        uri: Uri.parse(ApiConfig.endpoint('/payments/subscription')),
        user: user,
        moderationSource: 'subscription_service',
      );
      final payload = response.envelopeOrThrow(
        fallbackMessage: 'Subscription request failed.',
      );
      final subscriptionRaw = payload['subscription'];
      if (subscriptionRaw is! Map<String, dynamic>) {
        throw const FormatException('Invalid subscription payload.');
      }

      final summary = SubscriptionSummary.fromJson(subscriptionRaw);
      if (FirebaseAuth.instance.currentUser?.uid == user.uid) {
        setCache(summary);
      }
      return summary;
    }();

    _ongoingFetch = fetch;
    _ongoingFetchUid = user.uid;
    try {
      return await fetch;
    } finally {
      if (identical(_ongoingFetch, fetch)) {
        _ongoingFetch = null;
        _ongoingFetchUid = null;
      }
    }
  }

  static Future<SubscriptionManagementResult> manageSubscription({
    required SubscriptionManagementAction action,
  }) async {
    await AuthService.ensureGuestAuthSession();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('No signed in user.');
    }

    final response = await AuthenticatedApiClient.requestJson(
      method: 'POST',
      uri: Uri.parse(ApiConfig.endpoint('/payments/subscription/manage')),
      user: user,
      body: jsonEncode({'action': action.apiValue}),
      moderationSource: 'subscription_service',
    );
    final payload = response.envelopeOrThrow(
      fallbackMessage: 'Subscription request failed.',
    );
    final result = SubscriptionManagementResult.fromJson(
      payload,
      action: action,
    );
    setCache(result.subscription);
    return result;
  }
}
