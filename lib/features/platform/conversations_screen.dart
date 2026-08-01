import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/auth/cognito_auth_service.dart';
import '../../core/theme/theme.dart';
import '../../data/platform/platform_api.dart';
import '../../data/platform/platform_models.dart';
import '../../l10n/app_strings.dart';
import '../../services/conversation_unread_service.dart';
import '../../services/message_draft_store.dart';
import '../../ui/screens/auth/auth_required_prompt.dart';
import '../../ui/screens/shared/main_tab_controller.dart';
import '../../ui/widgets/buttons/back_button.dart';
import 'conversation_screen.dart';
import 'conversation_message_helpers.dart';
import 'messaging_ui.dart';
import 'platform_error_widgets.dart';
import 'platform_page_shell.dart';
import 'platform_route.dart';

class ConversationsScreen extends StatefulWidget {
  final String? businessId;
  final String? businessName;
  final bool embedded;
  const ConversationsScreen({
    super.key,
    this.businessId,
    this.businessName,
    this.embedded = false,
  });
  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final api = PlatformApi();
  late Future<List<ConversationSummary>> future;
  List<ConversationSummary>? _cached;
  Timer? poller;
  bool _openedForBusiness = false;
  bool _refreshing = false;
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    CognitoAuthService.instance.guestModeListenable.addListener(_onAuthChanged);
    future = load();
    poller = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!mounted || _refreshing || CognitoAuthService.instance.isGuestSession) {
        return;
      }
      unawaited(_softRefresh());
    });
    if (widget.businessId != null &&
        !CognitoAuthService.instance.isGuestSession) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openExistingOrCompose();
      });
    }
  }

  @override
  void dispose() {
    CognitoAuthService.instance.guestModeListenable.removeListener(
      _onAuthChanged,
    );
    poller?.cancel();
    super.dispose();
  }

  void _onAuthChanged() {
    if (!mounted) return;
    setState(() {
      future = load();
    });
  }

  Future<List<ConversationSummary>> load() async {
    if (CognitoAuthService.instance.isGuestSession) {
      _cached = const [];
      return const [];
    }
    final items =
        ((await api.get(
                  '/conversations',
                  query: {'archived': _showArchived.toString()},
                ))
                as List)
            .map(
              (e) => ConversationSummary.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
    items.sort((a, b) {
      final pinned = (b.pinned ? 1 : 0).compareTo(a.pinned ? 1 : 0);
      if (pinned != 0) return pinned;
      final aAt = a.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bAt = b.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bAt.compareTo(aAt);
    });
    _cached = items;
    ConversationUnreadService.instance.applyConversations(items);
    return items;
  }

  Future<void> _softRefresh() async {
    try {
      final items = await load();
      if (!mounted) return;
      setState(() {
        future = Future.value(items);
      });
    } catch (_) {
      // Keep cached list visible during transient poll failures.
    }
  }

  Future<void> _pullRefresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      final items = await load();
      if (!mounted) return;
      setState(() {
        future = Future.value(items);
      });
    } catch (e) {
      if (!mounted) return;
      // Keep an empty cache from masking the error on retry.
      if (_cached == null || _cached!.isEmpty) {
        _cached = null;
      }
      setState(() {
        future = Future.error(e);
      });
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  void _explorePlaces() {
    MainTabController.selectTab(MainTabController.places);
  }

  Future<void> _suggestSignIn() {
    final strings = AppStrings.of(context);
    return showAuthRequiredPrompt(
      context,
      title: strings.messagesGuestTitle,
      message: strings.messagesGuestBody,
    );
  }

  Widget _guestSignInState(AppStrings strings) {
    return platformUnavailableFeature(
      context,
      icon: HugeIcons.strokeRoundedMessageMultiple01,
      title: strings.messagesGuestTitle,
      body: strings.messagesGuestBody,
      primaryLabel: strings.profileSignIn,
      onPrimary: () => unawaited(_suggestSignIn()),
      secondaryLabel: strings.messagesExplorePlaces,
      onSecondary: _explorePlaces,
    );
  }

  Future<void> _openExistingOrCompose() async {
    if (_openedForBusiness) return;
    _openedForBusiness = true;
    final businessId = widget.businessId;
    if (businessId == null) return;
    try {
      final items = await load();
      ConversationSummary? existing;
      for (final c in items) {
        if (c.businessId == businessId) {
          existing = c;
          break;
        }
      }
      if (!mounted) return;
      if (existing != null) {
        await Navigator.push(
          context,
          platformRoute(ConversationScreen(existing.id)),
        );
        if (mounted) await _softRefresh();
        return;
      }
    } catch (_) {
      // Fall through to compose when listing fails.
    }
    await _openCompose();
  }

  Future<void> _openCompose() async {
    final businessId = widget.businessId;
    if (businessId == null) return;
    await Navigator.push<void>(
      context,
      platformRoute(
        StartConversationScreen(
          businessId: businessId,
          businessName: widget.businessName,
        ),
      ),
    );
    if (mounted) await _softRefresh();
  }

  Future<void> _setConversationState(
    ConversationSummary conversation,
    String action,
  ) async {
    final id = conversation.id;
    switch (action) {
      case 'pin':
        await api.post('/conversations/$id/pin');
      case 'unpin':
        await api.delete('/conversations/$id/pin');
      case 'archive':
        await api.post('/conversations/$id/archive');
      case 'unarchive':
        await api.post('/conversations/$id/unarchive');
      case 'hide':
        await api.post('/conversations/$id/hide');
      default:
        await api.post('/conversations/$id/$action');
    }
    if (mounted) await _pullRefresh();
  }

  Future<void> _confirmHide(ConversationSummary conversation) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Удалить чат?'),
        content: const Text('Чат исчезнет из вашего списка.'),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _setConversationState(conversation, 'hide');
    }
  }

  Future<void> _openConversation(String id) async {
    await Navigator.push(context, platformRoute(ConversationScreen(id)));
    if (mounted) await _softRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    if (CognitoAuthService.instance.isGuestSession) {
      final guest = _guestSignInState(strings);
      if (widget.embedded) return guest;
      return PlatformPageShell(strings.messages, guest);
    }
    final content = FutureBuilder<List<ConversationSummary>>(
      future: future,
      builder: (context, s) {
        final hasCached = _cached != null;
        final cachedEmpty = _cached != null && _cached!.isEmpty;

        if (s.hasError && (!hasCached || cachedEmpty)) {
          final error = s.error;
          if (error is PlatformApiException && error.code == 'AUTH_REQUIRED') {
            return _guestSignInState(strings);
          }
          return platformErrorWidget(
            context,
            s.error,
            () => unawaited(_pullRefresh()),
          );
        }

        if (_refreshing && (!hasCached || cachedEmpty)) {
          return const ConversationsSkeletonList();
        }

        if (!s.hasData && !hasCached) {
          return const ConversationsSkeletonList();
        }

        final items = s.hasData ? s.data! : _cached!;
        if (items.isEmpty) {
          return CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              CupertinoSliverRefreshControl(onRefresh: _pullRefresh),
              SliverFillRemaining(
                hasScrollBody: false,
                child: ConversationsEmptyState(
                  title: strings.messagesEmptyTitle,
                  body: widget.businessId == null
                      ? strings.messagesEmptyBody
                      : strings.messagesEmptyCompose,
                  primaryLabel: widget.businessId == null
                      ? strings.messagesExplorePlaces
                      : 'Написать бизнесу',
                  onPrimary: widget.businessId == null
                      ? _explorePlaces
                      : _openCompose,
                  secondaryLabel: widget.businessId == null
                      ? strings.messagesRefresh
                      : null,
                  onSecondary: widget.businessId == null
                      ? () => unawaited(_pullRefresh())
                      : null,
                  refreshing: _refreshing,
                ),
              ),
            ],
          );
        }
        return CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            CupertinoSliverRefreshControl(onRefresh: _pullRefresh),
            if (!widget.embedded)
              SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: CupertinoButton(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                    onPressed: () {
                      setState(() {
                        _showArchived = !_showArchived;
                        future = load();
                      });
                    },
                    child: Text(_showArchived ? 'Активные' : 'Архив'),
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                widget.embedded ? 4 : 12,
                16,
                120,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  if (widget.embedded && index == 0) {
                    return const EncryptionInfoRow();
                  }
                  final c = items[widget.embedded ? index - 1 : index];
                  return Slidable(
                    key: ValueKey(c.id),
                    startActionPane: ActionPane(
                      motion: const StretchMotion(),
                      children: [
                        SlidableAction(
                          onPressed: (_) => _setConversationState(
                            c,
                            c.pinned ? 'unpin' : 'pin',
                          ),
                          backgroundColor: const Color(0xFF2563EB),
                          foregroundColor: const Color(0xFFFFFFFF),
                          icon: c.pinned
                              ? CupertinoIcons.pin_slash
                              : CupertinoIcons.pin,
                          label: c.pinned ? 'Открепить' : 'Закрепить',
                        ),
                      ],
                    ),
                    endActionPane: ActionPane(
                      motion: const StretchMotion(),
                      children: [
                        SlidableAction(
                          onPressed: (_) => _setConversationState(
                            c,
                            _showArchived ? 'unarchive' : 'archive',
                          ),
                          backgroundColor: const Color(0xFF64748B),
                          foregroundColor: const Color(0xFFFFFFFF),
                          icon: CupertinoIcons.archivebox,
                          label: _showArchived ? 'Вернуть' : 'Архив',
                        ),
                        SlidableAction(
                          onPressed: (_) => _confirmHide(c),
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: const Color(0xFFFFFFFF),
                          icon: CupertinoIcons.delete,
                          label: 'Удалить',
                        ),
                      ],
                    ),
                    child: ConversationListCard(
                      conversation: c,
                      onTap: () => _openConversation(c.id),
                    ),
                  );
                }, childCount: items.length + (widget.embedded ? 1 : 0)),
              ),
            ),
          ],
        );
      },
    );
    if (widget.embedded) return content;
    return PlatformPageShell(strings.messages, content);
  }
}

