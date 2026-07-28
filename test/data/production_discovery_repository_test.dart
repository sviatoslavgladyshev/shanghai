import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/discovery/discovery_repository.dart';

void main() {
  test('the default live repository never exposes demo listings', () {
    final repository = DiscoveryRepositories.current;

    expect(repository, isA<LiveDiscoveryRepository>());
    expect(repository.businesses(), isEmpty);
  });
}
