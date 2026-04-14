#!/bin/bash -e

# TizenTube Cobalt - Build Script
# Based on .github/workflows/android_release.yaml

set -e

CORES=$(nproc)
echo Using $CORES cores for building

export NINJA_STATUS='[%e sec | %f/%t %u remaining | %c/sec] '

mkdir -p /home/akshay/TizenTubeCobalt/python_path
ln -sf /usr/bin/python3 /home/akshay/TizenTubeCobalt/python_path/python
export PATH=/home/akshay/TizenTubeCobalt/python_path:$PATH
export PYTHONPATH=/home/akshay/TizenTubeCobalt:$PYTHONPATH

CLANG_VERSION=17-init-8029-g27f27d15-3
CLANG_DIR=/home/akshay/starboard-toolchains/x86_64-linux-gnu-clang-chromium-${CLANG_VERSION}
if [ ! -d $CLANG_DIR ]; then
    echo Downloading Clang toolchain...
    mkdir -p $CLANG_DIR
    curl -s https://commondatastorage.googleapis.com/chromium-browser-clang/Linux_x64/clang-llvmorg-${CLANG_VERSION}.tgz | tar xzC $CLANG_DIR
    curl -s https://commondatastorage.googleapis.com/chromium-browser-clang/Linux_x64/llvm-code-coverage-llvmorg-${CLANG_VERSION}.tgz | tar xzC $CLANG_DIR
    echo ${CLANG_VERSION} > $CLANG_DIR/cr_build_revision
    echo Clang toolchain downloaded
fi

TARGET_ARCH=${1:-arm64}
TARGET_CPU=${2:-arm64}

case $TARGET_ARCH in
    arm64)
        PLATFORM=android-arm64
        ;;
    arm)
        PLATFORM=android-arm
        ;;
    *)
        echo Unknown platform: $TARGET_ARCH
        echo Usage: $0 [arm64|arm] [arm64|arm]
        exit 1
        ;;
esac

OUT_DIR=out/android-${TARGET_ARCH}_gold

echo Building Cobalt for $PLATFORM target_cpu=$TARGET_CPU
echo Output directory: $OUT_DIR

if [ ! -d $OUT_DIR ]; then
    echo Generating build with GN...
    printf 'target_platform=%s target_os=android target_cpu=%s build_type=gold sb_api_version=15' $PLATFORM $TARGET_CPU > /tmp/gn_args_${TARGET_ARCH}.txt
    gn gen $OUT_DIR --args-file=/tmp/gn_args_${TARGET_ARCH}.txt
    gn check $OUT_DIR
fi

echo Starting build...
export PATH=/home/akshay/TizenTubeCobalt/python_path:$PATH
ninja -C $OUT_DIR cobalt_install

echo Build completed successfully!
echo APK location: $OUT_DIR/cobalt.apk