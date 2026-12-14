# Skill Exchange AI

The Vercel project serves the checked-in Flutter release bundle from public/. The root opens the interactive web app, and /SkillExchangeAI.apk downloads the Android release.

Leave **Use Firebase account** enabled on both clients to use the same email, profile, and messages. Demo and device-only accounts remain local; they are not migrated. Enable Email/Password authentication and create the default Firestore database in the configured Firebase project. Publish the rules in [firebase/firestore.rules](firebase/firestore.rules) before signing up.

With Flutter 3.41.9 installed, run flutter pub get and flutter build web --release --no-web-resources-cdn --dart-define-from-file=firebase/client-config.json to rebuild. Copy the contents of build/web/ to public/ and preserve the APK.
