# Shipped in the bindings AAR and applied to the consuming app's R8 build.

# JNA references desktop AWT classes that do not exist on Android.
-dontwarn java.awt.**

# UniFFI binds the Rust core through JNA, which finds classes, fields and
# methods by name at run time.
-keep class com.sun.jna.** { *; }
-keep class * implements com.sun.jna.** { *; }
-keep class aiux.** { *; }
