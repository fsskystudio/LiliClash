#!/bin/bash
# 狸哩clash 构建脚本。脚本所在目录就是项目根，源码在 ./src。
# 所有路径都可用环境变量覆盖，默认值沿用原构建机布局
# （$HOME/workspace/tools、$HOME/jdk、$HOME/android-sdk），换机器时按需覆盖：
#   TOOLS_HOME / FLUTTER_HOME / GO_HOME / JAVA_HOME / ANDROID_HOME /
#   CARGO_HOME / RUSTUP_HOME / GRADLE_USER_HOME / CACERTS ...
set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC_DIR="$SCRIPT_DIR/src"

# 参数：默认构建正式版；--beta 构建可与正式版并存安装的测试版
# （包名 com.fsskystudio.liliclash.beta，桌面名「狸哩Clash Beta」）。
BETA=0
for arg in "$@"; do
  case "$arg" in
    --beta) BETA=1 ;;
    -h|--help)
      echo "用法: $0 [--beta]"
      echo "  --beta   构建可并存安装的 Beta 测试版（包名后缀 .beta，名称 狸哩Clash Beta）"
      exit 0
      ;;
    *)
      echo "未知参数: $arg（可用 --help 查看用法）" >&2
      exit 2
      ;;
  esac
done

TOOLS_HOME="${TOOLS_HOME:-$HOME/workspace/tools}"
export JAVA_HOME="${JAVA_HOME:-$HOME/jdk}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/android-sdk}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$ANDROID_HOME}"
export FLUTTER_HOME="${FLUTTER_HOME:-$TOOLS_HOME/flutter}"
export GO_HOME="${GO_HOME:-$TOOLS_HOME/go}"
export CARGO_HOME="${CARGO_HOME:-$TOOLS_HOME/cargo}"
export RUSTUP_HOME="${RUSTUP_HOME:-$TOOLS_HOME/rustup}"
export GOPATH="${GOPATH:-$TOOLS_HOME/gopath}"
export GOCACHE="${GOCACHE:-$TOOLS_HOME/gocache}"
export GOFLAGS="${GOFLAGS:--buildvcs=false}"
export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-1}"
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-$TOOLS_HOME/gradle-home}"
export GRADLE_OPTS="${GRADLE_OPTS:--Djava.net.preferIPv4Stack=true -Duser.home=$HOME}"
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:--Duser.home=$HOME -Djava.net.preferIPv4Stack=true}"

# 可选：自建/系统 CA 证书信任库（原构建机代理环境需要）。设置 CACERTS
# 指向 cacerts 文件即可，或把文件放在 $TOOLS_HOME/cacerts 自动启用。
if [ -z "${CACERTS:-}" ] && [ -f "$TOOLS_HOME/cacerts" ]; then
  CACERTS="$TOOLS_HOME/cacerts"
fi
if [ -n "${CACERTS:-}" ]; then
  export JAVA_TOOL_OPTIONS="$JAVA_TOOL_OPTIONS -Djavax.net.ssl.trustStore=$CACERTS -Djavax.net.ssl.trustStorePassword=changeit"
fi

export PATH="$GO_HOME/bin:$FLUTTER_HOME/bin:$CARGO_HOME/bin:$JAVA_HOME/bin:$PATH"

# 工具链存在性检查（缺了就直说，别让 Flutter/Gradle 报看不懂的错）。
for tool in "$FLUTTER_HOME/bin/flutter" "$JAVA_HOME/bin/java"; do
  if [ ! -x "$tool" ]; then
    echo "⚠️  找不到可执行文件：$tool（可用 FLUTTER_HOME / JAVA_HOME 覆盖路径）" >&2
  fi
done
if [ ! -d "$ANDROID_HOME" ]; then
  echo "⚠️  找不到 Android SDK 目录：$ANDROID_HOME（可用 ANDROID_HOME 覆盖路径）" >&2
fi

# 写入 sdk.dir，同时保留 local.properties 里已有的其他键（如 flutter.sdk）。
ANDROID_DIR="$SRC_DIR/android"
LOCAL_PROPS="$ANDROID_DIR/local.properties"
if [ -f "$LOCAL_PROPS" ]; then
  grep -v '^sdk\.dir=' "$LOCAL_PROPS" > "$LOCAL_PROPS.tmp" || true
else
  : > "$LOCAL_PROPS.tmp"
fi
echo "sdk.dir=$ANDROID_HOME" >> "$LOCAL_PROPS.tmp"
mv "$LOCAL_PROPS.tmp" "$LOCAL_PROPS"

# 发布签名检查：android/app/build.gradle.kts 需要 android/app/keystore.jks，
# 并且 android/local.properties 里有 storePassword / keyAlias / keyPassword。
# 缺了不会中断（Gradle 会退回 debug 签名，照样能装能用），但必须大声提醒。
RELEASE_KEYSTORE="$ANDROID_DIR/app/keystore.jks"
RELEASE_SIGNING_OK=1
for key in storePassword keyAlias keyPassword; do
  if ! grep -qE "^${key}=" "$LOCAL_PROPS"; then
    RELEASE_SIGNING_OK=0
  fi
done
if [ ! -f "$RELEASE_KEYSTORE" ] || [ "$RELEASE_SIGNING_OK" != "1" ]; then
  echo "" >&2
  echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!" >&2
  echo "!! ⚠️  警告：发布签名密钥不完整，本次将用 debug 钥匙签名       !!" >&2
  echo "!!                                                            !!" >&2
  echo "!! 缺少：                                                     !!" >&2
  if [ ! -f "$RELEASE_KEYSTORE" ]; then
    echo "!!   - $RELEASE_KEYSTORE" >&2
  fi
  for key in storePassword keyAlias keyPassword; do
    if ! grep -qE "^${key}=" "$LOCAL_PROPS"; then
      echo "!!   - $LOCAL_PROPS 里的 ${key}=" >&2
    fi
  done
  echo "!!                                                            !!" >&2
  echo "!! debug 签名可以安装使用，但签名与线上版不同，不能覆盖安装，  !!" >&2
  echo "!! 且无法上架/更新；正式发版前请补齐 keystore.jks 与          !!" >&2
  echo "!! local.properties（或 key.properties）里的签名配置。        !!" >&2
  echo "!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!" >&2
  echo "" >&2
  sleep 2
fi

cd "$SRC_DIR" || exit 1
if [ "$BETA" = "1" ]; then
  # Gradle 直接把 ORG_GRADLE_PROJECT_* 环境变量当成 project property，
  # 比 --android-project-arg 兼容更多 Flutter 版本。
  export ORG_GRADLE_PROJECT_liliBeta=true
  echo "🍃 Beta 测试版：applicationId=com.fsskystudio.liliclash.beta（与正式版共存）"
fi
flutter build apk --release --dart-define=APP_ENV=stable --target-platform android-arm64 --split-per-abi -v
BUILD_EXIT=$?
echo BUILD_EXIT=$BUILD_EXIT
ls -lh build/app/outputs/flutter-apk/ 2>/dev/null
if [ "$BETA" = "1" ] && [ "$BUILD_EXIT" = "0" ]; then
  # 复制一份带 beta 字样的文件名，避免和正式版 APK 混淆。
  for apk in build/app/outputs/flutter-apk/app-*-release.apk; do
    [ -f "$apk" ] || continue
    beta_apk="${apk/app-/lili-clash-beta-}"
    cp -f "$apk" "$beta_apk"
    echo "Beta APK: $beta_apk"
  done
  ls -lh build/app/outputs/flutter-apk/lili-clash-beta-*.apk 2>/dev/null
fi
