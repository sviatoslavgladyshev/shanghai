import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/discovery/discovery_repository.dart';

void main() {
  test('the default production repository never exposes demo listings', () {
    final repository = DiscoveryRepositories.current;

    expect(repository, isA<ProductionDiscoveryRepository>());
    expect(repository.businesses(), isEmpty);
  });
}
