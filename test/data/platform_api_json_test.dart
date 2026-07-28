import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mvp/data/platform/platform_api.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(
      fileInput:
          'APP_ENV=production\nAPI_BASE_URL=https://example.cloudfront.net\n',
    );
  });

  test('GET does not send Content-Type without a body', () async {
    http.BaseRequest? seen;
    final client = MockClient((request) async {
      seen = request;
      return http.Response(jsonEncode({'data': <String, dynamic>{}}), 200);
    });

    final api = HttpPlatformApi(client: client);
    await api.getPublic('/directory/facets');

    expect(seen, isNotNull);
    expect(seen!.headers.containsKey('content-type'), isFalse);
    expect(seen!.headers['accept'], 'application/json');
  });

  test('HTML error pages become PlatformApiException, not FormatException', () async {
    final client = MockClient((request) async {
      return http.Response('<html>Bad Gateway</html>', 502);
    });
    final api = HttpPlatformApi(client: client);

    expect(
      () => api.getPublic('/directory/businesses'),
      throwsA(
        isA<PlatformApiException>()
            .having((e) => e.code, 'code', 'NON_JSON_HTML')
            .having((e) => e.status, 'status', 502),
      ),
    );
  });
}