class StartConversationScreen extends StatefulWidget {
  final String businessId;
  final String? businessName;
  const StartConversationScreen({
    super.key,
    required this.businessId,
    this.businessName,
  });
  @override
  State<StartConversationScreen> createState() =>
      _StartConversationScreenState();
}

class _StartConversationScreenState extends State<StartConversationScreen> {
  final api = PlatformApi();
  final controller = TextEditingController();
  final focusNode = FocusNode();
  bool sending = false;
  bool showAttachTray = false;
  bool _draftLoaded = false;
  String? error;
  Timer? draftSaver;

  @override
  void initState() {
    super.initState();
    controller.addListener(_scheduleDraftSave);
    controller.addListener(_refreshComposer);
    _restoreDraft();
  }

  @override
  void dispose() {
    draftSaver?.cancel();
    controller.removeListener(_scheduleDraftSave);
    controller.removeListener(_refreshComposer);
    unawaited(
      MessageDraftStore.instance.saveCompose(
        widget.businessId,
        controller.text,
      ),
    );
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }

  void _refreshComposer() {
    if (mounted) setState(() {});
  }

  void _scheduleDraftSave() {
    if (!_draftLoaded) return;
    draftSaver?.cancel();
    draftSaver = Timer(const Duration(milliseconds: 350), () {
      unawaited(
        MessageDraftStore.instance.saveCompose(
          widget.businessId,
          controller.text,
        ),
      );
    });
  }

