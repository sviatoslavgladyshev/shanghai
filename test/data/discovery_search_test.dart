import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/data/discovery/discovery_repository.dart';
import 'package:mvp/features/discovery/discovery_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'APP_ENV=dev_preview\n');
    await DiscoveryPreferences.instance.load();
  });

  test('demo searchBusinesses filters by query and category', () async {
    final repo = DemoDiscoveryRepository();
    await repo.ensureLoaded();

    final tea = await repo.searchBusinesses(query: 'чай');
    expect(tea, isNotEmpty);

    final clinics = await repo.searchBusinesses(
      query: 'клиник',
      category: 'Клиники',
    );
    expect(clinics.every((b) => b.category == 'Клиники'), isTrue);
  });

  test('demo searchBusinesses returns empty for blank query', () async {
    final repo = DemoDiscoveryRepository();
    final empty = await repo.searchBusinesses(query: '   ');
    expect(empty, isEmpty);
  });
}
