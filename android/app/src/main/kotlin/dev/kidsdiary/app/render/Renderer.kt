package dev.kidsdiary.app.render

/** Seam between [RenderChannel] and the Media3 implementation, so the channel is JVM-testable. */
interface Renderer {

  /**
   * Starts rendering [spec]. [onFinished] is invoked exactly once, with `null` on success or a
   * failure message otherwise; [onProgress] receives 0..1 until then.
   */
  fun render(spec: RenderRequestSpec, onProgress: (Double) -> Unit, onFinished: (String?) -> Unit)

  /** Stops a running render and reports it as failed. */
  fun cancel()
}
