import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

/// The few player operations the day preview needs; widget tests swap in a fake.
abstract class ClipPlayer implements Listenable {
  /// Fails with a `PlatformException` when the file can't be played.
  Future<void> initialize();

  /// Last reported playback position, never past [duration]; listeners hear about every update.
  Duration get position;

  /// Length of the file, known once [initialize] has completed.
  Duration get duration;

  /// Fails with a `PlatformException` when the platform rejects the seek.
  Future<void> seekTo(Duration position);

  /// Fails with a `PlatformException` when the platform can't play.
  Future<void> play();

  Future<void> pause();

  /// Whether playback is running; listeners hear when it changes.
  bool get isPlaying;

  Future<void> setVolume(double volume);

  /// While looping, playback wraps from the end of the file to its start instead of stopping.
  Future<void> setLooping(bool looping);

  /// The video picture, filling its parent.
  Widget view();

  Future<void> dispose();
}

/// Opens a player for a video file, or answers null when there is nothing to play.
typedef ClipPlayerFactory = ClipPlayer? Function(String videoPath);

/// [ClipPlayer] backed by `video_player`, reading a local file.
class VideoFileClipPlayer implements ClipPlayer {
  // A platform view, not the default texture: Pixel stores upright 4K clips sideways with a 90°
  // tag, and the texture view showed them rotated but zoomed in, cutting off the sides.
  VideoFileClipPlayer(String videoPath)
    : _controller = VideoPlayerController.file(
        File(videoPath),
        viewType: VideoViewType.platformView,
      );

  /// Null when the file is gone, e.g. a done month's media were freed; a player for it would
  /// only fail later on the platform side.
  static ClipPlayer? openIfPresent(String videoPath) {
    return File(videoPath).existsSync() ? VideoFileClipPlayer(videoPath) : null;
  }

  final VideoPlayerController _controller;

  @visibleForTesting
  VideoViewType get viewType => _controller.viewType;

  @override
  Future<void> initialize() => _controller.initialize();

  @override
  Duration get position => _controller.value.position;

  @override
  Duration get duration => _controller.value.duration;

  @override
  Future<void> seekTo(Duration position) => _controller.seekTo(position);

  @override
  Future<void> play() => _controller.play();

  @override
  Future<void> pause() => _controller.pause();

  @override
  bool get isPlaying => _controller.value.isPlaying;

  @override
  Future<void> setVolume(double volume) => _controller.setVolume(volume);

  @override
  Future<void> setLooping(bool looping) => _controller.setLooping(looping);

  @override
  Widget view() => VideoPlayer(_controller);

  @override
  Future<void> dispose() => _controller.dispose();

  @override
  void addListener(VoidCallback listener) => _controller.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _controller.removeListener(listener);
}
