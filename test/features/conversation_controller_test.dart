import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/platform/platform_api.dart';
import 'package:mvp/features/platform/conversation_controller.dart';
import 'package:mvp/features/platform/conversation_media_service.dart';
import 'package:mvp/features/platform/conversation_message_helpers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeConversationApi implements PlatformApi {
  final Map<String, dynamic> conversation;
  final List<dynamic> messages;

  _FakeConversationApi({
    this.conversation = const {
      'business_name': 'Tea',
      'business_id': 'b1',
      'peer_online': false,
    },
    this.messages = const [],
  });

  @override
  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    if (path.endsWith('/messages')) return messages;
    return conversation;
  }

  @override
  Future<dynamic> post(
    String path, {
    Object? body,
    String? idempotencyKey,
  }) async => <String, dynamic>{};

  @override
  Future<dynamic> delete(String path, {Object? body}) async =>
      <String, dynamic>{};

  @override
  Future<List<int>> getBytes(String path) => throw UnimplementedError();

  @override
  Future<dynamic> getPublic(String path, {Map<String, String>? query}) =>
      throw UnimplementedError();

  @override
  Future<dynamic> patch(String path, {Object? body}) async =>
      <String, dynamic>{};

  @override
  Future<dynamic> postPublic(String path, {Object? body}) =>
      throw UnimplementedError();

  @override
  Future<dynamic> put(String path, {Object? body}) =>
      throw UnimplementedError();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('presenceLabel reflects online and last-seen', () {
    final api = _FakeConversationApi();
    final controller = ConversationController(
      conversationId: 'c1',
      api: api,
      media: ConversationMediaService(api: api),
    );
    expect(controller.presenceLabel, 'не в сети');

    controller.peerOnline = true;
    expect(controller.presenceLabel, 'в сети');

    controller.peerOnline = false;
    controller.peerLastSeenAt = DateTime(2026, 7, 28, 9, 5);
    expect(controller.presenceLabel, 'был(а) в 09:05');
    controller.dispose();
  });

  test('canSend mirrors helper', () {
    final api = _FakeConversationApi();
    final controller = ConversationController(
      conversationId: 'c1',
      api: api,
      media: ConversationMediaService(api: api),
    );
    expect(controller.canSend, isFalse);
    controller.textController.text = 'hello';
    expect(
      controller.canSend,
      conversationCanSend(
        text: 'hello',
        pending: controller.pending,
        sending: false,
      ),
    );
    controller.sending = true;
    expect(controller.canSend, isFalse);
    controller.dispose();
  });

  testWidgets('load populates title and businessId', (tester) async {
    final api = _FakeConversationApi(
      conversation: {
        'business_name': 'Чайный дом',
        'business_id': 'biz-9',
        'peer_online': true,
        'business_last_read_at': '2026-07-28T10:00:00.000Z',
      },
      messages: [
        {
          'id': 'm1',
          'body': 'hi',
          'sender_role': 'CUSTOMER',
          'sent_at': '2026-07-28T09:00:00.000Z',
        },
      ],
    );
    final controller = ConversationController(
      conversationId: 'c1',
      api: api,
      media: ConversationMediaService(api: api),
    );
    // Avoid starting poller/draft in unit load test.
    await controller.load();
    expect(controller.loading, isFalse);
    expect(controller.title, 'Чайный дом');
    expect(controller.businessId, 'biz-9');
    expect(controller.peerOnline, isTrue);
    expect(controller.messages, hasLength(1));
    expect(controller.error, isNull);
    controller.dispose();
  });
}
