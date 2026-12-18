#!/usr/bin/env bash
set -euo pipefail

: "${API_BASE_URL:?Set API_BASE_URL in the Vercel project environment variables.}"

# Use the same Flutter release as the development environment.
FLUTTER_VERSION="${FLUTTER_VERSION:-3.47.7}"
if [ ! -x .flutter-sdk/bin/flutter ]; then
  git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git .flutter-sdk
fi
export PATH="$PWD/.flutter-sdk/bin:$PATH"
export CI=true
export FLUTTER_SUPPRESS_ANALYTICS=true
flutter config --no-analytics
flutter pub get
flutter build web --release \
  --dart-define="API_BASE_URL=$API_BASE_URL" \
  --dart-define="KAKAO_JAVASCRIPT_APP_KEY=${KAKAO_JAVASCRIPT_APP_KEY:-}" \
  --dart-define="SHARE_LINK_URL=${SHARE_LINK_URL:-}"

# 웹 회원 탈퇴 페이지(web/delete-account.html)는 Flutter 밖이라 dart-define을 못 읽어요.
# 빌드 결과물의 서버 주소 자리 표시를 실제 주소로 바꿔요. (주소를 저장소에 쓰지 않기 위해)
# (bash 치환은 버전마다 따옴표·& 처리가 달라서 Node로 글자 그대로 바꿔요)
DELETE_PAGE=build/web/delete-account.html
node -e '
  const fs = require("fs");
  const file = process.argv[1];
  const page = fs.readFileSync(file, "utf8");
  fs.writeFileSync(
    file,
    page.split("\x27__API_BASE_URL__\x27").join(JSON.stringify(process.env.API_BASE_URL)),
  );
' "$DELETE_PAGE"
if grep -q "__API_BASE_URL__" "$DELETE_PAGE"; then
  echo "delete-account.html: 서버 주소를 넣지 못했어요." >&2
  exit 1
fi
