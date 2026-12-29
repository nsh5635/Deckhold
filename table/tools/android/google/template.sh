#!/bin/sh
# Makes the empty Android app that tools/android/build.sh fills with the game: that of Godot, with DeckholdGoogle in it
# (the sheet of Google accounts, Google Analytics). Only needed again for another Godot version or when the Java changes.
# Usage: template.sh <android_source.zip of Godot's export templates> <cloud.json> <new folder outside the repository>
# Needs a JDK 17+, an Android SDK (ANDROID_HOME) and dl.google.com. Leaves <folder>/deckhold_template.apk, which holds the
# names of our Firebase project, so it does not belong into the repository either.
set -eu
[ $# -eq 3 ] || { echo "usage: $0 <android_source.zip> <cloud.json> <new folder>" >&2; exit 2; }
here=$(cd "$(dirname "$0")" && pwd)
zip=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
cloud=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
mkdir -p "$3" && cd "$3"
case "$(pwd)/" in "$(cd "$here/../../../.." && pwd)"/*) echo "the folder must be outside the repository" >&2; exit 2;; esac
[ -e build ] && { echo "$3/build is already there" >&2; exit 2; }
mkdir build && cd build
unzip -q "$zip"
# Android Studio's JDK is Java 25, which needs Gradle 9.1 or newer, and that a newer Android plugin and Kotlin
sed -i -e "s/androidGradlePlugin: '8.6.1'/androidGradlePlugin: '8.13.2'/" -e "s/kotlinVersion      : '2.1.21'/kotlinVersion      : '2.2.21'/" config.gradle
sed -i -e 's/gradle-8.11.1-bin/gradle-9.1.0-bin/' gradle/wrapper/gradle-wrapper.properties
value() { sed -n "s/.*\"$1\": *\"\([^\"]*\)\".*/\1/p" "$cloud"; }
# the game code is added the way Godot itself adds plugins: sources, libraries, and a line in the manifest
mkdir -p src/main/java res/values
cp -r "$here/src/com" src/main/java/
cat > res/values/deckhold_firebase.xml <<X
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="google_app_id" translatable="false">$(value android_id)</string>
    <string name="google_api_key" translatable="false">$(value key)</string>
    <string name="project_id" translatable="false">$(value project)</string>
    <string name="gcm_defaultSenderId" translatable="false">$(value android_id | cut -d: -f2)</string>
</resources>
X
cat >> build.gradle <<X

dependencies {
    implementation "androidx.credentials:credentials:1.3.0"
    implementation "androidx.credentials:credentials-play-services-auth:1.3.0"
    implementation "com.google.android.libraries.identity.googleid:googleid:1.1.1"
    implementation platform("com.google.firebase:firebase-bom:35.3.0")
    implementation "com.google.firebase:firebase-analytics"
}
X
manifest=src/main/AndroidManifest.xml
grep -q 'xmlns:tools' "$manifest"
# no advertising id: the game shows no advertisements. No providers beside Godot's own: its export writes the same
# authority into every one of them, and Android does not take that. DeckholdGoogle wakes Firebase itself.
sed -i.bak -e 's#</application>#<meta-data android:name="org.godotengine.plugin.v2.DeckholdGoogle" android:value="com.deckhold.google.DeckholdGoogle" /><meta-data android:name="google_analytics_adid_collection_enabled" android:value="false" /><provider android:name="com.google.firebase.provider.FirebaseInitProvider" android:authorities="none.firebase" tools:node="remove" /><provider android:name="androidx.startup.InitializationProvider" android:authorities="${applicationId}.androidx-startup" tools:node="remove" /></application>#' \
	-e 's#</manifest>#<uses-permission android:name="com.google.android.gms.permission.AD_ID" tools:node="remove" /><uses-permission android:name="android.permission.ACCESS_ADSERVICES_AD_ID" tools:node="remove" /><uses-permission android:name="android.permission.ACCESS_ADSERVICES_ATTRIBUTION" tools:node="remove" /></manifest>#' "$manifest"
rm "$manifest.bak"
chmod +x gradlew
./gradlew --no-daemon --max-workers=2 -Dorg.gradle.jvmargs=-Xmx1536m assembleStandardRelease \
	-Pexport_package_name=com.deckhold.table -Pexport_enabled_abis='arm64-v8a|x86_64' -Pperform_signing=false -Pperform_zipalign=false \
	-Pandroid.enableResourceOptimizations=false -PdoNotStrip=1 # Godot finds the icons by their full names; its libraries are stripped already
apk=$(find . -path '*outputs/apk*' -name '*.apk' | grep -i release | head -1)
cp "$apk" ../deckhold_template.apk
ls -l ../deckhold_template.apk
