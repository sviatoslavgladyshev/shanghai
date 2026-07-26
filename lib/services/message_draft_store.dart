import 'package:shared_preferences/shared_preferences.dart';

/// Persists unsent chat drafts across app restarts and screen exits.
class MessageDraftStore {
  MessageDraftStore._();
  static final instance = MessageDraftStore._();

  static String _key(String conversationId) =>
      'messenger.draft.$conversationId';

  static String _composeKey(String businessId) =>
      'messenger.compose.$businessId';

  Future<String> load(String conversationId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key(conversationId)) ?? '';
  }

  Future<void> save(String conversationId, String draft) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = draft.trimRight();
    final key = _key(conversationId);
    if (trimmed.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, draft);
    }
  }

  Future<void> clear(String conversationId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(conversationId));
  }

  Future<String> loadCompose(String businessId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_composeKey(businessId)) ?? '';
  }

  Future<void> saveCompose(String businessId, String draft) async {
    final prefs = await SharedPreferences.getInstance();
    final key = _composeKey(businessId);
    if (draft.trimRight().isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, draft);
    }
  }

  Future<void> clearCompose(String businessId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_composeKey(businessId));
  }
}
