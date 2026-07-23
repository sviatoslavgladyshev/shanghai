import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart' show debugPrint;

class FirebaseAuthTokenService {
  FirebaseAuthTokenService._();

  static Future<String> getIdToken({
    User? user,
    bool forceRefresh = false,
    int maxAttempts = 2,
    String logPrefix = '[AuthToken]',
  }) async {
    final resolvedUser = user ?? FirebaseAuth.instance.currentUser;
    if (resolvedUser == null) {
      throw StateError('No signed in user.');
    }

    Object? lastError;
    final attempts = maxAttempts < 1 ? 1 : maxAttempts;
    final totalWatch = Stopwatch()..start();
    debugPrint(
      '$logPrefix Firebase ID token start '
      'forceRefresh=$forceRefresh attempts=$attempts uid=${_shortUid(resolvedUser.uid)}',
    );

    for (var attempt = 1; attempt <= attempts; attempt++) {
      final shouldForceRefresh = forceRefresh || attempt > 1;
      final attemptWatch = Stopwatch()..start();
      debugPrint(
        '$logPrefix Firebase ID token attempt $attempt/$attempts '
        'forceRefresh=$shouldForceRefresh',
      );

      try {
        final token = await resolvedUser.getIdToken(shouldForceRefresh);
        if (token != null && token.isNotEmpty) {
          debugPrint(
            '$logPrefix Firebase ID token success attempt=$attempt/$attempts '
            'elapsedMs=${attemptWatch.elapsedMilliseconds} '
            'totalMs=${totalWatch.elapsedMilliseconds}',
          );
          return token;
        }

        lastError = StateError('Firebase ID token was empty.');
        debugPrint(
          '$logPrefix Firebase ID token was empty on attempt '
          '$attempt/$attempts elapsedMs=${attemptWatch.elapsedMilliseconds}.',
        );
      } on FirebaseAuthException catch (error) {
        lastError = error;
        final code = error.code.trim().toLowerCase();
        debugPrint(
          '$logPrefix Firebase ID token fetch failed on attempt '
          '$attempt/$attempts elapsedMs=${attemptWatch.elapsedMilliseconds}: '
          '${error.code}',
        );

        if (code == 'user-disabled' ||
            code == 'user-not-found' ||
            code == 'invalid-user-token' ||
            code == 'user-token-expired') {
          rethrow;
        }
      } catch (error) {
        lastError = error;
        debugPrint(
          '$logPrefix Unexpected Firebase ID token failure on attempt '
          '$attempt/$attempts elapsedMs=${attemptWatch.elapsedMilliseconds}: '
          '$error',
        );
      }
    }

    if (lastError != null) {
      debugPrint(
        '$logPrefix Firebase ID token exhausted attempts=$attempts '
        'totalMs=${totalWatch.elapsedMilliseconds} lastError=$lastError',
      );
      throw StateError('Could not get a Firebase token.');
    }

    throw StateError('Could not get a Firebase token.');
  }

  static String _shortUid(String uid) {
    if (uid.length <= 6) return uid;
    return '...${uid.substring(uid.length - 6)}';
  }
}
