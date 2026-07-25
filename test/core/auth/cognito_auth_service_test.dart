import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/core/auth/cognito_auth_service.dart';

void main() {
  setUpAll(() async {
    dotenv.testLoad(fileInput: '''
SOCIAL_PROVIDERS=Google,SignInWithApple
''');
  });

  group('CognitoAuthException', () {
    test('exposes code and message without dumping tokens', () {
      const error = CognitoAuthException(
        'AUTH_FLOW_NOT_COMPLETED',
        'Google sign-in did not return an identity token.',
      );
      expect(error.code, 'AUTH_FLOW_NOT_COMPLETED');
      expect(error.toString(), contains('identity token'));
      expect(error.toString(), isNot(contains('eyJ')));
    });
  });

  group('configured social providers', () {
    test('defaults include Google and SignInWithApple', () {
      expect(
        CognitoAuthService.configuredSocialProviders,
        containsAll({'Google', 'SignInWithApple'}),
      );
      expect(CognitoAuthService.isGoogleSignInAvailable, isTrue);
      expect(CognitoAuthService.isAppleSignInAvailable, isTrue);
    });
  });
}
