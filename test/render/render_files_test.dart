import 'dart:io';

import 'package:app/render/render_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory documents;
  late RenderFiles files;

  setUp(() {
    documents = Directory.systemTemp.createTempSync('render_files_test');
    files = RenderFiles(documents);
  });

  tearDown(() => documents.deleteSync(recursive: true));

  File fileAt(String path) {
    return File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync('video');
  }

  const monthId = 7;

  test('pathForPutsEachMonthIntoItsOwnFolder', () {
    expect(
      files.pathFor(monthId, 'Mia – October 2026.mp4'),
      '${documents.path}/renders/7/Mia – October 2026.mp4',
    );
  });

  test('partPathSitsNextToTheTarget', () {
    final target = files.pathFor(monthId, 'month.mp4');

    expect(files.partPathFor(target), '$target.part');
  });

  test('prepareCreatesTheFolder', () async {
    final target = files.pathFor(monthId, 'month.mp4');

    await files.prepare(target);

    expect(Directory('${documents.path}/renders/7').existsSync(), isTrue);
    expect(File(target).existsSync(), isFalse);
  });

  test('prepareDeletesOnlyAPartialRenderAndKeepsTheOldVideo', () async {
    final target = fileAt(files.pathFor(monthId, 'month.mp4'));
    final partial = fileAt(files.partPathFor(target.path));

    await files.prepare(target.path);

    expect(target.existsSync(), isTrue);
    expect(partial.existsSync(), isFalse);
  });

  test('publishReplacesAnOldVideoOfTheSameName', () async {
    final target = fileAt(files.pathFor(monthId, 'month.mp4'));
    File(files.partPathFor(target.path)).writeAsStringSync('new video');

    await files.publish(target.path);

    expect(target.readAsStringSync(), 'new video');
  });

  test('deleteReplacedDeletesTheOldVideoAndIgnoresAMissingOne', () async {
    final old = fileAt(files.pathFor(monthId, 'old name.mp4'));

    await files.deleteReplaced(old.path);
    await files.deleteReplaced(old.path);

    expect(old.existsSync(), isFalse);
  });

  test('publishMovesThePartialRenderIntoPlace', () async {
    final target = files.pathFor(monthId, 'month.mp4');
    final partial = fileAt(files.partPathFor(target));

    await files.publish(target);

    expect(partial.existsSync(), isFalse);
    expect(File(target).readAsStringSync(), 'video');
  });

  test('existsReportsTheFile', () async {
    final present = fileAt(files.pathFor(monthId, 'month.mp4'));

    expect(await files.exists(present.path), isTrue);
    expect(await files.exists(files.pathFor(monthId, 'gone.mp4')), isFalse);
  });

  test('sweepDeletesPartialRendersAndFoldersOfDoneOrMissingMonths', () async {
    final kept = fileAt(files.pathFor(monthId, 'month.mp4'));
    final partial = fileAt(files.partPathFor(files.pathFor(monthId, 'other.mp4')));
    final doneMonth = fileAt(files.pathFor(8, 'month.mp4'));
    final missingMonth = Directory('${documents.path}/renders/9')..createSync(recursive: true);
    final unknown = fileAt('${documents.path}/renders/notes/keep.txt');

    await files.sweep(openMonthRenders: <int, String?>{monthId: kept.path});

    expect(kept.existsSync(), isTrue);
    expect(partial.existsSync(), isFalse);
    expect(doneMonth.parent.existsSync(), isFalse);
    expect(missingMonth.existsSync(), isFalse);
    // Not a month folder, so not the sweep's to judge.
    expect(unknown.existsSync(), isTrue);
  });

  test('sweepDeletesAStaleRenderInAnOpenMonthsFolder', () async {
    final current = fileAt(files.pathFor(monthId, 'Mia – October 2026.mp4'));
    final stale = fileAt(files.pathFor(monthId, 'Mia – Oktober 2026.mp4'));
    final draftLeftover = fileAt(files.pathFor(8, 'month.mp4'));

    await files.sweep(openMonthRenders: <int, String?>{monthId: current.path, 8: null});

    expect(current.existsSync(), isTrue);
    // Freed by an action whose undo window a killed process never closed.
    expect(stale.existsSync(), isFalse);
    expect(draftLeftover.existsSync(), isFalse);
  });

  test('sweepWithoutRendersFolderDoesNothing', () async {
    await files.sweep(openMonthRenders: <int, String?>{monthId: null});

    expect(Directory('${documents.path}/renders').existsSync(), isFalse);
  });
}
