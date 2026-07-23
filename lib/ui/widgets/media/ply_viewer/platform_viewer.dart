import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../../../services/model_cache_service.dart';

class PlatformViewer {
  static const String _viewerHtmlAssetPath = 'assets/ply_viewer.html';
  static final Future<String> _viewerHtmlFuture = rootBundle.loadString(
    _viewerHtmlAssetPath,
  );
  static const Duration _readyTimeout = Duration(seconds: 8);
  static const Duration _modelLoadTimeout = Duration(seconds: 45);
  static final bool _enableVerboseLogs = kDebugMode;
  static final Set<Factory<OneSequenceGestureRecognizer>>
      _webViewGestureRecognizers = <Factory<OneSequenceGestureRecognizer>>{
    Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
  };

  final String filePath;
  final Color backgroundColor;
  final bool safeMode;
  final VoidCallback onLoaded;
  final void Function(int) onProgress;
  final void Function(String) onError;
  final VoidCallback onParsing;

  WebViewController? _controller;
  HttpServer? _server;
  int _serverPort = 0;
  String? _resolvedModelRoutePath;
  final UniqueKey _webViewKey = UniqueKey();
  bool _jsReady = false;
  double _currentBottomInset = 0;
  Size _currentViewport = Size.zero;
  Timer? _readyTimer;
  Timer? _modelLoadTimer;
  Timer? _viewportRefreshTimer;
  bool _loadTriggered = false;
  bool _didNotifyLoaded = false;
  bool _didNotifyError = false;
  bool _isDisposed = false;

  PlatformViewer({
    required this.filePath,
    required this.backgroundColor,
    this.safeMode = false,
    required this.onLoaded,
    required this.onProgress,
    required this.onError,
    required this.onParsing,
  });

  void _log(String message) {
    if (_enableVerboseLogs) {
      debugPrint(message);
    }
  }

  void init() {
    _startServerAndLoad();
  }

  void dispose() {
    _isDisposed = true;
    _readyTimer?.cancel();
    _modelLoadTimer?.cancel();
    _viewportRefreshTimer?.cancel();
    if (_controller != null) {
      unawaited(
        _controller!
            .runJavaScript('if(window.disposeViewer) window.disposeViewer();')
            .catchError((_) {}),
      );
    }
    _server?.close(force: true);
  }

  void updateBottomInset(double inset) {
    if (_currentBottomInset == inset) {
      return;
    }

    _currentBottomInset = inset;
    if (_jsReady && _controller != null) {
      _controller!.runJavaScript(
        'if(window.setBottomInset) window.setBottomInset($inset);',
      );
    }
  }

  void updateViewport(Size viewport, {bool force = false}) {
    if (!viewport.width.isFinite ||
        !viewport.height.isFinite ||
        viewport.width <= 0 ||
        viewport.height <= 0) {
      return;
    }

    final changed = (_currentViewport.width - viewport.width).abs() > 1 ||
        (_currentViewport.height - viewport.height).abs() > 1;
    if (!force && !changed) {
      return;
    }

    _currentViewport = viewport;
    refreshViewport(force: true);
  }

  void refreshViewport({
    bool force = false,
    Duration delay = Duration.zero,
  }) {
    if (!force &&
        (_currentViewport.width <= 0 || _currentViewport.height <= 0)) {
      return;
    }

    _viewportRefreshTimer?.cancel();
    if (delay == Duration.zero) {
      _syncViewportToWebView();
      return;
    }

    _viewportRefreshTimer = Timer(delay, _syncViewportToWebView);
  }

  Widget buildView(BuildContext context) {
    if (_controller == null) {
      return const SizedBox.shrink();
    }

    return WebViewWidget(
      key: _webViewKey,
      controller: _controller!,
      gestureRecognizers: _webViewGestureRecognizers,
    );
  }

  Future<void> zoomIn() async {
    if (_controller == null) {
      return;
    }

    await _controller!.runJavaScript('window.zoomBy && window.zoomBy(0.75);');
  }

  Future<void> zoomOut() async {
    if (_controller == null) {
      return;
    }

    await _controller!.runJavaScript('window.zoomBy && window.zoomBy(1.35);');
  }

