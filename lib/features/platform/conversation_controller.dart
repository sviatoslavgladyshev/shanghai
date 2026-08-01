import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:record/record.dart';

import '../../data/platform/platform_api.dart';
import '../../services/conversation_unread_service.dart';
import '../../services/message_draft_store.dart';
import 'conversation_media_service.dart';
import 'conversation_message_helpers.dart';

class ConversationController extends ChangeNotifier {
  ConversationController({
    required String conversationId,
    PlatformApi? api,
    ConversationMediaService? media,
    AudioRecorder? recorder,
    TextEditingController? textController,
    FocusNode? focusNode,
  }) : this._(
         conversationId: conversationId,
         api: api ?? PlatformApi(),
         media: media,
         recorder: recorder,
         textController: textController ?? TextEditingController(),
         focusNode: focusNode ?? FocusNode(),
       );

  ConversationController._({
    required this.conversationId,
    required this.api,
    ConversationMediaService? media,
    AudioRecorder? recorder,
    required this.textController,
    required this.focusNode,
  }) : _recorder = recorder,
       media = media ?? ConversationMediaService(api: api);

  final String conversationId;
  final PlatformApi api;
  final ConversationMediaService media;
  final TextEditingController textController;
  final FocusNode focusNode;
  AudioRecorder? _recorder;

  /// Lazily created so unit tests that never record avoid the platform plugin.
  AudioRecorder get recorder => _recorder ??= AudioRecorder();

  List<dynamic> messages = [];
  final List<PendingAttachment> pending = [];
  bool loading = true;
  bool sending = false;
  bool recording = false;
  bool _draftLoaded = false;
  String? error;
  String? editingMessageId;
  bool peerOnline = false;
  bool peerTyping = false;
  DateTime? peerLastSeenAt;
  DateTime? peerLastReadAt;
  Timer? _poller;
  Timer? _draftSaver;
  Timer? _typingDebounce;
  Timer? _typingIdle;
  Timer? _typingRefresh;
  bool _typingActive = false;
  String title = 'Диалог';
  String? businessId;
  bool showAttachTray = false;
  bool openingBusiness = false;
  bool sharingLocation = false;
  String? _voicePath;
  bool _disposed = false;

  bool get canSend => conversationCanSend(
    text: textController.text,
    pending: pending,
    sending: sending,
  );

