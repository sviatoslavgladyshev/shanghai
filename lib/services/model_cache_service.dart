import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';

class ModelCacheService {
  ModelCacheService._();

  static final Map<String, Future<String?>> _inFlight = {};
  static final Map<String, String> _resolvedPaths = {};

  static String? cachedPathFor(String? path) {
    if (path == null || path.isEmpty) {
      return null;
    }
    if (!_isRemote(path)) {
      return path;
    }

    final cachedPath = _resolvedPaths[path];
    if (cachedPath == null) {
      return null;
    }

    final file = File(cachedPath);
    if (!file.existsSync()) {
      _resolvedPaths.remove(path);
      return null;
    }

    return cachedPath;
  }

  static Future<String> prepareForUse(String path) async {
    if (!_isRemote(path)) {
      return path;
    }

    final cachedPath = cachedPathFor(path);
    if (cachedPath != null) {
      return cachedPath;
    }

    final existingTask = _inFlight[path];
    if (existingTask != null) {
      return await existingTask ?? path;
    }

    unawaited(warmUp(path));
    return path;
  }

  static Future<String?> warmUp(String? path) async {
    if (path == null || path.isEmpty) {
      return null;
    }
    if (!_isRemote(path)) {
      return path;
    }

    final cachedPath = cachedPathFor(path);
    if (cachedPath != null) {
      return cachedPath;
    }

    final task = _inFlight.putIfAbsent(path, () => _downloadToCache(path));
    final resolvedPath = await task;
    if (resolvedPath != null && resolvedPath.isNotEmpty) {
      _resolvedPaths[path] = resolvedPath;
    }
    return resolvedPath;
  }

  static Future<String?> _downloadToCache(String url) async {
    HttpClient? client;
    IOSink? sink;

    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory('${tempDir.path}/ateno_model_cache');
      if (!cacheDir.existsSync()) {
        await cacheDir.create(recursive: true);
      }

      final extension = _pathExtension(url);
      final file = File('${cacheDir.path}/${_stableHash(url)}$extension');
      if (await file.exists() && await file.length() > 0) {
        return file.path;
      }

      final partialFile = File('${file.path}.part');
      if (await partialFile.exists()) {
        await partialFile.delete();
      }

      client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Flutter; Dart)',
      );
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Model download failed with ${response.statusCode}',
          uri: Uri.parse(url),
        );
      }

      sink = partialFile.openWrite();
      await response.forEach(sink.add);
      await sink.flush();
      await sink.close();
      sink = null;

      if (await file.exists()) {
        await file.delete();
      }
      await partialFile.rename(file.path);
      return file.path;
    } catch (e) {
      debugPrint('[ModelCacheService] warmup failed for $url: $e');
      return null;
    } finally {
      await sink?.close();
      client?.close(force: true);
      _inFlight.remove(url);
    }
  }

  static bool _isRemote(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  static String _pathExtension(String url) {
    final path = Uri.tryParse(url)?.path ?? url;
    final lastDot = path.lastIndexOf('.');
    if (lastDot == -1) {
      return '.bin';
    }
    return path.substring(lastDot);
  }

  static String _stableHash(String value) {
    var hash = 0xcbf29ce484222325;
    for (final codeUnit in value.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x100000001b3) & 0x7fffffffffffffff;
    }
    return hash.toRadixString(16);
  }
}
