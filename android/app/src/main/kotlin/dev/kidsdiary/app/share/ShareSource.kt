package dev.kidsdiary.app.share

import android.content.ContentResolver
import android.net.Uri
import android.provider.OpenableColumns
import java.io.File
import java.io.FileNotFoundException
import java.io.IOException

/**
 * What the sharing app told us about one item; [sizeBytes] is the original's, so only a bound.
 * [authority] names the sharing app's provider, which tells WhatsApp's items apart.
 */
data class SharedItemInfo(
  val displayName: String,
  val mimeType: String?,
  val dateTakenMs: Long?,
  val sizeBytes: Long?,
  val authority: String?,
) {
  fun toMap(): Map<String, Any?> = mapOf(
    "displayName" to displayName,
    "mimeType" to mimeType,
    "dateTakenMs" to dateTakenMs,
    "sizeBytes" to sizeBytes,
    "authority" to authority,
  )
}

/** Reads shared items. URIs are strings because that is how they cross the channel. */
interface ShareSource {
  fun describe(uri: String): SharedItemInfo

  /** Copies the item's bytes to [destPath] and returns how many were written. */
  @Throws(IOException::class)
  fun copy(uri: String, destPath: String): Long
}

class ContentResolverShareSource(private val resolver: ContentResolver) : ShareSource {

  override fun describe(uri: String): SharedItemInfo {
    val parsed = Uri.parse(uri)
    var displayName: String? = null
    var size: Long? = null
    var mimeType: String? = null
    var dateTaken: Long? = null
    resolver.query(parsed, COLUMNS, null, null, null)?.use { cursor ->
      if (cursor.moveToFirst()) {
        displayName = cursor.stringOrNull(OpenableColumns.DISPLAY_NAME)
        size = cursor.longOrNull(OpenableColumns.SIZE)
        mimeType = cursor.stringOrNull(COLUMN_MIME_TYPE)
        dateTaken = cursor.longOrNull(COLUMN_DATE_TAKEN)
      }
    }
    return SharedItemInfo(
      displayName = displayName?.takeIf { it.isNotBlank() }
        ?: parsed.lastPathSegment
        ?: FALLBACK_NAME,
      mimeType = mimeType ?: resolver.getType(parsed),
      dateTakenMs = dateTaken,
      sizeBytes = size,
      authority = parsed.authority,
    )
  }

  override fun copy(uri: String, destPath: String): Long {
    // Renamed only once complete, so an interrupted copy never looks like a finished file.
    val partial = File("$destPath$PART_SUFFIX")
    try {
      val input = resolver.openInputStream(Uri.parse(uri))
        ?: throw FileNotFoundException("The sharing app gave no stream")
      val bytes = input.use { source -> partial.outputStream().use { source.copyTo(it) } }
      if (!partial.renameTo(File(destPath))) {
        throw IOException("Could not move the copy to its final name")
      }
      return bytes
    } catch (e: IOException) {
      partial.delete()
      throw e
    }
  }

  private fun android.database.Cursor.stringOrNull(column: String): String? {
    val index = getColumnIndex(column)
    return if (index < 0 || isNull(index)) null else getString(index)
  }

  // Zero means "unknown" for both size and datetaken, as providers fill missing values with 0.
  private fun android.database.Cursor.longOrNull(column: String): Long? {
    val index = getColumnIndex(column)
    if (index < 0 || isNull(index)) {
      return null
    }
    return getLong(index).takeIf { it != 0L }
  }

  private companion object {
    const val COLUMN_MIME_TYPE = "mime_type"
    const val COLUMN_DATE_TAKEN = "datetaken"
    const val PART_SUFFIX = ".part"
    const val FALLBACK_NAME = "shared"
    val COLUMNS = arrayOf(
      OpenableColumns.DISPLAY_NAME,
      OpenableColumns.SIZE,
      COLUMN_MIME_TYPE,
      COLUMN_DATE_TAKEN,
    )
  }
}
