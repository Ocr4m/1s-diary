import 'dart:async';

import 'package:app/render/render_request.dart';
import 'package:app/render/render_service.dart';
import 'package:flutter/services.dart';

const String RENDER_METHOD_CHANNEL = 'kidsdiary/render';
const String RENDER_PROGRESS_CHANNEL = 'kidsdiary/render/progress';
const String RENDER_METHOD = 'render';

/// Renders through the native Media3 renderer registered in `MainActivity`.
class MethodChannelRenderService implements RenderService {
  const MethodChannelRenderService({
    this.methodChannel = const MethodChannel(RENDER_METHOD_CHANNEL),
    this.progressChannel = const EventChannel(RENDER_PROGRESS_CHANNEL),
  });

  final MethodChannel methodChannel;
  final EventChannel progressChannel;

  @override
  Future<void> render(
    RenderRequest request, {
    void Function(double progress)? onProgress,
    RenderNotice? notice,
  }) async {
    StreamSubscription<dynamic>? progressSubscription;
    if (onProgress != null) {
      progressSubscription = progressChannel.receiveBroadcastStream().listen(
        (event) => onProgress((event as num).toDouble()),
      );
    }
    try {
      await methodChannel.invokeMethod<void>(RENDER_METHOD, <String, Object?>{
        ...request.toMap(),
        if (notice != null) 'notice': notice.toMap(),
      });
    } on PlatformException catch (error) {
      throw RenderFailedException(error.message ?? error.code);
    } finally {
      await progressSubscription?.cancel();
    }
  }
}
