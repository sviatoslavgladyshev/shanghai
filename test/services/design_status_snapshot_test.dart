import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/services/authoritative_generation_models.dart';
import 'package:mvp/services/design_service.dart';

void main() {
  group('DesignStatusSnapshot', () {
    test('uses authoritative backend state instead of inferring pending', () {
      final snapshot = DesignStatusSnapshot.fromMap({
        'designId': 'design-1',
        'generationStatus': 'failed',
        'generationState': 'failed',
        'generationRequestAccepted': true,
        'generationRecordExists': true,
        'generationJobId': 'job-1',
        'generationError': 'Upstream failed',
      });

      expect(snapshot.backendGenerationState, BackendGenerationState.failed);
      expect(snapshot.generationRecordExists, isTrue);
      expect(snapshot.isFailed, isTrue);
      expect(snapshot.isProcessing, isFalse);
      expect(snapshot.generationJobId, 'job-1');
    });

    test('parses explicit queued 3D status and job id', () {
      final snapshot = DesignStatusSnapshot.fromMap({
        'designId': 'design-2',
        'threeDStatus': 'queued',
        'threeDState': 'queued',
        'threeDRequestRecorded': true,
        'threeDJobId': 'job-3d',
        'threeDSourceImage': 'https://example.com/design.png',
      });

      expect(snapshot.backendThreeDState, BackendThreeDState.queued);
      expect(snapshot.isThreeDPending, isTrue);
      expect(snapshot.isThreeDFailed, isFalse);
      expect(snapshot.threeDRequestRecorded, isTrue);
      expect(snapshot.threeDJobId, 'job-3d');
    });

    test('treats ready 3D as terminal only when model exists', () {
      final snapshot = DesignStatusSnapshot.fromMap({
        'designId': 'design-3',
        'threeDStatus': 'ready',
        'threeDState': 'ready',
        'modelUrl': 'https://example.com/model.glb',
      });

      expect(snapshot.backendThreeDState, BackendThreeDState.ready);
      expect(snapshot.isThreeDReady, isTrue);
      expect(snapshot.threeDTerminal, isTrue);
      expect(snapshot.threeDResultUsable, isTrue);
    });

    test('tracks usable 2D and overall completion explicitly', () {
      final snapshot = DesignStatusSnapshot.fromMap({
        'designId': 'design-4',
        'generationStatus': 'completed',
        'generationState': 'completed',
        'thumbnailUrl': 'https://example.com/preview.jpg',
        'threeDStatus': 'failed',
        'threeDState': 'failed',
        'threeDRequestRecorded': true,
      });

      expect(snapshot.twoDResultUsable, isTrue);
      expect(snapshot.designResultReady, isTrue);
      expect(snapshot.threeDResultUsable, isFalse);
      expect(snapshot.designFullyComplete, isTrue);
    });
  });
}
