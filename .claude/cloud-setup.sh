#!/bin/bash
# Cloud environment setup script. Not run from the repo: paste this into the
# claude.ai environment settings (Setup script). Its result is cached, so new
# sessions start with fvm, the Flutter SDK and the Android SDK already installed.
# Needs dl.google.com in the environment's allowed hosts.
set -euo pipefail

# fvm.app and GitHub release downloads are blocked, so bootstrap fvm from a
# standalone Dart SDK + pub.dev.
if [ ! -x /opt/dart-sdk/bin/dart ]; then
  curl -fsSL -o /tmp/dart.zip https://storage.googleapis.com/dart-archive/channels/stable/release/latest/sdk/dartsdk-linux-x64-release.zip
  unzip -q -o /tmp/dart.zip -d /opt && rm /tmp/dart.zip
fi
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
command -v fvm >/dev/null || dart pub global activate fvm

# Pre-fetch the Flutter SDK pinned in each cloned repo's .fvmrc, so the
# cached environment already has it.
shopt -s nullglob
for rc in /home/user/*/.fvmrc; do
  (cd "$(dirname "$rc")" && fvm install --setup)
done

# Android SDK, so the APK and Kotlin unit tests can be built here.
export ANDROID_HOME=/opt/android-sdk
sdkmanager="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
if [ ! -x "$sdkmanager" ]; then
  curl -fsSL -o /tmp/cmdline-tools.zip https://dl.google.com/android/repository/commandlinetools-linux-17093898_latest.zip
  mkdir -p "$ANDROID_HOME/cmdline-tools"
  unzip -q -o /tmp/cmdline-tools.zip -d "$ANDROID_HOME/cmdline-tools"
  mv "$ANDROID_HOME/cmdline-tools/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
  rm /tmp/cmdline-tools.zip
fi
yes | "$sdkmanager" --licenses >/dev/null || true
"$sdkmanager" "platform-tools" "build-tools;36.0.0" "ndk;28.2.13676358" "cmake;3.22.1" \
  "platforms;android-34" "platforms;android-35" "platforms;android-36" >/dev/null

mkdir -p "$HOME/.gradle/init.d"
cat > "$HOME/.gradle/init.d/maven-central-mirror.gradle" <<'GRADLE'
// Maven Central rate-limits cloud containers, so use Google's mirror of it.
def mirror = 'https://maven-central.storage-download.googleapis.com/maven2/'
def useMirror = { repositories ->
    repositories.configureEach {
        if (it instanceof MavenArtifactRepository && it.url.host == 'repo.maven.apache.org') {
            it.url = uri(mirror)
        }
    }
}
beforeSettings { settings ->
    // Ahead of the plugin portal, which otherwise redirects to Maven Central.
    settings.pluginManagement.repositories.maven { url = mirror }
    settings.pluginManagement.repositories.google()
    settings.pluginManagement.repositories.gradlePluginPortal()
    useMirror(settings.pluginManagement.repositories)
    useMirror(settings.buildscript.repositories)
    useMirror(settings.dependencyResolutionManagement.repositories)
}
allprojects {
    buildscript.repositories.maven { url = mirror }
    useMirror(buildscript.repositories)
    useMirror(repositories)
}
GRADLE
