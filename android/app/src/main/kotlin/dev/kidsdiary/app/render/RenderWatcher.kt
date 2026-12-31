package dev.kidsdiary.app.render

/** Hears about each render [RenderChannel] runs, e.g. to keep it going in the background. */
interface RenderWatcher {

  /** A render began; [notice] is null when Dart sent no notification texts. */
  fun started(notice: RenderNotice?)

  fun progressed(progress: Double)

  fun finished(succeeded: Boolean)
}
