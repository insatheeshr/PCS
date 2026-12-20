# PCS mobile app (Android, Flutter)

Blue theme (`#185FA5`). English only for now; Tamil comes in phase 3.

## What is in this first version
Sign in (with server address) and forced password change, home with counts and service tiles, search,
customer cards, customer details (password hidden behind an eye icon, Call, Open in Maps), add / edit /
delete, Field tasks (pending installations and "Location needed"), and GPS capture for installation and
location. Admin screens (staff, services, card fields, import) are phase 3 and still use `/docs`.

## One-time setup on the Mac
1. `brew install --cask flutter`
2. `brew install --cask android-studio`, open it once and finish the setup wizard (it installs the Android SDK).
3. `flutter doctor --android-licenses` (press `y` to accept) then `flutter doctor`. Fix anything marked with a red cross for Android.

## Create the project files (run in this `mobile` folder)
```bash
flutter create --org in.pcs --project-name pcs_app .
grep -c PcsApp lib/main.dart      # must print 1 or more (means our code was kept)
python3 tools/patch_android.py    # adds permissions, plain-http access, minSdk
flutter pub get
flutter analyze                   # send me any lines marked "error"
flutter test
```
Lines marked "info" or "warning" (for example about `value` being deprecated) are safe to ignore.

## Run it
- Emulator: open Android Studio > Device Manager > create a phone, start it. Server address in the app: `http://10.0.2.2:8000`
- Real phone: Settings > About phone > tap Build number 7 times > Developer options > USB debugging, then plug in the cable.
  Server address in the app: `http://<your Mac IP>:8000` (find it with `ipconfig getifaddr en0`). The phone must be on the same Wi-Fi.

```bash
flutter devices      # your phone/emulator must be listed
flutter run
```

## Make an APK for staff phones
```bash
flutter build apk --release
```
The file is `build/app/outputs/flutter-apk/app-release.apk`. Send it to the phone and install it
(Android asks you to allow installs from that source).
