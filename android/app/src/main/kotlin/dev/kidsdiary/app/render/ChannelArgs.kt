package dev.kidsdiary.app.render

/** Typed reads from MethodChannel argument maps that fail with a message naming the key. */
internal object ChannelArgs {

  fun number(map: Map<*, *>, key: String): Number = value(map, key)

  inline fun <reified T> value(map: Map<*, *>, key: String): T {
    val raw = map[key] ?: throw IllegalArgumentException("$key is missing")
    return raw as? T
      ?: throw IllegalArgumentException(
        "$key must be ${T::class.simpleName}, was ${raw::class.simpleName}",
      )
  }
}
