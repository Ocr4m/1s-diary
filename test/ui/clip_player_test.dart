import 'dart:io';

import 'package:app/ui/clip_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:video_player/video_player.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('clip_player_test');
  });

  tearDown(() {
    root.deleteSync(recursive: true);
  });

  test('aMissingFileGetsNoPlayer', () {
    expect(VideoFileClipPlayer.openIfPresent(p.join(root.path, 'gone.mp4')), isNull);
  });

  test('anExistingFileGetsAPlayer', () {
    final file = File(p.join(root.path, 'clip.mp4'))..writeAsStringSync('mp4');

    expect(VideoFileClipPlayer.openIfPresent(file.path), isA<VideoFileClipPlayer>());
  });

  // Pixel stores upright 4K clips sideways with a 90° tag; the texture view showed them rotated
  // but zoomed in, cutting the sides. The platform view shows the whole frame.
  test('playerDrawsThroughAPlatformViewSoRotatedClipsShowWhole', () {
    final player = VideoFileClipPlayer(p.join(root.path, 'clip.mp4'));

    expect(player.viewType, VideoViewType.platformView);
  });
}
