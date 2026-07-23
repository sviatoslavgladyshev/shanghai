import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/discovery/discovery_repository.dart';

void main() {
  final repository = DemoDiscoveryRepository.instance;

  test('searches Russian and Chinese listing fields', () {
    expect(
      repository.businesses(city: 'Шанхай', query: 'стоматология'),
      hasLength(1),
    );
    expect(
      repository.businesses(city: 'Шанхай', query: '豫园'),
      hasLength(1),
    );
  });

  test('keeps demo results scoped to the selected city', () {
    final results = repository.businesses(city: 'Пекин');
    expect(results, hasLength(1));
    expect(results.single.city, 'Пекин');
  });
}
