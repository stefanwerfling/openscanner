# The ML Kit text recognition plugin references the optional Chinese,
# Devanagari, Japanese and Korean recognizers. Only the Latin one is
# bundled, so R8 must not fail on the missing classes.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# ML Kit accesses its internal (protobuf-lite) classes via reflection.
# Obfuscated or stripped, text recognition fails in release builds with a
# NullPointerException in ...internal.mlkit_vision_common.zzmj.<init>.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_** { *; }
-keep class com.google_mlkit_** { *; }

# ML Kit entity extraction downloads its model via WorkManager, whose Room
# database is instantiated by reflection (WorkDatabase_Impl).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
