# flutter_secure_storage 10 encrypts with Google Tink (protobuf-lite inside).
# R8 stripped parts of it in release builds; the plugin's worker thread then
# died on an Error it does not catch and every read hung, so the app sat on the
# splash. Debug builds are not shrunk, which is why only release was affected.
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }
-keepclassmembers class * extends com.google.crypto.tink.shaded.protobuf.GeneratedMessageLite { <fields>; }
-keepclassmembers class * extends com.google.protobuf.GeneratedMessageLite { <fields>; }
-dontwarn com.google.crypto.tink.**
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**

# flutter_local_notifications stores scheduled data with Gson TypeToken; R8
# removes the generic signature it needs ("Missing type parameter").
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# The app's own Kotlin (offer overlay, receivers, services started by name).
-keep class com.delivery.azanto.** { *; }

# Overlay plugin's service is started by class name from our Kotlin.
-keep class flutter.overlay.window.flutter_overlay_window.** { *; }
