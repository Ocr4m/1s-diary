import 'dart:io';

import 'package:app/import/media_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late MediaStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('media_store_test');
    store = MediaStore(root);
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  Future<void> writeFilesFor(String key) async {
    await store.prepare(key);
    File(store.videoPathFor(key)).writeAsStringSync('video');
    File(store.stillPathFor(key)).writeAsStringSync('still');
    await store.markImported(key);
  }

  test('pathsLiveUnderHashedKeyFolder', () {
    final video = store.videoPathFor('id:a');
    final still = store.stillPathFor('id:a');

    // sha1('id:a')
    const folder = '3048554e4066cc8e12e29d70e3fabcf869f53446';
    expect(video, '${root.path}/media/$folder/video.mp4');
    expect(still, '${root.path}/media/$folder/still.jpg');
    expect(store.videoPathFor('id:b'), isNot(video));
  });

  test('deleteKeysRemovesOnlyGivenKeys', () async {
    await writeFilesFor('id:a');
    await writeFilesFor('id:b');
    await writeFilesFor('id:c');

    await store.deleteKeys(<String>['id:a', 'id:c', 'id:never-imported']);

    expect(File(store.stillPathFor('id:a')).existsSync(), isFalse);
    expect(File(store.videoPathFor('id:c')).existsSync(), isFalse);
    expect(File(store.stillPathFor('id:b')).existsSync(), isTrue);
    expect(File(store.videoPathFor('id:b')).existsSync(), isTrue);
    expect(await store.hasFiles('id:a'), isFalse);
    expect(await store.hasFiles('id:b'), isTrue);
  });

  test('hasFilesOnlyAfterImportIsMarkedComplete', () async {
    await store.prepare('id:a');
    File(store.stillPathFor('id:a')).writeAsStringSync('still');

    expect(await store.hasFiles('id:a'), isFalse);

    await store.markImported('id:a');

    expect(await store.hasFiles('id:a'), isTrue);
    expect(await store.hasVideo('id:a'), isFalse);
  });

  test('shareKeyUsesCaptureMillisAndName', () {
    expect(
      shareKey(DateTime.utc(2026, 10, 20, 5, 50, 9), 'PXL_1.mp4'),
      'sh:1792475409000|PXL_1.mp4',
    );
  });

  test('incomingPathKeepsTheSharedNamesExtensionForTheNativeSide', () {
    final folder = '${root.path}/media/$INCOMING_FOLDER';

    expect(store.incomingPathFor(0, 'PXL_1.JPG'), '$folder/0.jpg');
    expect(store.incomingPathFor(1, 'clip.heic'), '$folder/1.heic');
    expect(store.incomingPathFor(2, 'no-extension'), '$folder/2');
    expect(store.incomingPathFor(3, 'odd.j/pg'), '$folder/3');
    expect(store.incomingPathFor(4, 'long.toolong'), '$folder/4');
    expect(store.incomingPathFor(5, 'weird.jp g'), '$folder/5');
    expect(store.incomingPathFor(6, '../escape.mp4'), '$folder/6.mp4');
  });

  test('incomingFolderIsListedAsOrphanAndDeletable', () async {
    final incoming = File(store.incomingPathFor(0, 'a.jpg'));
    incoming.parent.createSync(recursive: true);
    incoming.writeAsStringSync('partial');

    expect(await store.folderNames(), contains(INCOMING_FOLDER));

    await store.deleteFolders(<String>[INCOMING_FOLDER]);

    expect(incoming.existsSync(), isFalse);
  });
}
