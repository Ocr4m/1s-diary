package dev.kidsdiary.app

import java.net.URI
import java.net.URISyntaxException

private const val WEB_SCHEME = "https"

/**
 * True for an https link with a host, the only kind the app hands to a browser. Anything else
 * (file, content or intent links) could open the app's own data or another app's screens.
 */
fun isWebLink(url: String): Boolean {
  return try {
    val uri = URI(url)
    uri.scheme.equals(WEB_SCHEME, ignoreCase = true) && !uri.host.isNullOrEmpty()
  } catch (error: URISyntaxException) {
    false
  }
}
