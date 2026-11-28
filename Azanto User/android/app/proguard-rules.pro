# R8 keep rules for the release build.
#
# Without these, `flutter build apk --release` fails outright at
# :app:minifyReleaseWithR8 with "Missing classes detected". Debug builds do not
# run R8, which is why this only ever surfaces on a release build.

# google_mlkit_text_recognition references every script variant from its
# initialize() switch, but only the Latin recognizer is bundled. The other
# options classes are genuinely absent and never reached at runtime.
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder

# firebase-iid is excluded in build.gradle.kts to resolve a duplicate-class
# clash with firebase-messaging; ML Kit's link-firebase module still references
# it from a code path this app does not use.
-dontwarn com.google.firebase.iid.FirebaseInstanceId

# flutter_secure_storage 10 encrypts with Google Tink (protobuf-lite inside).
# R8 stripped parts of it in release builds, so token reads/writes failed and
# asking for an OTP showed "Something went wrong". Debug builds are not shrunk.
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
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
