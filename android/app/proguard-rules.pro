# Targeted R8 / ProGuard keep rules for DailyVita release builds

# Preserve annotations & generic signatures for Gson (used by flutter_local_notifications)
-keepattributes Signature
-keepattributes *Annotation*
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# flutter_local_notifications receivers and scheduled notification models
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Firebase Auth & Cloud Firestore
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**

# Drift / sqlite3 native bindings
-keep class org.sqlite.** { *; }
-keep class com.sun.jna.** { *; }
-dontwarn com.sun.jna.**
