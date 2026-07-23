import 'package:flutter_test/flutter_test.dart';
import 'package:mvp/services/authoritative_generation_models.dart';

void main() {
  group('Backend status normalization', () {
    test('normalizes 2D lifecycle states', () {
      expect(
        parseBackendGenerationState('queued'),
        BackendGenerationState.queued,
      );
      expect(
        parseBackendGenerationState('pending'),
        BackendGenerationState.processing,
      );
      expect(
        parseBackendGenerationState('completed'),
        BackendGenerationState.completed,
      );
      expect(
        parseBackendGenerationState('error'),
        BackendGenerationState.failed,
      );
      expect(
        parseBackendGenerationState('cancelled'),
        BackendGenerationState.cancelled,
      );
    });

    test('normalizes 3D lifecycle states', () {
      expect(parseBackendThreeDState('queued'), BackendThreeDState.queued);
      expect(
        parseBackendThreeDState('processing'),
        BackendThreeDState.processing,
      );
      expect(parseBackendThreeDState('ready'), BackendThreeDState.ready);
      expect(parseBackendThreeDState('failed'), BackendThreeDState.failed);
      expect(
        parseBackendThreeDState('cancelled'),
        BackendThreeDState.cancelled,
      );
    });
  });

  group('Pending session pointers', () {
    test('persists only minimal 2D resume data', () {
      final pointer = PendingDesignGenerationPointer(
        designId: 'design-123',
        jobId: 'job-456',
        startedAt: DateTime.fromMillisecondsSinceEpoch(1234),
        selectedParameters: const {'Room': 'Living room', 'Budget': r'$$'},
      );

      final json = pointer.toJson();

      expect(json.keys, containsAll(['designId', 'jobId', 'startedAtMs']));
      expect(json.containsKey('message'), isFalse);
      expect(json.containsKey('status'), isFalse);

      final restored = PendingDesignGenerationPointer.fromJson(json);
      expect(restored?.designId, 'design-123');
      expect(restored?.jobId, 'job-456');
      expect(restored?.selectedParameters['Room'], 'Living room');
    });

    test('persists 2D resume progress', () {
      final pointer = PendingDesignGenerationPointer(
        designId: 'design-123',
        jobId: 'job-456',
        startedAt: DateTime.fromMillisecondsSinceEpoch(1234),
        progress: 0.64,
        generationStageIndex: 2,
        backendAccepted: true,
      );

      final restored = PendingDesignGenerationPointer.fromJson(
        pointer.toJson(),
      );

      expect(restored?.progress, 0.64);
      expect(restored?.generationStageIndex, 2);
      expect(restored?.backendAccepted, isTrue);
    });

    test('persists only minimal 3D resume data', () {
      final pointer = PendingThreeDGenerationPointer(
        designId: 'design-789',
        jobId: 'job-999',
        requestedImageSource: 'https://example.com/image.png',
        startedAt: DateTime.fromMillisecondsSinceEpoch(5678),
      );

      final json = pointer.toJson();

      expect(json.keys, containsAll(['designId', 'jobId', 'startedAtMs']));
      expect(json.containsKey('message'), isFalse);
      expect(json.containsKey('status'), isFalse);

      final restored = PendingThreeDGenerationPointer.fromJson(json);
      expect(restored?.designId, 'design-789');
      expect(restored?.jobId, 'job-999');
      expect(restored?.requestedImageSource, 'https://example.com/image.png');
    });
  });
}
