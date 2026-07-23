import 'dart:async';

import 'package:flutter/widgets.dart';

import 'error_view.dart';
import 'loading_spinner.dart';
import 'platform_viewer.dart';

class PlyViewer extends StatefulWidget {
  final String filePath;
  final Color backgroundColor;

  const PlyViewer({
    super.key,
    required this.filePath,
    required this.backgroundColor,
  });

  @override
  State<PlyViewer> createState() => _PlyViewerState();
}

class _PlyViewerState extends State<PlyViewer>
    with SingleTickerProviderStateMixin {
  late PlatformViewer _platformViewer;
  bool _isLoading = true;
  String? _errorMessage;
  bool _didAutoRetryContextLoss = false;
  bool _safeMode = false;
  late AnimationController _spinnerController;
  Size _lastViewportSize = Size.zero;
  bool? _lastIsLandscape;
  Timer? _orientationSettleTimer;

  @override
  void initState() {
    super.initState();

    _spinnerController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();

    _platformViewer = _createPlatformViewer();
    _platformViewer.init();
  }

  PlatformViewer _createPlatformViewer() {
    return PlatformViewer(
      filePath: widget.filePath,
      backgroundColor: widget.backgroundColor,
      safeMode: _safeMode,
      onLoaded: () {
        _platformViewer.refreshViewport(delay: const Duration(milliseconds: 80));
        if (mounted) {
          setState(() {
            _isLoading = false;
            _errorMessage = null;
          });
        }
      },
      onProgress: (_) {},
      onError: (error) {
        if (!_didAutoRetryContextLoss && _looksLikeContextLoss(error)) {
          _didAutoRetryContextLoss = true;
          _safeMode = true;
          _resetViewer(resetContextRetry: false);
          return;
        }
        if (mounted) {
          setState(() {
            _errorMessage = error.trim().isEmpty
                ? 'Unable to load 3D model.'
                : error;
            _isLoading = false;
          });
        }
      },
      onParsing: () {},
    );
  }

  bool _looksLikeContextLoss(String error) {
    final lower = error.toLowerCase();
    return lower.contains('context lost') ||
        lower.contains('context_lost') ||
        lower.contains('webgl');
  }

  void _resetViewer({bool resetContextRetry = true}) {
    _platformViewer.dispose();
    _platformViewer = _createPlatformViewer();
    if (resetContextRetry) {
      _didAutoRetryContextLoss = false;
    }
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    _platformViewer.init();
  }

  @override
  void didUpdateWidget(covariant PlyViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filePath == widget.filePath &&
        oldWidget.backgroundColor == widget.backgroundColor) {
      return;
    }

    _safeMode = false;
    _resetViewer();
  }

  @override
  void dispose() {
    _orientationSettleTimer?.cancel();
    _platformViewer.dispose();
    _spinnerController.dispose();
    super.dispose();
  }

  void _syncViewport(Size viewport) {
    if (!viewport.width.isFinite ||
        !viewport.height.isFinite ||
        viewport.width <= 0 ||
        viewport.height <= 0) {
      return;
    }

    final sizeChanged = (_lastViewportSize.width - viewport.width).abs() > 1 ||
        (_lastViewportSize.height - viewport.height).abs() > 1;
    final isLandscape = viewport.width > viewport.height;
    final orientationChanged = _lastIsLandscape != null &&
        _lastIsLandscape != isLandscape;

    if (!sizeChanged && !orientationChanged) {
      return;
    }

    _lastViewportSize = viewport;
    _lastIsLandscape = isLandscape;
    _platformViewer.updateViewport(viewport);

    if (orientationChanged) {
      _orientationSettleTimer?.cancel();
      _orientationSettleTimer = Timer(
        const Duration(milliseconds: 180),
        () => _platformViewer.refreshViewport(force: true),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    _platformViewer.updateBottomInset(bottomInset);
    return LayoutBuilder(
      builder: (context, constraints) {
        _syncViewport(constraints.biggest);
        return Container(
          color: widget.backgroundColor,
          child: Stack(
            children: [
              Positioned.fill(child: _platformViewer.buildView(context)),
              if (_isLoading && _errorMessage == null)
                PlyViewerLoadingSpinner(animation: _spinnerController),
              if (_errorMessage != null)
                PlyViewerErrorView(
                  message: _errorMessage!,
                  onRetry: _resetViewer,
                ),
            ],
          ),
        );
      },
    );
  }
}
