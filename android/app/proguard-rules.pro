# Used by release builds only (Flutter's Gradle plugin picks this file up).
#
# google_mlkit_text_recognition mentions the recognizers of four scripts whose
# libraries it does not ship. The app reads Latin text only, so they are never
# used, but R8 stops the build on the missing classes without these lines.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
