import 'dart:io';

import 'package:app/import/media_analyzer.dart';
import 'package:app/import/media_store.dart';
import 'package:path/path.dart' as p;

const int FILMSTRIP_FRAME_COUNT = 12;

/// Frame height in device pixels; the strip shows about 56 logical px on a ~2.6x screen.
const int FILMSTRIP_HEIGHT_PX = 160;

/// Names the finished strip's settings, then its frames; written last, so a strip cut short
/// isn't reused.
const String FILMSTRIP_INDEX_FILENAME = '.frames';

/// The index's first line; a strip made with other settings is made again.
const String FILMSTRIP_INDEX_HEADER = 'frames=$FILMSTRIP_FRAME_COUNT height=$FILMSTRIP_HEIGHT_PX';

/// Filmstrip frames per item, made once by the analyzer and kept with the item's media.
class FilmstripCache {
  FilmstripCache(this._analyzer, this._store);

  final MediaAnalyzer _analyzer;
  final MediaStore _store;

  /// Strips being made, by item key; a second request waits for the same run instead of
  /// writing the same frames at the same time.
  final Map<String, Future<List<String>>> _inFlight = <String, Future<List<String>>>{};

  /// Frame paths in time order; throws [MediaAnalysisException] when no strip can be made.
  Future<List<String>> framesFor(String key, String videoPath) {
    final running = _inFlight[key];
    if (running != null) {
      return running;
    }
    final request = _load(key, videoPath);
    _inFlight[key] = request;
    // Failures are not kept: the next request tries again.
    return request.whenComplete(() => _inFlight.remove(key));
  }

  Future<List<String>> _load(String key, String videoPath) async {
    final folder = _store.filmstripDirFor(key);
    final index = File(p.join(folder, FILMSTRIP_INDEX_FILENAME));
    final cached = await _cachedFrames(folder, index);
    if (cached != null) {
      return cached;
    }
    if (await index.exists()) {
      // A stale index must not vouch for frames that are about to be rewritten.
      await index.delete();
    }
    final frames = await _analyzer.filmstrip(
      videoPath,
      count: FILMSTRIP_FRAME_COUNT,
      heightPx: FILMSTRIP_HEIGHT_PX,
      outDir: folder,
    );
    await index.writeAsString(
      <String>[FILMSTRIP_INDEX_HEADER, ...frames.map(p.basename)].join('\n'),
    );
    return frames;
  }

  /// Null unless the index was made with today's settings and every frame it names is there.
  Future<List<String>?> _cachedFrames(String folder, File index) async {
    if (!await index.exists()) {
      return null;
    }
    final lines = (await index.readAsString()).split('\n');
    if (lines.first != FILMSTRIP_INDEX_HEADER) {
      return null;
    }
    final names = lines.skip(1).where((name) => name.isNotEmpty);
    final frames = <String>[for (final name in names) p.join(folder, name)];
    for (final frame in frames) {
      if (!await File(frame).exists()) {
        return null;
      }
    }
    return frames.isEmpty ? null : frames;
  }
}
