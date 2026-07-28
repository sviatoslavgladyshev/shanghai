import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/platform/platform_models.dart';
import 'package:mvp/l10n/app_strings.dart';
import 'package:mvp/services/conversation_unread_service.dart';

void main() {
  test('parses conversation unread count and last message timestamp', () {
    final conversation = ConversationSummary.fromJson({
      'id': 'conversation-1',
      'status': 'AWAITING_BUSINESS',
      'category': 'BOOKING_QUESTION',
      'last_message': 'Можно прийти раньше?',
      'unread_count': '3',
      'business_name': 'Tea House',
      'subject': 'Написать бизнесу',
      'last_message_at': '2026-07-27T05:43:00.000Z',
      'peer_online': true,
    });
    expect(conversation.unreadCount, 3);
    expect(conversation.title, 'Tea House');
    expect(conversation.peerOnline, isTrue);
    expect(conversation.initials, 'TH');
    expect(conversation.lastMessageAt, isNotNull);
  });

  test('unread badge label caps at 99+', () {
    const strings = AppStrings.ru;
    expect(strings.unreadBadgeLabel(0), '');
    expect(strings.unreadBadgeLabel(1), '1');
    expect(strings.unreadBadgeLabel(99), '99');
    expect(strings.unreadBadgeLabel(100), '99+');
    expect(strings.unreadBadgeLabel(250), '99+');
  });

  test('trips semantics include unread count', () {
    const strings = AppStrings.ru;
    expect(strings.tripsUnreadSemantics(0), 'Поездки');
    expect(strings.tripsUnreadSemantics(1), contains('1'));
    expect(strings.tripsUnreadSemantics(3), contains('3'));
  });

  test('ConversationUnreadService sums unread counts', () {
    final service = ConversationUnreadService.instance;
    service.applyConversations([
      ConversationSummary.fromJson({
        'id': 'a',
        'status': 'OPEN',
        'category': 'GENERAL',
        'last_message': 'hi',
        'unread_count': 2,
      }),
      ConversationSummary.fromJson({
        'id': 'b',
        'status': 'OPEN',
        'category': 'GENERAL',
        'last_message': 'hey',
        'unread_count': 1,
      }),
    ]);
    expect(service.totalUnread.value, 3);

    service.applyConversations([
      ConversationSummary.fromJson({
        'id': 'a',
        'status': 'OPEN',
        'category': 'GENERAL',
        'last_message': 'read',
        'unread_count': 0,
      }),
    ]);
    expect(service.totalUnread.value, 0);
  });
}
