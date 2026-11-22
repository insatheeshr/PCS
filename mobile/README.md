# Mobile app (phase 2)

Flutter app for Android, blue theme (`#185FA5`), English and Tamil.

Planned packages: `dio` (API), `flutter_secure_storage` (login token), `geolocator` (GPS, with the
mock-location flag), `flutter_localizations` + ARB files (English and Tamil), a state-management
package such as Riverpod.

Screens, in build order: Login, Home and dashboard, Customer cards, Customer details, Field tasks,
Complete installation, Capture location, My profile, then the admin screens. The API contract is
served at `/docs` by the backend.

Create the project from this folder with `flutter create --org in.pcs --project-name pcs_app .`
