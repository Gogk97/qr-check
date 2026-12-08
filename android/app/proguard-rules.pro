# Aturan R8 untuk Qristal.

# Plugin google_mlkit_text_recognition menyebut semua opsi script (Latin,
# Chinese, Devanagari, Japanese, Korean) padahal aplikasi hanya memakai Latin.
# Kelas script lain tidak dibundel, jadi cukup di-dontwarn agar R8 tidak gagal.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Kelas plugin yang dipanggil melalui MethodChannel.
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_barcode_scanning.** { *; }

# Play Core (in-app update) memakai reflection untuk listener.
-keep class com.google.android.play.core.** { *; }
-dontwarn com.google.android.play.core.**
