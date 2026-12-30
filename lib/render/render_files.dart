import 'dart:io';

import 'package:path/path.dart' as p;

/// Folder under the app's documents directory that holds the rendered month videos.
const String RENDERS_FOLDER = 'renders';

/// Appended to the output path while the renderer writes, so a killed render never leaves a
/// truncated file under the finished name.
const String PARTIAL_RENDER_SUFFIX = '.part';

/// Where rendered month videos live, and clearing the way for a new one.
class RenderFiles {
  const RenderFiles(this._documents);

  final Directory _documents;

  /// Each month gets its own folder: two children's names can sanitize to the same file name.
  /// [fileName] must already be safe as a single path segment (see `videoFileName`).
  String pathFor(int monthId, String fileName) {
    return p.join(_documents.path, RENDERS_FOLDER, '$monthId', fileName);
  }

  /// Where the renderer writes until [publish] moves the finished video to [outputPath].
  String partPathFor(String outputPath) => '$outputPath$PARTIAL_RENDER_SUFFIX';

  Future<bool> exists(String path) => File(path).exists();

  /// Creates the folder for [outputPath] and deletes earlier renders of the month: the file at
  /// [outputPath], a partial one from an interrupted render, and the one at [previousPath], which
  /// differs after a rename or locale change. Renders are large, so none may stay behind.
  Future<void> prepare(String outputPath, {String? previousPath}) async {
    await Directory(p.dirname(outputPath)).create(recursive: true);
    for (final path in <String>{outputPath, partPathFor(outputPath), ?previousPath}) {
      try {
        await File(path).delete();
      } on PathNotFoundException {
        // Nothing rendered there (any more).
      }
    }
  }

  /// Gives the finished partial render its real name; a rename within a folder is atomic.
  Future<void> publish(String outputPath) async {
    await File(partPathFor(outputPath)).rename(outputPath);
  }

  /// Deletes what a crash or an interrupted delete can leave in `renders/`: the folders of
  /// months that are done or gone, and in an open month's folder every file but the render its
  /// row points at in [openMonthRenders]: partial renders, and a render an action freed whose
  /// undo window a killed process never released. Folders not named after a month are left
  /// alone. Call at startup only, before any render can start writing a partial file.
  Future<void> sweep({required Map<int, String?> openMonthRenders}) async {
    final renders = Directory(p.join(_documents.path, RENDERS_FOLDER));
    if (!await renders.exists()) {
      return;
    }
    await for (final entity in renders.list()) {
      final monthId = int.tryParse(p.basename(entity.path));
      if (entity is! Directory || monthId == null) {
        continue;
      }
      if (openMonthRenders.containsKey(monthId)) {
        await _deleteAllBut(entity, openMonthRenders[monthId]);
      } else {
        await entity.delete(recursive: true);
      }
    }
  }

  Future<void> _deleteAllBut(Directory monthFolder, String? render) async {
    await for (final entity in monthFolder.list()) {
      if (entity is File && (render == null || !p.equals(entity.path, render))) {
        await entity.delete();
      }
    }
  }
}
