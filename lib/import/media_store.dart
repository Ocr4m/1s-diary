import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

const String MEDIA_FOLDER = 'media';
const String VIDEO_FILENAME = 'video.mp4';
const String STILL_FILENAME = 'still.jpg';
const String FILMSTRIP_FOLDER = 'filmstrip';

/// Written last, so a folder left behind by an interrupted import is never mistaken for a
/// finished one.
const String IMPORTED_MARKER_FILENAME = '.imported';

/// Where shared items land before their capture time, and so their key folder, is known. A
/// dot-folder under `media/` is listed by [MediaStore.folderNames], so orphan collection clears
/// what an interrupted import left in it.
const String INCOMING_FOLDER = '.incoming';

const String _SAFE_EXTENSION_PATTERN = r'^[a-z0-9]{1,5}$';

/// The identity of a shared item: when it was taken and what the sharing app calls it.
String shareKey(DateTime captureUtc, String displayName) {
  return 'sh:${captureUtc.millisecondsSinceEpoch}|$displayName';
}

/// Downloaded media, shared by all children: one folder per dedupe key.
class MediaStore {
  const MediaStore(this.root);

  final Directory root;

  String videoPathFor(String key) => p.join(_folderFor(key), VIDEO_FILENAME);

  String stillPathFor(String key) => p.join(_folderFor(key), STILL_FILENAME);

  /// A temp file for the [index]th item of an import, outside any key folder. It keeps the
  /// extension of [displayName], since the native side tells image files apart by it; an
  /// extension that isn't plain letters and digits is dropped, so the name stays safe.
  String incomingPathFor(int index, String displayName) {
    final extension = p.extension(displayName).toLowerCase().replaceFirst('.', '');
    final suffix = RegExp(_SAFE_EXTENSION_PATTERN).hasMatch(extension) ? '.$extension' : '';
    return p.join(root.path, MEDIA_FOLDER, INCOMING_FOLDER, '$index$suffix');
  }

  /// Inside the key's folder, so the frames go away together with the item's media.
  String filmstripDirFor(String key) => p.join(_folderFor(key), FILMSTRIP_FOLDER);

  /// Creates the key's folder so downloads can write into it.
  Future<void> prepare(String key) async {
    await Directory(_folderFor(key)).create(recursive: true);
  }

  /// Records that all of the key's files were downloaded.
  Future<void> markImported(String key) async {
    await File(_markerFor(key)).writeAsString('');
  }

  /// Whether a finished import of [key] exists, e.g. one made for the other child.
  Future<bool> hasFiles(String key) => File(_markerFor(key)).exists();

  Future<bool> hasVideo(String key) => File(videoPathFor(key)).exists();

  Future<void> deleteKeys(Iterable<String> keys) async {
    for (final key in keys) {
      final folder = Directory(_folderFor(key));
      if (await folder.exists()) {
        await folder.delete(recursive: true);
      }
    }
  }

  /// Keys are hashed because they contain characters that aren't safe in file names.
  String folderNameFor(String key) => sha1.convert(utf8.encode(key)).toString();

  /// Names of all folders under `media/`, finished or not.
  Future<List<String>> folderNames() async {
    final media = Directory(p.join(root.path, MEDIA_FOLDER));
    if (!await media.exists()) {
      return <String>[];
    }
    return <String>[
      await for (final entity in media.list())
        if (entity is Directory) p.basename(entity.path),
    ];
  }

  /// Deletes `media/` folders by name, e.g. leftovers that no key maps to.
  Future<void> deleteFolders(Iterable<String> names) async {
    for (final name in names) {
      final folder = Directory(p.join(root.path, MEDIA_FOLDER, name));
      if (await folder.exists()) {
        await folder.delete(recursive: true);
      }
    }
  }

  String _folderFor(String key) => p.join(root.path, MEDIA_FOLDER, folderNameFor(key));

  String _markerFor(String key) => p.join(_folderFor(key), IMPORTED_MARKER_FILENAME);
}
