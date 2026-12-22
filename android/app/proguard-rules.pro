# LiteRT (flutter_litert): the optional GPU delegate classes
# are not in the app, so R8 must not fail on them in the release build.
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**
