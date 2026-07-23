import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Persists the room photo captured at scan time to local disk, keyed by
/// design id.
///
/// The tracking screen needs this photo to render its hero preview, but the
/// backend only surfaces a source image URL once generation has progressed
/// far enough to have uploaded/processed it (sometimes never, for the
/// design's own "before" photo — only furniture and 3D source images are
/// guaranteed). Without a local copy, recreating the tracking screen (e.g.
/// backgrounding the app and reopening a pending design from Home) has
/// nothing to show until — or unless — the backend catches up.
class OriginalRoomImageCache {
  OriginalRoomImageCache._();

  static Future<File> _fileFor(String designId) async {
    final dir = await getTemporaryDirectory();
    final subDir = Directory('${dir.path}/original_room_images');
    if (!await subDir.exists()) {
      await subDir.create(recursive: true);
    }
    return File('${subDir.path}/$designId.jpg');
  }

  static Future<void> save(String designId, Uint8List bytes) async {
    final trimmedId = designId.trim();
    if (trimmedId.isEmpty || bytes.isEmpty) return;
    try {
      final file = await _fileFor(trimmedId);
      await file.writeAsBytes(bytes, flush: true);
    } catch (_) {
      // Best-effort local cache; the tracking screen falls back to the
      // backend source image URL (or a placeholder) if this fails.
    }
  }

  static Future<Uint8List?> read(String designId) async {
    final trimmedId = designId.trim();
    if (trimmedId.isEmpty) return null;
    try {
      final file = await _fileFor(trimmedId);
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  static Future<void> delete(String designId) async {
    final trimmedId = designId.trim();
    if (trimmedId.isEmpty) return;
    try {
      final file = await _fileFor(trimmedId);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
