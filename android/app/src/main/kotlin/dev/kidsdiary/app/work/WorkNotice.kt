package dev.kidsdiary.app.work

import dev.kidsdiary.app.render.ChannelArgs

/**
 * The notification texts for one job, sent by Dart in the app's language. Validated from the
 * Dart `WorkNotice.toMap()` shape.
 */
data class WorkNotice(
  val progressChannelName: String,
  val resultChannelName: String,
  val title: String,
  val progressText: String,
  val doneTitle: String,
  val doneText: String,
  val failedText: String,
) {

  companion object {
    fun fromMap(map: Map<*, *>): WorkNotice {
      return WorkNotice(
        progressChannelName = text(map, "progressChannelName"),
        resultChannelName = text(map, "resultChannelName"),
        title = text(map, "title"),
        progressText = text(map, "progressText"),
        doneTitle = text(map, "doneTitle"),
        doneText = text(map, "doneText"),
        failedText = text(map, "failedText"),
      )
    }

    private fun text(map: Map<*, *>, key: String): String {
      val value = ChannelArgs.value<String>(map, key)
      require(value.isNotBlank()) { "$key must not be blank" }
      return value
    }
  }
}
