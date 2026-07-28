import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/features/platform/conversation_message_helpers.dart';

void main() {
  group('conversationCanSend', () {
    test('requires non-empty text or pending attachments', () {
      expect(
        conversationCanSend(text: '', pending: const [], sending: false),
        isFalse,
      );
      expect(
        conversationCanSend(text: '  ', pending: const [], sending: false),
        isFalse,
      );
      expect(
        conversationCanSend(text: 'hi', pending: const [], sending: false),
        isTrue,
      );
      expect(
        conversationCanSend(
          text: '',
          pending: const [
            PendingAttachment(
              bytes: [1],
              fileName: 'a.jpg',
              mimeType: 'image/jpeg',
              messageType: 'IMAGE',
            ),
          ],
          sending: false,
        ),
        isTrue,
      );
    });

    test('blocks while sending', () {
      expect(
        conversationCanSend(text: 'hi', pending: const [], sending: true),
        isFalse,
      );
    });
  });

  group('message flags', () {
    test('isMine / isDeleted / isReadByPeer', () {
      final mine = {
        'sender_role': 'CUSTOMER',
        'sent_at': '2026-07-28T10:00:00.000Z',
      };
      final peer = {
        'sender_role': 'BUSINESS',
        'sent_at': '2026-07-28T10:00:00.000Z',
      };
      expect(conversationMessageIsMine(mine), isTrue);
      expect(conversationMessageIsMine(peer), isFalse);

      expect(conversationMessageIsDeleted({'deleted': true}), isTrue);
      expect(
        conversationMessageIsDeleted({'deleted_at': '2026-07-28T11:00:00Z'}),
        isTrue,
      );
      expect(conversationMessageIsDeleted(mine), isFalse);

      final readAt = DateTime.parse('2026-07-28T10:00:00.000Z');
      expect(conversationMessageIsReadByPeer(mine, readAt), isTrue);
      expect(
        conversationMessageIsReadByPeer({
          'sender_role': 'CUSTOMER',
          'sent_at': '2026-07-28T11:00:00.000Z',
        }, readAt),
        isFalse,
      );
      expect(conversationMessageIsReadByPeer(peer, readAt), isFalse);
      expect(conversationMessageIsReadByPeer(mine, null), isFalse);
    });
  });

  group('conversationDateSeparatorLabel', () {
    test('today and yesterday', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 15);
      final yesterday = today.subtract(const Duration(days: 1));
      expect(
        conversationDateSeparatorLabel(
          today,
          today: 'Today',
          yesterday: 'Yesterday',
        ),
        'Today',
      );
      expect(
        conversationDateSeparatorLabel(
          yesterday,
          today: 'Today',
          yesterday: 'Yesterday',
        ),
        'Yesterday',
      );
    });

    test('formats older dates as dd.mm.yyyy', () {
      final label = conversationDateSeparatorLabel(
        DateTime(2020, 1, 5),
        today: 'Today',
        yesterday: 'Yesterday',
      );
      expect(label, '05.01.2020');
    });
  });

  group('conversationLocationPayload', () {
    test('parses LOCATION body json', () {
      final payload = conversationLocationPayload({
        'message_type': 'LOCATION',
        'body': '{"lat":31.2,"lng":121.5,"label":"Here"}',
      });
      expect(payload, isNotNull);
      expect(payload!['lat'], 31.2);
      expect(payload['lng'], 121.5);
      expect(payload['label'], 'Here');
    });

    test('returns null for non-location or bad json', () {
      expect(
        conversationLocationPayload({
          'message_type': 'TEXT',
          'body': '{"lat":1}',
        }),
        isNull,
      );
      expect(
        conversationLocationPayload({
          'message_type': 'LOCATION',
          'body': 'not-json',
        }),
        isNull,
      );
    });
  });

  test('conversationClientMessageId is non-empty with prefix', () {
    final id = conversationClientMessageId(prefix: 'mobile');
    expect(id, isNotEmpty);
    expect(id.startsWith('mobile-'), isTrue);
  });
}
