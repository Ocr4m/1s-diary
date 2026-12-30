package dev.kidsdiary.app.export

private val PATH_SEPARATORS = charArrayOf('/', '\\', '\u0000')
private val DOT_NAMES = setOf(".", "..")

/**
 * True for a name that stays one file inside the share-out folder: the receiving app sees it as
 * the file's name, and anything with a separator or a dot-only name could point elsewhere.
 */
fun isSingleFileName(name: String): Boolean {
  return name.isNotBlank() && name.none { it in PATH_SEPARATORS } && name !in DOT_NAMES
}
