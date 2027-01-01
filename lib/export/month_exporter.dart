import 'dart:io';

import 'package:app/app/app_channel.dart';
import 'package:app/data/month_repository.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:intl/intl.dart';

/// Album the gallery save puts the monthly videos into.
const String GALLERY_ALBUM = 'Little Seconds';

const String _VIDEO_MIME_TYPE = 'video/mp4';

/// What `shareVideo` on [APP_CHANNEL] answers once the share sheet closed.
const String SHARE_RESULT_SHARED = 'shared';
const String SHARE_RESULT_DISMISSED = 'dismissed';

/// What happened to the share sheet.
enum ShareOutcome { shared, dismissed }

/// The video could not be handed to the share sheet or saved to the gallery.
class ExportFailedException implements Exception {
  const ExportFailedException(this.message);

  final String message;

  @override
  String toString() => 'ExportFailedException: $message';
}

/// Platform adapter for getting a rendered video out of the app.
abstract class VideoSharer {
  Future<ShareOutcome> share(File video, {required String fileName});

  Future<void> saveToGallery(File video);
}

/// Shares through Android's share sheet, opened by `MainActivity` so it can leave Little Seconds
/// itself out (the app accepts shared videos), and saves through `gal`.
class PlatformVideoSharer implements VideoSharer {
  const PlatformVideoSharer();

  static const MethodChannel _channel = MethodChannel(APP_CHANNEL);

  @override
  Future<ShareOutcome> share(File video, {required String fileName}) async {
    try {
      await _requireExisting(video);
      final result = await _channel.invokeMethod<String>('shareVideo', <String, Object?>{
        'path': video.path,
        'fileName': fileName,
        'mimeType': _VIDEO_MIME_TYPE,
      });
      return switch (result) {
        SHARE_RESULT_SHARED => ShareOutcome.shared,
        SHARE_RESULT_DISMISSED => ShareOutcome.dismissed,
        _ => throw ExportFailedException('The share sheet answered "$result"'),
      };
    } on PlatformException catch (error) {
      throw ExportFailedException('Could not open the share sheet: ${error.message}');
    } on FileSystemException catch (error) {
      throw ExportFailedException('Could not read the video to share: ${error.message}');
    }
  }

  @override
  Future<void> saveToGallery(File video) async {
    try {
      await _requireExisting(video);
      // From Android 11 (our minSdk) writing into an album needs no permission, so this passes
      // at once; it stays as a guard in case a device or a gal update decides otherwise.
      if (!await Gal.hasPermission(toAlbum: true) && !await Gal.requestPermission(toAlbum: true)) {
        throw const ExportFailedException(
          'Saving to the gallery needs permission to access photos and videos',
        );
      }
      await Gal.putVideo(video.path, album: GALLERY_ALBUM);
    } on GalException catch (error) {
      throw ExportFailedException('Could not save to the gallery (${error.type.name}): $error');
    } on FileSystemException catch (error) {
      throw ExportFailedException('Could not read the video to save: ${error.message}');
    }
  }

  Future<void> _requireExisting(File video) async {
    if (!await video.exists()) {
      throw FileSystemException('The rendered video no longer exists', video.path);
    }
  }
}

/// Exports a rendered month and records that it happened.
class MonthExporter {
  const MonthExporter(this._sharer, this._repository, this._clock);

  final VideoSharer _sharer;
  final MonthRepository _repository;
  final DateTime Function() _clock;

  /// Marks the month exported only when the parent actually shared the video.
  Future<ShareOutcome> share({
    required int monthId,
    required File video,
    required String fileName,
  }) async {
    final outcome = await _sharer.share(video, fileName: fileName);
    if (outcome == ShareOutcome.shared) {
      await _repository.markExported(monthId, kind: ExportKind.share, at: _clock());
    }
    return outcome;
  }

  Future<void> saveToPhone({required int monthId, required File video}) async {
    await _sharer.saveToGallery(video);
    await _repository.markExported(monthId, kind: ExportKind.save, at: _clock());
  }
}

final RegExp _unsafeNameChars = RegExp(r'[/\\:*?"<>|\x00-\x1F\x7F]');
final RegExp _dotRuns = RegExp(r'\.{2,}');
final RegExp _edgeDotsAndSpaces = RegExp(r'^[\s.]+|[\s.]+$');
const String _FALLBACK_CHILD_NAME = 'Child';

/// The name doubles as a file name (share sheet, render output), so it must never act as a path.
String videoFileName(String childName, int year, int month, String locale) {
  final safeName = childName
      .replaceAll(_unsafeNameChars, '_')
      .replaceAll(_dotRuns, '_')
      .replaceAll(_edgeDotsAndSpaces, '');
  final monthYear = DateFormat.yMMMM(locale).format(DateTime(year, month));
  return '${safeName.isEmpty ? _FALLBACK_CHILD_NAME : safeName} – $monthYear.mp4';
}
