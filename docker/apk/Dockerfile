# Compila la app Flutter para Android SIN instalar Android Studio en Windows.
# Imagen verificada: ghcr.io/gmeligio/flutter-android (usuario no root "flutter").
#   Pruebas:  docker build -f docker/apk/Dockerfile --target test .
#   APK:      docker build -f docker/apk/Dockerfile --target apk --build-arg API_BASE_URL=http://IP:8000 -t campuslab-apk .
FROM ghcr.io/gmeligio/flutter-android:3.47.7 AS base

USER root
RUN mkdir -p /app && chown flutter:flutter /app
USER flutter
WORKDIR /app

# 1) Dependencias (capa en cache mientras no cambie pubspec.yaml)
COPY --chown=flutter:flutter mobile/pubspec.yaml mobile/analysis_options.yaml ./
RUN flutter pub get

# 2) Codigo fuente
COPY --chown=flutter:flutter mobile/ ./

# 3) Proyecto Android generado con la MISMA version de Flutter (evita desajustes de Gradle/AGP)
RUN flutter create --platforms=android --org ec.upse --project-name campuslab . \
 && rm -f test/widget_test.dart

# 4) Ajustes de Android: permisos de red, configuracion de seguridad de red, sin copias de seguridad
COPY --chown=flutter:flutter docker/apk/android-overlay/ ./android/
RUN M=android/app/src/main/AndroidManifest.xml \
 && sed -i 's#<manifest xmlns:android="http://schemas.android.com/apk/res/android">#&\n    <uses-permission android:name="android.permission.INTERNET"/>\n    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>#' "$M" \
 && sed -i 's#<application#<application android:networkSecurityConfig="@xml/network_security_config" android:allowBackup="false"#' "$M" \
 && sed -i 's#android:label="campuslab"#android:label="CampusLab"#' "$M" \
 && grep -q 'android.permission.INTERNET' "$M" \
 && grep -q 'networkSecurityConfig' "$M" \
 && grep -q 'ec.upse.campuslab' android/app/build.gradle* \
 && echo "AndroidManifest ajustado:" && cat "$M"

CMD ["sh"]

# --- Analisis estatico + pruebas unitarias ---
FROM base AS test
RUN flutter analyze --no-fatal-infos && flutter test

# --- APK release ---
FROM base AS apk
ARG API_BASE_URL=http://10.0.2.2:8000
RUN flutter build apk --release --dart-define=API_BASE_URL=${API_BASE_URL} \
 && cp build/app/outputs/flutter-apk/app-release.apk /app/campuslab.apk \
 && ls -la /app/campuslab.apk
