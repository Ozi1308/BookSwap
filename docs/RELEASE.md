# Signed release APK

Done by one team member on their own laptop. The keystore and its passwords are
**never** committed (`android/key.properties`, `*.jks` are in `.gitignore`).
Keep a copy of the `.jks` file and passwords in a safe place: without them you
cannot publish an update signed with the same key.

1. Create the keystore (once). Run from the repository root:
   ```
   keytool -genkey -v -keystore android/app/bookswap-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias bookswap
   ```
   (`keytool` comes with Android Studio's JDK: `<Android Studio>/jbr/bin/keytool`.)
2. Create `android/key.properties`:
   ```
   storePassword=<the store password you chose>
   keyPassword=<the key password you chose>
   keyAlias=bookswap
   storeFile=bookswap-release.jks
   ```
   `storeFile` is relative to `android/app/`.
3. Make sure `lib/firebase_options.dart` and `android/app/google-services.json` are
   the real ones (from `flutterfire configure`), then build:
   ```
   flutter clean
   flutter pub get
   flutter build apk --release
   ```
   Output: `build/app/outputs/flutter-apk/app-release.apk`.
4. Check that it is signed with **our** key (not the debug key):
   ```
   <Android SDK>/build-tools/<version>/apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
   ```
   The certificate DN must be the one you typed in step 1, not `CN=Android Debug`.
5. Install it on the emulator and try sign-in, the listings feed and the AI helper:
   `adb install -r build/app/outputs/flutter-apk/app-release.apk`
6. On GitHub: Releases → "Draft a new release" → tag `p2` on `main` →
   attach `app-release.apk` (rename to `BookSwap-p2.apk`) → Publish.
   Put the release link in the P2 report.
