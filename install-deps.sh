#!/bin/bash -e

# TizenTube Cobalt - Install Build Dependencies Script
# Based on .github/workflows/android_release.yaml

set -e

CORES=$(nproc)
echo Using $CORES cores for installation

echo Updating package lists...
sudo apt update

echo Installing build dependencies...
sudo apt install -qqy --no-install-recommends bison clang libasound2-dev libgles2-mesa-dev libglib2.0-dev libxcomposite-dev libxi-dev libxrender-dev nasm ninja-build python3-venv ccache gcc-multilib g++-multilib libc6-dev-i386 wget unzip -y

echo Setting up ccache...
ccache --max-size=15G

echo Checking for GN tool...
if ! command -v gn &> /dev/null; then
    echo Installing GN...
    wget -q https://chrome-infra-packages.appspot.com/dl/gn/gn/linux-amd64/+/latest -O gn.zip
    unzip -o gn.zip -d gn_bin
    sudo mv gn_bin/gn /usr/local/bin/gn
    sudo chmod +x /usr/local/bin/gn
    rm -rf gn.zip gn_bin
    echo GN installed successfully
else
    echo GN already installed
fi

echo Checking for Android SDK...
if [ -z '$ANDROID_HOME' ] || [ ! -d '$ANDROID_HOME' ]; then
    echo Downloading Android SDK...
    bash ./starboard/android/shared/download_sdk.sh
else
    echo Android SDK already exists
fi

echo Downloading Clang...
bash ./starboard/tools/download_clang.sh

echo Ensuring Android debug keystore exists...
if [ ! -f '$HOME/.android/debug.keystore' ]; then
    mkdir -p '$HOME/.android'
    keytool -genkey -v -keystore '$HOME/.android/debug.keystore' -storepass android -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Android Debug,O=Android,C=US'
fi

echo Dependencies installed successfully!
