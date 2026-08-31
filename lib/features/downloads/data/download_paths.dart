import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Resolves the app's downloads directory (created lazily).
///
/// [DownloadItem.filePath] stores a relative file name; call [resolve] to get
/// the absolute path.
class DownloadsPaths {
  static Directory? _dir;

  static Future<Directory> directory() async {
    if (_dir != null) return _dir!;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'SafiTube', 'Downloads'));
    await dir.create(recursive: true);
    _dir = dir;
    return dir;
  }

  static Future<String> resolve(String relativePath) async {
    return p.join((await directory()).path, relativePath);
  }
}