  Future<void> toggleLookInside() async {
    if (_controller == null) {
      return;
    }

    await _controller!.runJavaScript(
      'window.toggleLookInside && window.toggleLookInside();',
    );
  }

  Future<void> _startServerAndLoad() async {
    try {
      final preparedPath = await ModelCacheService.prepareForUse(filePath);
      if (_isDisposed) {
        return;
      }
      final isRemote = preparedPath.startsWith('http');
      _log(
        '[PlyViewer] setup source=$filePath prepared=$preparedPath isRemote=$isRemote',
      );
      final modelPath = _resolveModelRoutePath(
        originalPath: filePath,
        preparedPath: preparedPath,
      );
      _resolvedModelRoutePath = modelPath;
      final viewerHtml = await _viewerHtmlFuture;
      if (_isDisposed) {
        return;
      }

      File? localFile;
      if (!isRemote) {
        localFile = File(preparedPath);
        if (!await localFile.exists()) {
          throw Exception('File not found: $preparedPath');
        }
        final localSize = await localFile.length();
        _log(
          '[PlyViewer] local model resolved path=${localFile.path} bytes=$localSize route=$modelPath',
        );
      }

      Response handler(Request request) {
        final path = request.url.path;

        final headers = {
          'Access-Control-Allow-Origin': '*',
          'Cache-Control': 'public, max-age=3600',
        };

        if (path == '' || path == 'index.html') {
          return _serveHtml(headers, viewerHtml);
        }

        if (path == modelPath) {
          final requestRange = request.headers[HttpHeaders.rangeHeader];
          _log(
            '[PlyViewer][proxy] request path=$path method=${request.method} '
            'range=${requestRange ?? 'none'} source=${isRemote ? preparedPath : localFile!.path}',
          );
          if (isRemote) {
            return _serveRemoteFile(request, preparedPath);
          }

          return _serveLocalFile(localFile!, headers);
        }

        return Response.notFound('Not found');
      }

      _server = await shelf_io.serve(handler, InternetAddress.loopbackIPv4, 0);
      _serverPort = _server!.port;

      _initWebView('http://localhost:$_serverPort/index.html');
    } catch (e) {
      _notifyError('Setup Error: $e');
    }
  }

  Response _serveHtml(Map<String, String> baseHeaders, String html) {
    final headers = Map<String, String>.from(baseHeaders);
    headers['content-type'] = 'text/html';
    return Response.ok(html, headers: headers);
  }

  Response _serveLocalFile(File file, Map<String, String> baseHeaders) {
    final stat = file.statSync();
    final headers = Map<String, String>.from(baseHeaders);
    headers['content-type'] = _contentTypeForPath(file.path);
    headers['content-length'] = stat.size.toString();

    return Response.ok(file.openRead(), headers: headers);
  }

