import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/discovery/discovery_repository.dart';

void main() {
  test('live discovery repository starts empty until directory loads', () {
    final repository = LiveDiscoveryRepository();
    expect(repository.isLoaded, isFalse);
    expect(repository.businesses(), isEmpty);
    expect(repository.cities, isEmpty);
    expect(repository.categories, isEmpty);
  });
}