  String get presenceLabel {
    if (peerTyping) return 'печатает…';
    if (peerOnline) return 'в сети';
    if (peerLastSeenAt == null) return 'не в сети';
    final local = peerLastSeenAt!.toLocal();
    return 'был(а) в ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  void init() {
    textController.addListener(_onComposerChanged);
    textController.addListener(_scheduleDraftSave);
    textController.addListener(_onTypingInput);
    unawaited(_restoreDraft());
    unawaited(load());
    _poller = Timer.periodic(const Duration(seconds: 3), (_) {
      unawaited(load(silent: true));
      unawaited(api.post('/presence/heartbeat').then((_) {}, onError: (_) {}));
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _draftSaver?.cancel();
    _typingDebounce?.cancel();
    _typingIdle?.cancel();
    _typingRefresh?.cancel();
    textController.removeListener(_onComposerChanged);
    textController.removeListener(_scheduleDraftSave);
    textController.removeListener(_onTypingInput);
    unawaited(_setTyping(false));
    unawaited(
      MessageDraftStore.instance.save(conversationId, textController.text),
    );
    _poller?.cancel();
    textController.dispose();
    focusNode.dispose();
    final activeRecorder = _recorder;
    if (activeRecorder != null) {
      unawaited(activeRecorder.dispose());
    }
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _onComposerChanged() => _notify();

  void _onTypingInput() {
    if (editingMessageId != null) return;
    final hasText = textController.text.trim().isNotEmpty;
    _typingDebounce?.cancel();
    _typingIdle?.cancel();
    if (!hasText) {
      _typingRefresh?.cancel();
      unawaited(_setTyping(false));
      return;
    }
    _typingDebounce = Timer(const Duration(milliseconds: 400), () {
      unawaited(_setTyping(true));
      _typingRefresh?.cancel();
      _typingRefresh = Timer.periodic(const Duration(seconds: 3), (_) {
        if (textController.text.trim().isEmpty) {
          _typingRefresh?.cancel();
          unawaited(_setTyping(false));
          return;
        }
        unawaited(_setTyping(true));
      });
    });
    _typingIdle = Timer(const Duration(seconds: 2), () {
      _typingRefresh?.cancel();
      unawaited(_setTyping(false));
    });
  }

  Future<void> _setTyping(bool typing) async {
    if (!typing && !_typingActive) return;
    _typingActive = typing;
    try {
      await api.post(
        '/conversations/$conversationId/typing',
        body: {'typing': typing},
      );
    } catch (_) {
      // Typing is best-effort.
    }
  }

  void _scheduleDraftSave() {
    if (!_draftLoaded || editingMessageId != null) return;
    _draftSaver?.cancel();
    _draftSaver = Timer(const Duration(milliseconds: 350), () {
      unawaited(
        MessageDraftStore.instance.save(conversationId, textController.text),
      );
    });
  }

  Future<void> _restoreDraft() async {
    final draft = await MessageDraftStore.instance.load(conversationId);
    if (_disposed) return;
    if (draft.isNotEmpty && textController.text.isEmpty) {
      textController.text = draft;
      textController.selection = TextSelection.collapsed(offset: draft.length);
    }
    _draftLoaded = true;
  }

  Future<void> load({bool silent = false}) async {
    try {
      final results = await Future.wait([
        api.get('/conversations/$conversationId/messages'),
        api.get('/conversations/$conversationId'),
      ]);
      final raw = results[0];
      final conversation = results[1];
      final nextMessages = raw is List ? List<dynamic>.from(raw) : <dynamic>[];
      nextMessages.sort((a, b) {
        final left = a is Map ? a : const <String, dynamic>{};
        final right = b is Map ? b : const <String, dynamic>{};
        final leftSequence = int.tryParse(
          (left['sequence_number'] ?? left['sequenceNumber'] ?? 0).toString(),
        );
        final rightSequence = int.tryParse(
          (right['sequence_number'] ?? right['sequenceNumber'] ?? 0).toString(),
        );
        final sequence = (leftSequence ?? 0).compareTo(rightSequence ?? 0);
        if (sequence != 0) return sequence;
        return (left['sent_at'] ?? '').toString().compareTo(
          (right['sent_at'] ?? '').toString(),
        );
      });
      messages = nextMessages;
      if (conversation is Map) {
        title =
            (conversation['business_name'] ??
                    conversation['subject'] ??
                    'Диалог')
                .toString();
        businessId = (conversation['business_id'] ?? conversation['businessId'])
            ?.toString();
        peerOnline = conversation['peer_online'] == true;
        peerTyping = conversation['peer_typing'] == true;
        peerLastSeenAt = conversation['peer_last_seen_at'] == null
            ? null
            : DateTime.tryParse(conversation['peer_last_seen_at'].toString());
        peerLastReadAt = conversation['business_last_read_at'] == null
            ? null
            : DateTime.tryParse(
                conversation['business_last_read_at'].toString(),
              );
      }
      error = null;
      await api.post('/conversations/$conversationId/read');
      unawaited(ConversationUnreadService.instance.refresh());
    } catch (e) {
      if (!silent) error = '$e';
    }
    loading = false;
    _notify();
  }

  Future<void> send() async {
    final text = textController.text.trim();
    if ((text.isEmpty && pending.isEmpty) || sending) return;
    sending = true;
    _notify();
    try {
      _typingRefresh?.cancel();
      await _setTyping(false);
      if (editingMessageId != null) {
        await api.patch(
          '/conversations/$conversationId/messages/$editingMessageId',
          body: {'body': text},
        );
        editingMessageId = null;
        textController.clear();
      } else {
        final attachmentIds = <String>[];
        String? messageType;
        for (final item in List<PendingAttachment>.from(pending)) {
          final id = await media.uploadBytes(
            conversationId: conversationId,
            bytes: item.bytes,
            fileName: item.fileName,
            mimeType: item.mimeType,
          );
          attachmentIds.add(id);
          messageType ??= item.messageType;
        }
        await api.post(
          '/conversations/$conversationId/messages',
          body: {
            'body': text,
            'clientMessageId': conversationClientMessageId(prefix: 'mobile'),
            'attachmentIds': attachmentIds,
            'messageType': ?messageType,
          },
        );
        pending.clear();
        textController.clear();
        await MessageDraftStore.instance.clear(conversationId);
      }
      await load();
    } catch (e) {
      error = '$e';
      _notify();
    } finally {
      sending = false;
      _notify();
    }
  }

  Future<void> attachImage() async {
    final attachment = await media.pickImage();
    if (attachment == null || _disposed) return;
    pending.add(attachment);
    _notify();
  }

  Future<void> attachVideo() async {
    final attachment = await media.pickVideo();
    if (attachment == null || _disposed) return;
    pending.add(attachment);
    _notify();
  }

  Future<void> toggleVoice() async {
    if (recording) {
      await stopVoiceRecording();
      return;
    }
    await startVoiceRecording();
  }

  Future<void> startVoiceRecording() async {
    if (recording || sending) return;
    final path = await media.startVoiceRecording(recorder);
    if (path == null || _disposed) return;
    _voicePath = path;
    recording = true;
    _notify();
  }

  Future<void> stopVoiceRecording() async {
    if (!recording) return;
    final attachment = await media.stopVoiceRecording(recorder, _voicePath);
    _voicePath = null;
    recording = false;
    if (attachment != null) pending.add(attachment);
    _notify();
  }

  void removePending(int index) {
    if (index < 0 || index >= pending.length) return;
    pending.removeAt(index);
    _notify();
  }

  Future<void> report() async {
    await api.post(
      '/conversations/$conversationId/report',
      body: {
        'reason': 'CUSTOMER_REPORT',
        'details': 'Отправлено пользователем из мобильного приложения',
      },
    );
  }

  void beginEdit(Map message) {
    if (conversationMessageIsDeleted(message)) return;
    editingMessageId = message['id']?.toString();
    textController.text = (message['body'] ?? '').toString();
    focusNode.requestFocus();
    _notify();
  }

  void cancelEdit() {
    editingMessageId = null;
    textController.clear();
    _notify();
  }

  Future<void> deleteMessage(Map message) async {
    final id = message['id']?.toString();
    if (id == null) return;
    try {
      await api.delete('/conversations/$conversationId/messages/$id');
      if (editingMessageId == id) {
        editingMessageId = null;
        textController.clear();
      }
      await load();
    } catch (e) {
      error = '$e';
      _notify();
    }
  }

  Future<void> sendLocation({
    required double lat,
    required double lng,
    required String label,
  }) async {
    if (sending) return;
    sending = true;
    error = null;
    _notify();
    try {
      final payload = jsonEncode({
        'lat': lat,
        'lng': lng,
        'accuracy': 0,
        'label': label,
      });
      await api.post(
        '/conversations/$conversationId/messages',
        body: {
          'body': payload,
          'clientMessageId': conversationClientMessageId(prefix: 'mobile-loc'),
          'attachmentIds': <String>[],
          'messageType': 'LOCATION',
        },
      );
      await load();
    } catch (e) {
      error = '$e';
      _notify();
    } finally {
      sending = false;
      _notify();
    }
  }

  void setShowAttachTray(bool value) {
    if (showAttachTray == value) return;
    showAttachTray = value;
    _notify();
  }

  void toggleAttachTray() {
    showAttachTray = !showAttachTray;
    _notify();
  }

  void setOpeningBusiness(bool value) {
    openingBusiness = value;
    _notify();
  }

  void setSharingLocation(bool value) {
    sharingLocation = value;
    _notify();
  }

  void setError(String? value) {
    error = value;
    _notify();
  }

  void beginRetry() {
    loading = true;
    error = null;
    _notify();
    unawaited(load());
  }
}
