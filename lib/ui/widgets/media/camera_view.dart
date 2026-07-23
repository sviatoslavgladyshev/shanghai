import 'dart:async';
import 'dart:io';
import 'dart:ui' show ImageFilter;
import 'package:camerawesome/camerawesome_plugin.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import '../../../core/theme/theme.dart';
import '../../../config/dev_preview.dart';
import '../../../core/utils/status_bar.dart';
import '../buttons/liquid_glass_cta_button.dart';
import 'mock_camera.dart';

part 'camera_view_overlays.dart';

/// Full-screen camera view using the camerawesome package.
/// Falls back to [MockCameraView] when the camera is unavailable (e.g. simulator).
class CameraView extends StatefulWidget {
  /// Called after a photo is captured, with the raw JPEG bytes.
  final Future<void> Function(Uint8List imageBytes) onCapture;

  /// Fallback called when running on a device/simulator without a camera.
  final Future<void> Function()? onCaptureMock;

  const CameraView({super.key, required this.onCapture, this.onCaptureMock});

  @override
  State<CameraView> createState() => _CameraViewState();
}

enum _Status { checking, ready, fallback }

class _CameraViewState extends State<CameraView> with WidgetsBindingObserver {
  static const Duration _uiTransitionDuration = Duration(milliseconds: 320);
  static const String _devPreviewSampleImageAsset =
      'sample_data/test_image2.jpeg';

