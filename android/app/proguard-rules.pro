# The firebase_app_check plugin's compiled Android code references the SafetyNet
# AppCheck provider class, but the artifact providing it is intentionally excluded
# from this app's dependencies (see build.gradle.kts) because this app never
# activates the SafetyNet provider — only Play Integrity / debug are used
# (lib/services/firebase_app_check_service.dart). R8 needs to be told this
# missing reference is expected and unreachable at runtime.
-dontwarn com.google.firebase.appcheck.safetynet.SafetyNetAppCheckProviderFactory
