import 'dart:io';

import 'package:app/domain/local_date.dart';
import 'package:app/domain/media_item.dart';
import 'package:app/import/media_analyzer.dart';
import 'package:app/import/media_store.dart';
import 'package:app/share/capture_time.dart';
import 'package:app/share/motion_photo.dart';
import 'package:app/share/share_source.dart';
import 'package:flutter/foundation.dart';

/// Why an item couldn't be added; the screen words it in the parent's language, and the
/// technical detail is only logged.
enum ImportFailureReason { unreadable, unanalyzable, unsavable, unsupported, noCaptureDate }

/// The still of a video feeds thumbnails and the day-editor preview.
const int STILL_HEIGHT_PX = 512;

const String _IMAGE_MIME_PREFIX = 'image/';
const String _VIDEO_MIME_PREFIX = 'video/';

/// Sharing apps send this, or nothing, when they don't know the type; the bytes decide then.
const String _UNKNOWN_MIME = 'application/octet-stream';
const int _HALF = 2;

/// An ISO media file (MP4, MOV, HEIF) starts with a box whose type `ftyp` is at bytes 4..8,
/// followed by the major brand at bytes 8..12.
const int _BOX_TYPE_OFFSET = 4;
const int _BRAND_OFFSET = 8;
const int _HEADER_BYTES = 12;
const String _FTYP = 'ftyp';

/// HEIF and AVIF images also start with `ftyp`; these brands make them still images.
const Set<String> _IMAGE_BRANDS = <String>{
  'heic',
  'heix',
  'heim',
  'heis',
  'hevc',
  'hevx',
  'mif1',
  'msf1',
  'avif',
  'avis',
};

/// A JPEG starts with the start-of-image marker FF D8.
const int _JPEG_SOI_FIRST = 0xFF;
const int _JPEG_SOI_SECOND = 0xD8;

class ImportProgress {
  const ImportProgress({
    required this.done,
    required this.total,
    required this.imported,
    required this.failed,
  });

  final int done;
  final int total;
  final List<MediaItem> imported;

  /// Items that couldn't be imported; the others were imported anyway.
  final List<ImportFailure> failed;
}

/// One shared item that couldn't be imported, and why.
class ImportFailure {
  const ImportFailure({required this.filename, required this.reason});

  final String filename;
  final ImportFailureReason reason;
}

/// Turns the items shared from Google Photos, the gallery, WhatsApp or another app into
/// [MediaItem]s on the device.
class ShareImporter {
  ShareImporter(this._source, this._analyzer, this._store, {this._offsetAt = deviceOffsetAt});

  final ShareSource _source;
  final MediaAnalyzer _analyzer;
  final MediaStore _store;

  /// Converts camera names in local time, and WhatsApp's date-only names, to UTC.
  final OffsetAt _offsetAt;

  /// Imports every shared item, reporting progress after each one. An item that can't be
  /// imported is reported in [ImportProgress.failed] and the import goes on.
  Stream<ImportProgress> import(List<Uri> uris) async* {
    final imported = <MediaItem>[];
    final failed = <ImportFailure>[];
    var done = 0;

    ImportProgress progress() {
      return ImportProgress(
        done: done,
        total: uris.length,
        imported: List<MediaItem>.unmodifiable(imported),
        failed: List<ImportFailure>.unmodifiable(failed),
      );
    }

    yield progress();
    for (var index = 0; index < uris.length; index++) {
      final uri = uris[index];
      var filename = _fallbackName(uri);
      try {
        final info = await _source.describe(uri);
        filename = info.displayName;
        imported.add(await _importOne(uri, index, info));
      } on _ItemFailure catch (error) {
        _logFailure(index, error.detail);
        failed.add(ImportFailure(filename: filename, reason: error.reason));
      } on ShareStorageFullException catch (error) {
        _logFailure(index, error.message);
        failed.add(ImportFailure(filename: filename, reason: ImportFailureReason.unsavable));
      } on ShareCopyException catch (error) {
        _logFailure(index, error.message);
        failed.add(ImportFailure(filename: filename, reason: ImportFailureReason.unreadable));
      } on MediaAnalysisException catch (error) {
        _logFailure(index, error.message);
        failed.add(ImportFailure(filename: filename, reason: ImportFailureReason.unanalyzable));
      } on FileSystemException catch (error) {
        _logFailure(index, '${error.message} ${error.osError ?? ''}');
        failed.add(ImportFailure(filename: filename, reason: ImportFailureReason.unsavable));
      }
      done++;
      yield progress();
    }
  }

