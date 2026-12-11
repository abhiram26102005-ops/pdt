# Skill Exchange AI

The Vercel project serves the checked-in Flutter release bundle from public/. The root opens the interactive web app, and /SkillExchangeAI.apk downloads the Android release.

The demo saves data in browser-local storage. Each browser has its own progress.

With Flutter 3.41.9 installed, run flutter pub get and flutter build web --release --no-web-resources-cdn to rebuild. Copy the contents of build/web/ to public/ and preserve the APK.