  Future<void> _restoreDraft() async {
    final draft = await MessageDraftStore.instance.loadCompose(
      widget.businessId,
    );
    if (!mounted) return;
    if (draft.isNotEmpty && controller.text.isEmpty) {
      controller.text = draft;
      controller.selection = TextSelection.collapsed(offset: draft.length);
    }
    _draftLoaded = true;
  }

  Future<void> send() async {
    final message = controller.text.trim();
    if (sending) return;
    setState(() {
      sending = true;
      error = null;
    });
    try {
      final created = await api.post(
        '/conversations',
        body: {
          'businessId': widget.businessId,
          'message': message,
          'clientMessageId': conversationClientMessageId(prefix: 'mobile'),
          'category': 'GENERAL_INQUIRY',
          if (widget.businessName != null) 'subject': widget.businessName,
        },
      );
      final id = created is Map ? created['id']?.toString() : null;
      if (id == null) throw Exception('Conversation was not created.');
      await MessageDraftStore.instance.clearCompose(widget.businessId);
      if (mounted) {
        await Navigator.pushReplacement(
          context,
          platformRoute(ConversationScreen(id)),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          sending = false;
          error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.appTheme;
    final title = widget.businessName ?? 'Написать бизнесу';
    return ColoredBox(
      color: t.background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  AppBackButton(
                    onTap: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: BusinessChatTitlePill(
                      title: title,
                      initials: title.isEmpty
                          ? '?'
                          : title.substring(0, 1).toUpperCase(),
                      presenceLabel: 'новый диалог',
                      online: false,
                      onSecurityTap: () {},
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Начните разговор с бизнесом',
                    textAlign: TextAlign.center,
                    style: t.text.body.copyWith(color: t.textSecondary),
                  ),
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(error!, style: t.text.caption),
              ),
            CompactChatComposer(
              controller: controller,
              focusNode: focusNode,
              sending: sending,
              canSend: controller.text.trim().isNotEmpty || showAttachTray,
              editing: false,
              showAttachTray: showAttachTray,
              onToggleAttach: () =>
                  setState(() => showAttachTray = !showAttachTray),
              onDismissAttach: () => setState(() => showAttachTray = false),
              onSend: () => unawaited(send()),
              attachTray: AttachmentTray(
                onPhoto: () => unawaited(send()),
                onVideo: () => unawaited(send()),
                onVoice: () => unawaited(send()),
                onLocation: () => unawaited(send()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