  Response _serveRemoteFile(Request incomingRequest, String url) {
    return Response.ok(
      () async* {
        final parsedUri = Uri.parse(url);
        final rangeHeader = incomingRequest.headers[HttpHeaders.rangeHeader];
        _log(
          '[PlyViewer][proxy] remote fetch start url=$url '
          'range=${rangeHeader ?? 'none'}',
        );

        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 12);
        try {
          final request = await client.getUrl(parsedUri);
          request.headers.set(
            HttpHeaders.userAgentHeader,
            'Mozilla/5.0 (Flutter; Dart)',
          );
          if (rangeHeader != null && rangeHeader.isNotEmpty) {
            request.headers.set(HttpHeaders.rangeHeader, rangeHeader);
          }
          final response = await request.close();
          _log(
            '[PlyViewer][proxy] remote fetch response url=$url '
            'status=${response.statusCode} contentLength=${response.contentLength}',
          );
          if (response.statusCode < 200 || response.statusCode >= 300) {
            throw HttpException(
              'Remote model fetch failed (${response.statusCode})',
              uri: parsedUri,
            );
          }

          var streamedBytes = 0;
          await for (final chunk in response) {
            streamedBytes += chunk.length;
            yield chunk;
          }
          _log(
            '[PlyViewer][proxy] remote fetch complete url=$url '
            'streamedBytes=$streamedBytes',
          );
        } catch (error) {
          _log('[PlyViewer][proxy] remote fetch failed url=$url: $error');
          rethrow;
        } finally {
          client.close(force: true);
        }
      }(),
      headers: {
        'content-type': _contentTypeForPath(url),
        'Access-Control-Allow-Origin': '*',
      },
    );
  }

  String _modelRoutePath(String path) {
    final lower = _pathWithoutQuery(path).toLowerCase();
    if (lower.endsWith('.spz')) {
      return 'model.spz';
    }
    if (lower.endsWith('.glb')) {
      return 'model.glb';
    }
    if (lower.endsWith('.gltf')) {
      return 'model.gltf';
    }
    return 'model.ply';
  }

  String _resolveModelRoutePath({
    required String originalPath,
    required String preparedPath,
  }) {
    final fromOriginal = _modelRoutePath(originalPath);
    if (fromOriginal != 'model.ply') {
      return fromOriginal;
    }
    return _modelRoutePath(preparedPath);
  }

  String _contentTypeForPath(String path) {
    final lower = _pathWithoutQuery(path).toLowerCase();
    if (lower.endsWith('.spz')) {
      return 'application/octet-stream';
    }
    if (lower.endsWith('.glb')) {
      return 'model/gltf-binary';
    }
    if (lower.endsWith('.gltf')) {
      return 'model/gltf+json';
    }
    return 'application/octet-stream';
  }

  void _initWebView(String initialUrl) {
    late final PlatformWebViewControllerCreationParams params;
    _jsReady = false;
    _loadTriggered = false;
    _didNotifyLoaded = false;
    _didNotifyError = false;

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      WebViewPlatform.instance ??= WebKitWebViewPlatform();
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      WebViewPlatform.instance ??= AndroidWebViewPlatform();
      params = AndroidWebViewControllerCreationParams();
    } else {
      params = const PlatformWebViewControllerCreationParams();
    }

    final controller = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(backgroundColor)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => _armReadyTimeout(),
          onPageFinished: (_) => _armReadyTimeout(),
          onWebResourceError: (error) {
            _log('PlyViewer WebView error: ${error.description}');
            _handleWebResourceError(error);
          },
        ),
      )
      ..addJavaScriptChannel(
        'Flutter',
        onMessageReceived: (message) => _handleJsMessage(message.message),
      )
      ..loadRequest(Uri.parse(initialUrl));

    _controller = controller;
    _armReadyTimeout();
  }

  void _triggerJsLoad() {
    if (_controller == null || !_jsReady || _loadTriggered || _didNotifyError) {
      return;
    }
    _loadTriggered = true;

    final modelPath =
        _resolvedModelRoutePath ??
        _resolveModelRoutePath(originalPath: filePath, preparedPath: filePath);
    final localModelUrl = 'http://localhost:$_serverPort/$modelPath';
    final colorHex =
        '#${backgroundColor.toARGB32().toRadixString(16).substring(2)}';
    final themeMode = backgroundColor.computeLuminance() < 0.5
        ? 'dark'
        : 'light';
    final jsSafeModelUrl = jsonEncode(localModelUrl);
    final jsSafeColorHex = jsonEncode(colorHex);
    final jsSafeThemeMode = jsonEncode(themeMode);
    final jsSafeRenderProfile = jsonEncode(safeMode ? 'safe' : 'normal');

    _log(
      '[PlyViewer] loading route=$modelPath source=$filePath via $localModelUrl',
    );

    _controller!.runJavaScript(
      'if(window.setRenderProfile) window.setRenderProfile($jsSafeRenderProfile);',
    );
    _controller!.runJavaScript('setUiTheme($jsSafeThemeMode)');
    _controller!.runJavaScript('setBackgroundColor($jsSafeColorHex)');
    _controller!.runJavaScript('loadFromUrl($jsSafeModelUrl)');
    _controller!.runJavaScript(
      'if(window.setBottomInset) window.setBottomInset($_currentBottomInset);',
    );
    refreshViewport(delay: const Duration(milliseconds: 16));
    _armModelLoadTimeout();
  }

  void _syncViewportToWebView() {
    if (_controller == null ||
        !_jsReady ||
        _isDisposed ||
        _currentViewport.width <= 0 ||
        _currentViewport.height <= 0) {
      return;
    }

    final width = _currentViewport.width.toStringAsFixed(1);
    final height = _currentViewport.height.toStringAsFixed(1);
    _log('[PlyViewer] syncing viewport ${width}x$height');
    unawaited(
      _controller!
          .runJavaScript(
            'if(window.forceViewerResize) window.forceViewerResize($width, $height);'
            'window.dispatchEvent(new Event("resize"));',
          )
          .catchError((_) {}),
    );
  }

  String _pathWithoutQuery(String path) {
    final uri = Uri.tryParse(path);
    return uri?.path ?? path;
  }

  void _handleJsMessage(String message) {
    if (message.startsWith('diag:')) {
      _log('[PlyViewer][diag] ${message.substring(5)}');
      return;
    }

    if (message.startsWith('gesture:')) {
      _log('[PlyViewer][gesture] ${message.substring(8)}');
      return;
    }

    if (message == 'ready') {
      _jsReady = true;
      _readyTimer?.cancel();
      _triggerJsLoad();
      return;
    }

    if (message == 'parsing') {
      onParsing();
      return;
    }

    if (message == 'loaded') {
      _notifyLoaded();
      return;
    }

    if (message.startsWith('progress:')) {
      final progressStr = message.split(':')[1];
      final progress = int.tryParse(progressStr) ?? 0;
      onProgress(progress);
      return;
    }

    if (message.startsWith('error:')) {
      _notifyError(message.substring(6));
    }
  }

  void _armReadyTimeout() {
    if (_didNotifyError || _jsReady) {
      return;
    }
    _readyTimer?.cancel();
    _readyTimer = Timer(_readyTimeout, () {
      if (_jsReady || _didNotifyError || _isDisposed) {
        return;
      }
      _notifyError(
        'Viewer initialization timed out. Check your internet connection and retry.',
      );
    });
  }

  void _armModelLoadTimeout() {
    if (_didNotifyError || _didNotifyLoaded) {
      return;
    }
    _modelLoadTimer?.cancel();
    _modelLoadTimer = Timer(_modelLoadTimeout, () {
      if (_didNotifyLoaded || _didNotifyError || _isDisposed) {
        return;
      }
      _notifyError(
        '3D model load timed out. Check your connection and try again.',
      );
    });
  }

  void _handleWebResourceError(WebResourceError error) {
    if (_didNotifyError || _isDisposed) {
      return;
    }
    if (!_isMainFrameError(error) && !_jsReady) {
      return;
    }
    final description = error.description.trim();
    if (description.isEmpty) {
      return;
    }
    _notifyError(description);
  }

  void _notifyLoaded() {
    if (_didNotifyLoaded || _didNotifyError || _isDisposed) {
      return;
    }
    _didNotifyLoaded = true;
    _readyTimer?.cancel();
    _modelLoadTimer?.cancel();
    _log('[PlyViewer] model marked loaded');
    refreshViewport(delay: const Duration(milliseconds: 80));
    onLoaded();
  }

  void _notifyError(String message) {
    if (_didNotifyError || _isDisposed) {
      return;
    }
    _didNotifyError = true;
    _readyTimer?.cancel();
    _modelLoadTimer?.cancel();
    final normalized = _normalizeErrorMessage(message);
    debugPrint('[PlyViewer] model error=$normalized raw=$message');
    onError(normalized);
  }

  String _normalizeErrorMessage(String message) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      return 'Unable to load 3D viewer.';
    }

    final lower = trimmed.toLowerCase();
    if (lower.contains('net::err_internet_disconnected') ||
        lower.contains('unknownhostexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('unable to resolve host')) {
      return 'No internet connection. Reconnect and tap Retry.';
    }
    if (lower.contains('timed out')) {
      return '3D loading timed out. Tap Retry.';
    }

    return trimmed;
  }

  bool _isMainFrameError(WebResourceError error) {
    try {
      final dynamic value = (error as dynamic).isForMainFrame;
      return value is bool ? value : true;
    } catch (_) {
      return true;
    }
  }
}