  Future<MediaItem> _importOne(Uri uri, int index, SharedItemInfo info) async {
    final mime = info.mimeType;
    final mimeKind = _kindFromMime(mime);
    if (mimeKind == null && mime != null && mime != _UNKNOWN_MIME) {
      // A type that is clearly not media isn't worth the copy.
      throw _ItemFailure(ImportFailureReason.unsupported, detail: 'MIME type $mime');
    }
    final dateTakenMs = info.dateTakenMs;
    final fromWhatsApp = isWhatsAppSource(authority: info.authority, displayName: info.displayName);
    // WhatsApp's datetaken doesn't settle the date: the file's own one may still beat it.
    if (dateTakenMs != null && !fromWhatsApp) {
      final early = _resolve(info, embeddedUtc: null, fromWhatsApp: false);
      if (early != null) {
        final key = shareKey(early.utc, info.displayName);
        if (await _store.hasFiles(key)) {
          return _reuse(key, info.displayName, early);
        }
      }
    }

    final incoming = _store.incomingPathFor(index, info.displayName);
    String? key;
    var finished = false;
    try {
      await Directory(File(incoming).parent.path).create(recursive: true);
      await _source.copy(uri, incoming);
      // The bytes win over the type the sharing app named; it may be missing or wrong.
      final kind = await _kindFromBytes(incoming) ?? mimeKind;
      if (kind == null) {
        throw _ItemFailure(
          ImportFailureReason.unsupported,
          detail: 'unknown bytes, MIME type $mime',
        );
      }
      final embedded = dateTakenMs == null || fromWhatsApp
          ? await _analyzer.embeddedCaptureTime(incoming)
          : null;
      final capture = _resolve(info, embeddedUtc: embedded, fromWhatsApp: fromWhatsApp);
      if (capture == null) {
        throw const _ItemFailure(ImportFailureReason.noCaptureDate);
      }
      final itemKey = shareKey(capture.utc, info.displayName);
      if (await _store.hasFiles(itemKey)) {
        return await _reuse(itemKey, info.displayName, capture);
      }
      key = itemKey;
      await _store.prepare(itemKey);
      final media = kind == _Kind.video
          ? await _storeVideo(incoming, itemKey, info.displayName, capture)
          : await _storePhoto(incoming, itemKey, info.displayName, capture);
      await _store.markImported(itemKey);
      finished = true;
      return media;
    } finally {
      // Whatever went wrong, no half-written folder may stay: it would look like an import.
      if (!finished && key != null) {
        await _store.deleteKeys(<String>[key]);
      }
      final leftover = File(incoming);
      if (await leftover.exists()) {
        await leftover.delete();
      }
    }
  }

  ResolvedCapture? _resolve(
    SharedItemInfo info, {
    required DateTime? embeddedUtc,
    required bool fromWhatsApp,
  }) {
    return resolveCapture(
      dateTakenMs: info.dateTakenMs,
      embeddedUtc: embeddedUtc,
      displayName: info.displayName,
      fromWhatsApp: fromWhatsApp,
      offsetAt: _offsetAt,
    );
  }

  _Kind? _kindFromMime(String? mime) {
    if (mime == null) {
      return null;
    }
    if (mime.startsWith(_VIDEO_MIME_PREFIX)) {
      return _Kind.video;
    }
    return mime.startsWith(_IMAGE_MIME_PREFIX) ? _Kind.image : null;
  }

  /// What the file's first bytes say it is; null when they say nothing this importer knows.
  Future<_Kind?> _kindFromBytes(String path) async {
    final file = await File(path).open();
    final Uint8List header;
    try {
      header = await file.read(_HEADER_BYTES);
    } finally {
      await file.close();
    }
    if (header.length >= _HEADER_BYTES &&
        String.fromCharCodes(header, _BOX_TYPE_OFFSET, _BRAND_OFFSET) == _FTYP) {
      final brand = String.fromCharCodes(header, _BRAND_OFFSET, _HEADER_BYTES);
      return _IMAGE_BRANDS.contains(brand) ? _Kind.image : _Kind.video;
    }
    if (header.length >= 2 && header[0] == _JPEG_SOI_FIRST && header[1] == _JPEG_SOI_SECOND) {
      return _Kind.image;
    }
    return null;
  }

