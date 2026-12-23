# Experimental iPadOS target (A16, iPadOS 27.0.1)

This branch is a **first implementation candidate**, not a verified working iPad port. It has not yet been compiled against an Apple SDK or tested on a device. No translated game code or assets are included. Keep all generated binaries and game data private and obey the upstream project's terms. The upstream macOS target remains the default.

## On your Mac
Install Xcode with a device SDK that supports iPadOS 27.0.1 and select it using xcode-select. Install Homebrew LLVM and LDC. Python 3 is required for translation.

```sh
git clone --recursive -b ipad-port https://github.com/checklist2012/Bloodlines-MacOS-Metal.git
cd Bloodlines-MacOS-Metal
brew install llvm ldc
export LLVM="$(brew --prefix llvm)/bin"
sh tools/build_tools.sh
sh tools/build_ios_probe.sh
```

The probe produces `build/ios/probe/BloodlinesProbe.ipa` (unsigned by default; needs regular signing). It uses the actual VM implementation and synthetic LLasm arithmetic fixture to test guest-address roundtrips, allocation, direct and indirect cdecl plus stdcall, Metal 4 capabilities and BC compression. It contains no game data. Install with a normal signing workflow, launch on a physical iPad without a debugger, record the displayed result and repeat cold starts. If the probe fails, do not proceed to the full runtime until resolved.

Full game build, after the probe succeeds:

```sh
sh tools/build_ios.sh "/path/to/your/supported/GOG/Bloodlines"
```

This re-runs pinned-hash translation for iOS, compiles the iOS runtime, links all translated module objects into the executable and produces `build/ios/app/Bloodlines.ipa`. It never uploads the inputs or output. The original game files must match modules/hashes.txt; this branch does not relax hashes. Host tools are shared, native objects are isolated in build/ios.

For runtime-only changes, if every module was already translated for iOS from the
same supported files and the same toolchain, reuse those objects:
```sh
REUSE_MODULES=1 sh tools/build_ios.sh "/path/to/your/supported/GOG/Bloodlines"
```
Do not use this option after changing module patches, DLL versions or the translator.

The IPA is unsigned by default, not directly installable. Use your normal development signing or sideloading flow. The script can instead sign during packaging if you already have an installed signing identity, matching mobile provisioning profile and a file of entitlements authorized by that profile:
```sh
SIGN_IDENTITY="Apple Development: YOUR NAME (TEAM)" \
PROFILE="/path/to/profile.mobileprovision" \
ENTITLEMENTS="/path/to/entitlements.plist" \
BUNDLE_ID="your.registered.bundle.id" \
sh tools/build_ios.sh "/path/to/your/supported/GOG/Bloodlines"
```
Never commit certificates, profiles or generated IPAs. Enable Developer Mode for development installation if requested by iPadOS. No JIT, jailbreak, TrollStore, private entitlements or debug-assisted execution is required by this design.

In Files → On My iPad → Bloodlines, create `Game` and copy the original game data so `Game/Vampire` exists, preserving the original directory layout. Start the app. It has a basic touch overlay, controller mapping, a UIKit-managed Metal layer, and a RemoteIO audio backend candidate. Saving is routed to Documents/Saves; keep app data backed up.

## What is not verified yet
- Xcode / iphoneos compilation, LLVM relocation and actual on-device signing.
- 4 GiB guest address window placement across repeated cold launches, memory pressure and larger game image.
- All translated modules loading, D3D9 shaders and BC texture upload, game menus/save, audio interruptions, controller/touch coexistence, and app suspend/resume. The probe checks BC support but there is no BC fallback decoder yet.
- Host regression tests on macOS and fidelity/performance on A16. The optional FSR 4 dependency is not linked and enhancements are disabled initially.
- This is not a permanent install and there is no unsigned executable-memory bypass. If the platform cannot satisfy a runtime invariant, diagnose it rather than bypassing signing or pointer checks.
- No promise of a working full-game IPA until compilation and device tests are supplied.

Please report the complete build errors from the Mac and probe's result before attempting further optimizations.
