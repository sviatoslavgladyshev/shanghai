import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/features/discovery/discovery_interests.dart';

void main() {
  test('canonicalizeDiscoveryCity maps ZH/EN municipality forms', () {
    expect(canonicalizeDiscoveryCity('上海市'), 'Шанхай');
    expect(canonicalizeDiscoveryCity('Shanghai'), 'Шанхай');
    expect(canonicalizeDiscoveryCity('Шанхай'), 'Шанхай');
    expect(canonicalizeDiscoveryCity('深圳市'), 'Шэньчжэнь');
  });

  test('discoveryCitiesMatch equates Shanghai aliases', () {
    expect(discoveryCitiesMatch('Шанхай', '上海市'), isTrue);
    expect(discoveryCitiesMatch('Shanghai', 'Шанхай'), isTrue);
    expect(discoveryCitiesMatch('Шанхай', 'Шэньчжэнь'), isFalse);
  });
}
