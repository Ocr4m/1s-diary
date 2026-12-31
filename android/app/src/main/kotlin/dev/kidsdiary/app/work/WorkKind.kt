package dev.kidsdiary.app.work

/** The long jobs that keep running while the parent uses other apps; Dart's `WorkKind`. */
enum class WorkKind(val dartName: String) {
  RENDER("render"),
  IMPORT("import");

  companion object {
    fun fromName(name: String): WorkKind {
      return entries.firstOrNull { it.dartName == name }
        ?: throw IllegalArgumentException("Unknown kind of work: $name")
    }
  }
}
