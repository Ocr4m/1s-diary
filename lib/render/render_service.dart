import 'package:app/render/render_request.dart';

/// Turns a [RenderRequest] into a video file at its output path.
abstract class RenderService {
  /// [notice] is what the notification says while the render runs and, if the parent has left
  /// the app, when it ends.
  Future<void> render(
    RenderRequest request, {
    void Function(double progress)? onProgress,
    RenderNotice? notice,
  });
}

/// The notification texts for one render, in the app's language: the native side has no
/// translations of its own.
class RenderNotice {
  const RenderNotice({
    required this.progressChannelName,
    required this.resultChannelName,
    required this.title,
    required this.progressText,
    required this.doneTitle,
    required this.doneText,
    required this.failedText,
  });

  /// The names Android's notification settings show for the two kinds of notification.
  final String progressChannelName;
  final String resultChannelName;

  /// The child and the month, as on the render screen.
  final String title;
  final String progressText;
  final String doneTitle;
  final String doneText;
  final String failedText;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'progressChannelName': progressChannelName,
      'resultChannelName': resultChannelName,
      'title': title,
      'progressText': progressText,
      'doneTitle': doneTitle,
      'doneText': doneText,
      'failedText': failedText,
    };
  }
}

class RenderFailedException implements Exception {
  const RenderFailedException(this.message);

  final String message;

  @override
  String toString() => 'RenderFailedException: $message';
}
