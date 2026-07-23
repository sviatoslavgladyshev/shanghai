import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/services/room_service.dart';

void main() {
  group('GenerateRoom2DPayload', () {
    test('serializes budget and firebase subcollection path', () {
      const payload = GenerateRoom2DPayload(
        image: 'base64-image',
        roomType: 'living room',
        design: 'modern',
        budget: 5000,
        firebaseSubcollectionPath: 'users/test-user/designs',
        searchQuery: 'modern sofa',
        productLimit: 10,
        fully: true,
      );

      expect(payload.toJson(), {
        'image': 'base64-image',
        'roomType': 'living room',
        'design': 'modern',
        'budget': 5000,
        'firebaseSubcollectionPath': 'users/test-user/designs',
        'searchQuery': 'modern sofa',
        'productLimit': 10,
        'fully': true,
        'aspectRatio': '16:9',
        'resolution': '2K',
      });
    });

    test('keeps budget key even when value is null', () {
      const payload = GenerateRoom2DPayload(image: 'base64-image');

      final json = payload.toJson();

      expect(json.containsKey('budget'), isTrue);
      expect(json['budget'], isNull);
    });
  });
}
