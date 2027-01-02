# R8 merges Media3 classes and then casts fields to types such as LogSessionId, which only exist
# from Android 12 on. Media3 itself never loads them on Android 11, but the added cast does, and
# the app crashed there when it made a video. A kept class is not merged; unused ones still go.
-keep,allowshrinking,allowobfuscation class androidx.media3.** { *; }
