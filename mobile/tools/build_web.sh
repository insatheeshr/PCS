#!/bin/sh
# Build the web version of the PCS app and put it where the server serves it (/app/).
# Run from anywhere:  sh mobile/tools/build_web.sh
set -e
cd "$(dirname "$0")/.."

# Adds the web platform files the first time (does not touch your code).
if [ ! -f web/index.html ]; then
  flutter create --platforms=web .
fi

# Bundle Flutter's web engine with the app so it also works without internet;
# older Flutter versions do not know this option, so fall back without it.
flutter build web --release --base-href /app/ --no-web-resources-cdn \
  || flutter build web --release --base-href /app/

rm -rf ../backend/app/web
cp -R build/web ../backend/app/web
echo ""
echo "Done. The web app is in backend/app/web."
echo "Upload the backend folder to the NAS (docker/pcs) and Build the pcs project."
echo "Then open http://<NAS IP>:8000/app/ in a browser."