  Future<MediaItem> _storeVideo(
    String incoming,
    String key,
    String filename,
    ResolvedCapture capture,
  ) async {
    final videoPath = _store.videoPathFor(key);
    final stillPath = _store.stillPathFor(key);
    await File(incoming).rename(videoPath);
    final analysis = await _analyzer.analyzeVideo(videoPath);
    await _analyzer.writeFrame(
      videoPath,
      stillPath,
      atMs: analysis.durationMs ~/ _HALF,
      heightPx: STILL_HEIGHT_PX,
    );
    return _videoItem(key, MediaKind.video, filename, capture, analysis);
  }

  Future<MediaItem> _storePhoto(
    String incoming,
    String key,
    String filename,
    ResolvedCapture capture,
  ) async {
    final stillPath = _store.stillPathFor(key);
    await File(incoming).rename(stillPath);
    final hasVideo = await extractMotionVideo(stillPath, _store.videoPathFor(key));
    return _describeStored(key, filename, capture, hasVideo ? MediaKind.motionPhoto : null);
  }

  /// Builds the item from files imported earlier, e.g. for the other child.
  Future<MediaItem> _reuse(String key, String filename, ResolvedCapture capture) async {
    final MediaKind? movingKind;
    if (!await _store.hasVideo(key)) {
      movingKind = null;
    } else if (await _stillHasEmbeddedVideo(_store.stillPathFor(key))) {
      movingKind = MediaKind.motionPhoto;
    } else {
      movingKind = MediaKind.video;
    }
    if (movingKind == MediaKind.video) {
      final analysis = await _analyzer.analyzeVideo(_store.videoPathFor(key));
      return _videoItem(key, MediaKind.video, filename, capture, analysis);
    }
    return _describeStored(key, filename, capture, movingKind);
  }

  /// A motion photo's still is the original JPEG; a video's still is a bare frame.
  Future<bool> _stillHasEmbeddedVideo(String stillPath) async {
    final Uint8List bytes = await File(stillPath).readAsBytes();
    return embeddedVideoStart(bytes) != null;
  }

  /// Describes a photo, or with [movingKind] a motion photo whose video is already stored.
  Future<MediaItem> _describeStored(
    String key,
    String filename,
    ResolvedCapture capture,
    MediaKind? movingKind,
  ) async {
    if (movingKind == null) {
      final size = await _analyzer.probeImage(_store.stillPathFor(key));
      return MediaItem(
        key: key,
        createTimeUtc: capture.utc,
        kind: MediaKind.photo,
        filename: filename,
        width: size.displayWidth,
        height: size.displayHeight,
        durationMs: 0,
        scores: const <double>[],
        videoPath: null,
        stillPath: _store.stillPathFor(key),
        dateUncertain: capture.uncertain,
      );
    }
    final analysis = await _analyzer.analyzeVideo(_store.videoPathFor(key));
    return _videoItem(key, movingKind, filename, capture, analysis);
  }

  MediaItem _videoItem(
    String key,
    MediaKind kind,
    String filename,
    ResolvedCapture capture,
    VideoAnalysis analysis,
  ) {
    return MediaItem(
      key: key,
      createTimeUtc: capture.utc,
      kind: kind,
      filename: filename,
      width: analysis.displayWidth,
      height: analysis.displayHeight,
      durationMs: analysis.durationMs,
      scores: analysis.scores,
      videoPath: _store.videoPathFor(key),
      stillPath: _store.stillPathFor(key),
      dateUncertain: capture.uncertain,
    );
  }

  /// The technical detail, which may name a content URI, goes to the log only.
  void _logFailure(int index, String detail) {
    debugPrint('Importing shared item $index failed: $detail');
  }

  String _fallbackName(Uri uri) {
    return uri.pathSegments.isEmpty ? uri.toString() : uri.pathSegments.last;
  }
}

/// One item can't be imported for a reason that is not an I/O or analysis failure.
class _ItemFailure implements Exception {
  const _ItemFailure(this.reason, {this.detail = ''});

  /// What the parent reads, in words of the screen.
  final ImportFailureReason reason;

  /// What only the log gets.
  final String detail;
}

enum _Kind { video, image }
