# APK release and in-app updates

The app's Android application ID must stay `com.example.absensi_app`, and every
APK update must use the same release keystore. Android will reject an update
signed with a different certificate.

## Create the release key once

From the repository root, run `keytool` locally. It prompts for passwords;
do not put them in the command, chat, or source control:

```powershell
keytool -genkeypair -v -keystore android\app\absensi-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias absensi-release
```

Keep a secure backup of the keystore and its passwords. Losing them prevents
future in-place APK updates. Create `android\key.properties` from
`android\key.properties.example` with
`Copy-Item android\key.properties.example android\key.properties`, then replace
every placeholder with the values used above. The keystore and
`key.properties` are ignored by Git.

If the currently installed APK was signed with the debug key, the first
release-signed APK may require uninstalling the old app and installing the
new one. This can clear local app data. Verify the signing certificate matches
before publishing an update intended to install in place. To compare, retrieve
the installed APK path with `adb shell pm path com.example.absensi_app`, pull
its `base.apk` with `adb pull`, then run `apksigner verify --print-certs` on
both that APK and `build\app\outputs\flutter-apk\app-release.apk`. Their
signing certificate SHA-256 digests must match.

## Publish each update

1. Increase the build number in `pubspec.yaml` for every APK, for example
   `version: 1.0.2+4`. Keep the application ID unchanged.
2. Build with `flutter build apk --release`.
3. Publish the APK over HTTPS and update `update.json`:

   ```json
   {
     "version": "1.0.2",
     "build_number": 4,
     "download_url": "https://example.com/releases/absensi-1.0.2.apk",
     "release_notes": "Perbaikan dan peningkatan aplikasi."
   }
   ```

`build_number` must be greater than the installed Android version code.
`version` and `download_url` remain compatible with existing manifests that
do not yet have `build_number`; those older manifests are compared by version
name until the manifest is updated.

Android still asks the user to confirm installation. The app cannot silently
install an APK through this flow.
