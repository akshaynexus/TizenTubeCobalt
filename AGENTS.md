# TizenTubeCobalt Agent Guide

## Project Overview

TizenTubeCobalt is a custom build of **Cobalt** (Google's lightweight HTML5 app runtime for embedded devices) with:
- Ad blocking
- SponsorBlock (skip sponsored video segments)
- Video speed control
- DeArrow (remove clickbait titles/thumbnails)
- User agent spoofing

## Directory Structure

| Directory | Purpose |
|-----------|---------|
| `cobalt/` | Main app (DOM, media, rendering, network) |
| `starboard/` | Platform abstraction layer (Android, Linux, etc.) |
| `base/` | Chromium base utilities |
| `third_party/` | External libs (FFmpeg, Skia, boringssl, Opus, etc.) |
| `build/` | Build system (GN + Ninja) |
| `tools/` | Development tools |
| `docker/` | Docker configurations |
| `.github/workflows/` | CI/CD build pipelines |

---

## Build System

### Build Tool
- **GN** (Generate Ninja) - Generates Ninja build files
- **Ninja** - Executes the actual build

### Config Files
- `BUILD.gn` - Main build configuration
- `.gn` - Root GN configuration
- `build.sh` - Main build script

### Output
- `out/android-arm64_gold/cobalt.apk` (ARM64)
- `out/android-arm_gold/cobalt.apk` (ARM 32-bit)

---

## Install Dependencies

```bash
./install-deps.sh
```

This installs:
- **System packages**: clang, nasm, ninja, ccache, bison, libasound2-dev, libgles2-mesa-dev, libglib2.0-dev, libxcomposite-dev, libxi-dev, libxrender-dev, gcc-multilib, g++-multilib
- **GN**: Downloads from `https://chrome-infra-packages.appspot.com/dl/gn/gn/linux-amd64/+/latest`
- **Android SDK**: Via `starboard/android/shared/download_sdk.sh` (installs build-tools, NDK, platforms)
- **Clang toolchain**: Via `starboard/tools/download_clang.sh` (version: `17-init-8029-g27f27d15-3`)
- **Debug keystore**: Creates `$HOME/.android/debug.keystore` for APK signing

### SDK Components Installed
- build-tools: 31.0.0, 34.0.0
- cmake: 3.22.1
- ndk: 25.2.9519653
- platforms: android-31, android-34

---

## Build Commands

```bash
# Build for ARM64 (recommended)
./build.sh arm64

# Build for ARM (32-bit)
./build.sh arm

# Manual GN generation
gn gen out/android-arm64_gold --args='target_platform="android-arm64" target_os="android" target_cpu="arm64" build_type="gold" sb_api_version=15'

# Manual build
ninja -C out/android-arm64_gold cobalt_install
```

### GN Build Args
| Arg | Values | Description |
|-----|--------|-------------|
| `target_platform` | android-arm64, android-arm | Target platform |
| `target_os` | android | Target OS |
| `target_cpu` | arm64, arm | Target CPU architecture |
| `build_type` | gold | Release build (production) |
| `sb_api_version` | 15 | Starboard API version |

---

## Architecture: How Addons Work

### Core Implementation: JavaScript Injection

The features (ad blocking, SponsorBlock, DeArrow, video speed) are **NOT** implemented in C++. They are injected as a **JavaScript user script** that runs in every web page context.

#### Injection Location
`cobalt/dom/document.cc` (line ~1238-1252) in `DispatchOnLoadEvent()`:

```cpp
scoped_refptr<HTMLHeadElement> current_head = this->head();
int64_t current_time = base::Time::Now().ToJavaTime() / 1000;
scoped_refptr<HTMLScriptElement> script =
    this->CreateElement("script")->AsHTMLElement()->AsHTMLScriptElement();
script->set_async(true);
script->set_src(
    "https://cdn.jsdelivr.net/npm/@foxreis/tizentube/dist/"
    "userScript.js?ver=" +
    std::to_string(current_time));
current_head->AppendChild(script);
```

The script is loaded from:
- **Primary**: `https://cdn.jsdelivr.net/npm/@foxreis/tizentube/dist/userScript.js`
- **Cache busting**: Timestamp query param (`?ver=...`) prevents caching

#### CSP Modifications

To allow the user script to communicate with external APIs, CSP was modified in `cobalt/csp/directive_list.cc` (line ~612):

```cpp
value.append(
    " sponsor.ajay.app dearrow-thumb.ajay.app "
    "cdn.jsdelivr.net api.github.com tizentube.6513006.xyz ");
```

Allowed domains:
- `sponsor.ajay.app` - SponsorBlock API
- `dearrow-thumb.ajay.app` - DeArrow thumbnails
- `cdn.jsdelivr.net` - CDN for user script
- `api.github.com` - GitHub API
- `tizentube.6513006.xyz` - Custom TizenTube server

---

## Custom H5vcc JavaScript APIs

TizenTubeCobalt exposes custom APIs to JavaScript via `cobalt/h5vcc/h5vcc_tizen_tube.cc`:

| Method | Description |
|--------|-------------|
| `InstallAppFromURL(url)` | Install app from URL (Android only) |
| `GetVersion()` | Get app version |
| `SetUserAgent(user_agent)` | Set custom user agent (persisted) |
| `GetArchitecture()` | Get device architecture |
| `SetFrameRate(frame_rate)` | Set video frame rate |

---

## User Agent Spoofing

The app spoofs its package name to appear as YouTube via `starboard/android/apk/app/src/main/java/dev/cobalt/coat/StarboardBridge.java`:
- Default: `com.google.android.youtube.tv/5.30.301`

---

## How to Add New Customizations

### Option 1: Modify the User Script (Recommended)

The user script is hosted at npm: `https://cdn.jsdelivr.net/npm/@foxreis/tizentube/dist/userScript.js`

To modify features:
1. Access the `@foxreis/tizentube` npm package source
2. Modify ad blocking, SponsorBlock, DeArrow, or speed control logic
3. Publish updates to npm

### Option 2: Modify C++ Code

#### Add New JavaScript Injection
Edit `cobalt/dom/document.cc` in `DispatchOnLoadEvent()`:

```cpp
// Add your script injection
scoped_refptr<HTMLScriptElement> script = ...;
script->set_src("https://your-cdn.com/your-script.js?ver=" + std::to_string(current_time));
current_head->AppendChild(script);
```

#### Add New CSP Domains
Edit `cobalt/csp/directive_list.cc` around line 612:

```cpp
value.append(" your-domain.com ");
```

#### Add New JavaScript API
1. Create/modify header: `cobalt/h5vcc/h5vcc_tizen_tube.h`
2. Create/modify implementation: `cobalt/h5vcc/h5vcc_tizen_tube.cc`
3. Register in IDL file if needed

### Option 3: Build Custom APK

```bash
# Clone, modify code, then build
./build.sh arm64
```

---

## Key Files Reference

| Purpose | File Path |
|---------|-----------|
| JS injection | `cobalt/dom/document.cc` |
| CSP allowlist | `cobalt/csp/directive_list.cc` |
| Custom APIs | `cobalt/h5vcc/h5vcc_tizen_tube.cc` |
| User agent | `starboard/android/apk/app/src/main/java/dev/cobalt/coat/StarboardBridge.java` |
| Build script | `build.sh` |
| Dependencies | `install-deps.sh` |
| CI/CD | `.github/workflows/android_release.yaml` |

---

## CI/CD GitHub Actions

The project uses GitHub Actions (`.github/workflows/android_release.yaml`) for automated builds:

- Trigger: On tag push (`v*`)
- Jobs: android-arm64, android-arm
- Outputs: `cobalt-android-arm64.apk`, `cobalt-android-arm.apk`

---

## Troubleshooting

### Common Issues
- **Missing GN**: Run `./install-deps.sh` or install manually
- **SDK errors**: Check `ANDROID_HOME` environment variable
- **Clang not found**: Ensure `starboard/tools/download_clang.sh` ran successfully
- **Build failures**: Try cleaning with `rm -rf out/android-*_gold` and rebuild

### Environment Variables
```bash
export ANDROID_HOME="${HOME}/starboard-toolchains/AndroidSdk"
export PYTHONPATH="${PWD}:${PYTHONPATH}"
export PATH="${PWD}/python_path:${PATH}"
```