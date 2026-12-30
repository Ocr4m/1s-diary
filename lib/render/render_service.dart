import 'package:app/render/render_request.dart';

/// Turns a [RenderRequest] into a video file at its output path.
abstract class RenderService {
  Future<void> render(RenderRequest request, {void Function(double progress)? onProgress});
}

class RenderFailedException implements Exception {
  const RenderFailedException(this.message);

  final String message;

  @override
  String toString() => 'RenderFailedException: $message';
}
