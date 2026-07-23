import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/services/usage_service.dart';

void main() {
  group('UsageStats.parseStatsPayload', () {
    test('derives Free refine-only access from free attempts', () {
      final stats = UsageService.parseStatsPayload({
        'freeAttemptsLimit': 3,
        'freeAttemptsUsed': 2,
        'freeAttemptsRemaining': 1,
        'isSubscribed': false,
        'subscriptionStatus': 'none',
        'scanLimit': 12,
        'scansUsed': 0,
        'scansRemaining': 12,
      });

      expect(stats, isNotNull);
      expect(stats!.isFree, isTrue);
      expect(stats.canRefine, isTrue);
      expect(stats.canReimagine, isFalse);
      expect(stats.activeGenerationLimit, 3);
      expect(stats.activeGenerationsUsed, 2);
      expect(stats.activeGenerationsRemaining, 1);
    });

    test('treats active trials as Pro-like access', () {
      final stats = UsageService.parseStatsPayload({
        'freeAttemptsLimit': 3,
        'freeAttemptsUsed': 3,
        'freeAttemptsRemaining': 0,
        'isSubscribed': true,
        'subscriptionStatus': 'trial',
        'subscriptionPlan': 'monthly',
        'trialActive': true,
        'scanLimit': 12,
        'scansUsed': 4,
        'scansRemaining': 8,
      });

      expect(stats, isNotNull);
      expect(stats!.isTrial, isTrue);
      expect(stats.canRefine, isTrue);
      expect(stats.canReimagine, isTrue);
      expect(stats.activeGenerationLimit, 12);
      expect(stats.activeGenerationsUsed, 4);
      expect(stats.activeGenerationsRemaining, 8);
      expect(stats.accessLabel, 'Trial');
    });

    test('treats admin access as unlimited', () {
      final stats = UsageService.parseStatsPayload({
        'isAdmin': true,
        'freeAttemptsLimit': 3,
        'freeAttemptsUsed': 3,
        'freeAttemptsRemaining': 0,
        'isSubscribed': true,
        'subscriptionStatus': 'admin',
        'scanLimit': 0,
        'scansUsed': 12,
        'scansRemaining': 0,
      });

      expect(stats, isNotNull);
      expect(stats!.isAdmin, isTrue);
      expect(stats.canRefine, isTrue);
      expect(stats.canReimagine, isTrue);
      expect(stats.shouldShowPaywall, isFalse);
      expect(stats.isActiveGenerationLimitReached, isFalse);
      expect(stats.activeGenerationLimit, 0);
      expect(stats.activeGenerationsUsed, 0);
      expect(stats.activeGenerationsRemaining, 9999);
      expect(stats.accessLabel, 'Admin');
    });

    test('treats configured admin email payload as unlimited', () {
      final stats = UsageService.parseStatsPayload({
        'email': ' GLSVYATOSLAV@gmail.com ',
        'freeAttemptsLimit': 3,
        'freeAttemptsUsed': 3,
        'freeAttemptsRemaining': 0,
        'isSubscribed': false,
        'subscriptionStatus': 'none',
        'scanLimit': 3,
        'scansUsed': 3,
        'scansRemaining': 0,
      });

      expect(stats, isNotNull);
      expect(stats!.isAdmin, isTrue);
      expect(stats.subscriptionStatus, 'admin');
      expect(stats.canReimagine, isTrue);
      expect(stats.activeGenerationsRemaining, 9999);
    });
  });
}