  final TransformationController _previewTransformController =
      TransformationController();
  _Status _status = _Status.checking;
  bool _isCapturing = false;
  bool _isConfirming = false;
  Uint8List? _pendingImageBytes;
  SensorDeviceData? _sensorDeviceData;
  bool _isLoadingSensorData = false;
  double? _minZoom;
  double? _maxZoom;
  bool _isLoadingZoomRange = false;
  String? _defaultBackSensorId;
  SensorType _defaultBackSensorType = SensorType.wideAngle;
  String? _captureHint;
  bool _cameraActive = true;
  StreamSubscription<CameraOrientations>? _orientationSub;
  CameraOrientations? _nativeOrientation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_lockUiOrientationToPortrait());
    if (_shouldUseMockCameraImmediately) {
      _status = _Status.fallback;
    } else {
      _checkCamera();
    }
  }

  @override
  void dispose() {
    _orientationSub?.cancel();
    _previewTransformController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    // Do NOT restore orientations here. CameraView is embedded inside
    // ScanFlowScreen which owns the portrait lock for the entire scan
    // lifecycle. Restoring orientations from inside the camera widget would
    // unlock what the parent locked, making subsequent scan-flow steps
    // (tracking, submission) rotate horizontal.
    super.dispose();
  }

  Future<void> _lockUiOrientationToPortrait() async {
    try {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    } catch (_) {}
  }

  void _resetPreviewTransform() {
    _previewTransformController.value = Matrix4.identity();
  }

  void _ensureNativeOrientationListener() {
    if (_orientationSub != null) {
      return;
    }
    final nativeOrientationStream = CamerawesomePlugin.getNativeOrientation();
    if (nativeOrientationStream == null) {
      return;
    }
    _orientationSub = nativeOrientationStream.listen((orientation) {
      if (!mounted) return;
      setState(() => _nativeOrientation = orientation);
    }, onError: (_) {});
  }

  bool _isLandscapeOrientation(CameraOrientations? orientation) {
    return orientation == CameraOrientations.landscape_left ||
        orientation == CameraOrientations.landscape_right;
  }

  bool get _shouldUseMockCameraImmediately => devPreviewSkipCamera;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;

    if (state == AppLifecycleState.resumed) {
      if (!_cameraActive) {
        setState(() => _cameraActive = true);
        if (_shouldUseMockCameraImmediately) {
          setState(() => _status = _Status.fallback);
        } else if (_status != _Status.ready) {
          _checkCamera();
        }
      }
      return;
    }

    // Pause camera-related streams whenever app is not actively resumed.
    if (_cameraActive) {
      setState(() => _cameraActive = false);
    }
  }

  Future<void> _checkCamera() async {
    try {
      final granted = await CamerawesomePlugin.checkAndRequestPermissions(
        false, // saveGpsLocation
        checkMicrophonePermissions: false,
        checkCameraPermissions: true,
      );
      if (mounted) {
        // Returns list of granted permissions; null or empty means denied/fallback
        final hasCam = granted?.isNotEmpty ?? false;
        setState(() => _status = hasCam ? _Status.ready : _Status.fallback);
      }
    } catch (_) {
      if (mounted) setState(() => _status = _Status.fallback);
    }
  }

  SaveConfig _buildSaveConfig() => SaveConfig.photo(
    pathBuilder: (sensors) async {
      final dir = await getTemporaryDirectory();
      final path =
          '${dir.path}/room_${DateTime.now().millisecondsSinceEpoch}.jpg';
      return SingleCaptureRequest(path, sensors.first);
    },
  );

  void _ensureSensorDataLoaded(CameraState state) {
    if (_sensorDeviceData != null || _isLoadingSensorData) return;
    _isLoadingSensorData = true;
    state
        .getSensors()
        .then((sensors) {
          if (!mounted) return;
          setState(() => _sensorDeviceData = sensors);
        })
        .catchError((_) {})
        .whenComplete(() => _isLoadingSensorData = false);
  }

  void _ensureZoomRangeLoaded() {
    if ((_minZoom != null && _maxZoom != null) || _isLoadingZoomRange) return;
    _isLoadingZoomRange = true;
    Future.wait<double?>([
          CamerawesomePlugin.getMinZoom(),
          CamerawesomePlugin.getMaxZoom(),
        ])
        .then((values) {
          if (!mounted) return;
          final min = values[0];
          final max = values[1];
          if (min == null || max == null) return;
          setState(() {
            _minZoom = min;
            _maxZoom = max;
          });
        })
        .catchError((_) {})
        .whenComplete(() => _isLoadingZoomRange = false);
  }

  bool get _supportsHalfZoomViaRange {
    final min = _minZoom;
    final max = _maxZoom;
    if (min == null || max == null) return false;
    return min < 1.0 && max > min;
  }

  bool _canShowHalfLens(CameraState state) {
    if (state.sensorConfig.sensors.isEmpty) return false;
    if (state.sensorConfig.sensors.first.position != SensorPosition.back) {
      return false;
    }
    return _sensorDeviceData?.ultraWideAngle != null ||
        _supportsHalfZoomViaRange;
  }

  void _rememberDefaultBackLens(CameraState state) {
    if (state.sensorConfig.sensors.isEmpty) return;
    final sensor = state.sensorConfig.sensors.first;
    if (sensor.position != SensorPosition.back) return;

    if (sensor.type != SensorType.ultraWideAngle && sensor.deviceId != null) {
      _defaultBackSensorId = sensor.deviceId;
      _defaultBackSensorType = sensor.type ?? SensorType.wideAngle;
    } else {
      _defaultBackSensorId ??= _sensorDeviceData?.wideAngle?.uid;
      if (_defaultBackSensorId != null &&
          _defaultBackSensorType == SensorType.unknown) {
        _defaultBackSensorType = SensorType.wideAngle;
      }
    }
  }

  Future<void> _selectLens(CameraState state, SensorType sensorType) async {
    final minZoom = _minZoom;
    final maxZoom = _maxZoom;
    final canUseZoomRange =
        minZoom != null && maxZoom != null && maxZoom > minZoom;

    if (sensorType == SensorType.ultraWideAngle) {
      final ultraWide = _sensorDeviceData?.ultraWideAngle;
      HapticFeedback.selectionClick();
      if (ultraWide != null) {
        state.setSensorType(0, SensorType.ultraWideAngle, ultraWide.uid);
        if (mounted) setState(() {});
        return;
      }
      if (!canUseZoomRange) return;
      final targetDisplayZoom = 0.5.clamp(minZoom, maxZoom);
      final normalized = ((targetDisplayZoom - minZoom) / (maxZoom - minZoom))
          .clamp(0.0, 1.0);
      await state.sensorConfig.setZoom(normalized);
      if (mounted) setState(() {});
      return;
    }

    final wide = _sensorDeviceData?.wideAngle;
    HapticFeedback.selectionClick();
    if (wide != null) {
      state.setSensorType(0, SensorType.wideAngle, wide.uid);
      if (mounted) setState(() {});
      return;
    }

    if (canUseZoomRange) {
      final targetDisplayZoom = 1.0.clamp(minZoom, maxZoom);
      final normalized = ((targetDisplayZoom - minZoom) / (maxZoom - minZoom))
          .clamp(0.0, 1.0);
      await state.sensorConfig.setZoom(normalized);
      if (mounted) setState(() {});
      return;
    }

    final fallbackDeviceId =
        _defaultBackSensorId ?? state.sensorConfig.sensors.first.deviceId;
    if (fallbackDeviceId == null) return;
    final fallbackType = _defaultBackSensorType == SensorType.unknown
        ? SensorType.wideAngle
        : _defaultBackSensorType;
    state.setSensorType(0, fallbackType, fallbackDeviceId);
    if (mounted) setState(() {});
  }

  Future<bool> _isLandscapeCapture(Uint8List bytes) async {
    try {
      final image = img.decodeImage(bytes);
      if (image == null) return true;
      final orientation = image.exif.imageIfd.orientation;
      final swapsWidthHeight =
          orientation != null && orientation >= 5 && orientation <= 8;
      final displayWidth = swapsWidthHeight ? image.height : image.width;
      final displayHeight = swapsWidthHeight ? image.width : image.height;
      return displayWidth >= displayHeight;
    } catch (_) {
      // If we can't decode dimensions, don't block the flow.
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_cameraActive) {
      return _buildLoading();
    }

    switch (_status) {
      case _Status.checking:
        return _buildLoading();
      case _Status.fallback:
        return MockCameraView(
          onCapture: _shouldUseMockCameraImmediately
              ? _captureDevPreviewSampleImage
              : widget.onCaptureMock ?? () async {},
        );
      case _Status.ready:
        return _buildCamera();
    }
  }

  Widget _buildLoading() {
    return Center(
      child: Text(
        'Initializing camera...',
        style: AppTextStyles.body.copyWith(
          color: AppColors.white.withValues(alpha: 0.7),
        ),
      ),
    );
  }

  void _retakePendingCapture() {
    HapticFeedback.lightImpact();
    _resetPreviewTransform();
    setState(() {
      _pendingImageBytes = null;
      _isConfirming = false;
      _captureHint = null;
    });
  }

  Future<void> _captureDevPreviewSampleImage() async {
    final assetBytes = await rootBundle.load(_devPreviewSampleImageAsset);
    final bytes = assetBytes.buffer.asUint8List(
      assetBytes.offsetInBytes,
      assetBytes.lengthInBytes,
    );
    debugPrint(
      '[CameraView] Mock camera capture using '
      '$_devPreviewSampleImageAsset (${bytes.length} bytes)',
    );
    await widget.onCapture(bytes);
  }

  Future<void> _confirmPendingCapture() async {
    final bytes = _pendingImageBytes;
    if (bytes == null) return;
    HapticFeedback.mediumImpact();
    setState(() => _isConfirming = true);
    try {
      await widget.onCapture(bytes);
    } catch (e) {
      debugPrint('[CameraView] Confirm capture error: $e');
      if (!mounted) return;
      setState(() => _isConfirming = false);
    }
  }

  void _startCapture(CameraState state) {
    HapticFeedback.mediumImpact();
    setState(() {
      _isCapturing = true;
      _captureHint = null;
    });
    state.when(onPhotoMode: (photoState) => photoState.takePhoto());
  }

  Widget _buildCamera() {
    return CameraAwesomeBuilder.custom(
      saveConfig: _buildSaveConfig(),
      onMediaCaptureEvent: (mediaCapture) async {
        if (mediaCapture.status == MediaCaptureStatus.success) {
          final req = mediaCapture.captureRequest;
          if (req is SingleCaptureRequest) {
            final path = req.path;
            if (path != null) {
              final bytes = await File(path).readAsBytes();
              final isLandscape = _isLandscapeOrientation(_nativeOrientation)
                  ? true
                  : await _isLandscapeCapture(bytes);
              if (mounted) {
                _resetPreviewTransform();
                setState(() {
                  _pendingImageBytes = isLandscape ? bytes : null;
                  _isCapturing = false;
                  _captureHint = isLandscape
                      ? null
                      : 'Rotate phone horizontally to take the photo.';
                });
              }
              if (!isLandscape) {
                HapticFeedback.vibrate();
              }
            }
          }
        } else if (mediaCapture.status == MediaCaptureStatus.failure) {
          if (mounted) {
            setState(() {
              _isCapturing = false;
              _pendingImageBytes = null;
              _captureHint = 'Capture failed. Try again.';
            });
          }
        }
      },
      builder: (CameraState state, AnalysisPreview preview) {
        _ensureNativeOrientationListener();
        _ensureSensorDataLoaded(state);
        _ensureZoomRangeLoaded();
        _rememberDefaultBackLens(state);
        final hasPendingCapture = _pendingImageBytes != null;
        final viewport = MediaQuery.sizeOf(context);
        final metrics = _CameraOverlayMetrics.fromViewport(viewport);
        final isLandscapeByNative = _isLandscapeOrientation(_nativeOrientation);
        final isLandscapeByViewport = viewport.width > viewport.height;
        final isLandscape = isLandscapeByNative || isLandscapeByViewport;
        final showRotateOverlay = !isLandscape && !hasPendingCapture;
        final orientationHint = showRotateOverlay
            ? 'Rotate phone horizontally to take the photo.'
            : null;
        final statusText = hasPendingCapture
            ? (_isConfirming ? 'Loading design...' : 'Review your photo')
            : (orientationHint ?? _captureHint ?? 'Frame your room');
        final selectedType =
            state.sensorConfig.sensors.first.type ?? SensorType.wideAngle;
        final hasUltraWideSensor = _sensorDeviceData?.ultraWideAngle != null;
        final minZoom = _minZoom;
        final maxZoom = _maxZoom;
        final canUseZoomRange =
            minZoom != null && maxZoom != null && maxZoom > minZoom;
        final currentDisplayZoom = canUseZoomRange
            ? ((maxZoom - minZoom) * state.sensorConfig.zoom) + minZoom
            : 1.0;
        final isHalfSelected = hasUltraWideSensor
            ? selectedType == SensorType.ultraWideAngle
            : currentDisplayZoom < 0.85;

        return StatusBar(
          brightness: hasPendingCapture ? Brightness.dark : Brightness.dark,
          color: hasPendingCapture ? AppColors.black : const Color(0x00000000),
          child: _CameraOverlayScaffold(
            transitionDuration: _uiTransitionDuration,
            metrics: metrics,
            hasPendingCapture: hasPendingCapture,
            pendingImageBytes: _pendingImageBytes,
            previewTransformController: _previewTransformController,
            isCapturing: _isCapturing,
            isConfirming: _isConfirming,
            showRotateOverlay: showRotateOverlay,
            statusText: statusText,
            canShowLensSelector: _canShowHalfLens(state),
            isHalfLensSelected: isHalfSelected,
            onSelectHalfLens: () =>
                _selectLens(state, SensorType.ultraWideAngle),
            onSelectWideLens: () => _selectLens(state, SensorType.wideAngle),
            onRetake: _isConfirming ? null : _retakePendingCapture,
            onUsePhoto: _isConfirming ? null : _confirmPendingCapture,
            onCapture: _isCapturing ? null : () => _startCapture(state),
          ),
        );
      },
    );
  }
}
