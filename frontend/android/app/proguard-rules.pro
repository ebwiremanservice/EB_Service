# Keep Flutter and Android plugin classes intact during R8 shrinking
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Flutter embedding references Play Core deferred components (unused unless configured)
-dontwarn com.google.android.play.core.**

