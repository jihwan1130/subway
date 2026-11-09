#!/usr/bin/env bash
# Vercel 빌드 스크립트.
#
# Vercel 빌드 이미지에는 Flutter SDK 가 없어서 매 빌드마다 받아 쓴다.
# UI 시안을 링크로 공유하기 위한 용도이며, 앱 출시 빌드와는 무관하다.
set -euo pipefail

FLUTTER_VERSION="stable"
FLUTTER_DIR="$PWD/.flutter-sdk"

export FLUTTER_SUPPRESS_ANALYTICS=true
export PUB_CACHE="$PWD/.pub-cache"

if [ ! -d "$FLUTTER_DIR" ]; then
  echo "▶ Flutter SDK ($FLUTTER_VERSION) 내려받는 중…"
  git clone --depth 1 --branch "$FLUTTER_VERSION" \
    https://github.com/flutter/flutter.git "$FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"

# git 이 SDK 디렉터리를 'dubious ownership' 으로 거부하는 경우 방지
git config --global --add safe.directory "$FLUTTER_DIR" || true

flutter --version
flutter config --enable-web
flutter pub get

# .env 는 git에 올리지 않으므로 빌드 서버에는 없다. pubspec.yaml 이 asset으로
# 등록해 둔 파일이라 없으면 빌드가 실패하니, 없으면 Vercel 프로젝트 환경변수로
# 채우거나(권장) 빈 파일로 대체해 빌드만 통과시킨다.
if [ ! -f .env ]; then
  {
    echo "SEOUL_SUBWAY_ARRIVAL_API_KEY=${SEOUL_SUBWAY_ARRIVAL_API_KEY:-}"
    echo "SEOUL_SUBWAY_POSITION_API_KEY=${SEOUL_SUBWAY_POSITION_API_KEY:-}"
  } > .env
fi

flutter build web --release --no-tree-shake-icons

echo "✔ build/web 생성 완료"
