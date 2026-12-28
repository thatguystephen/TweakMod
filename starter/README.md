# TweakMod starter

The SwiftUI app displays whether the optional marker package loaded. The marker
declares one Objective-C class and has no hooks. Its filter matches only
`com.thatguystephen.TweakMod`. The sample targets iPhone, iOS 15 or later,
and arm64. The package assumes a compatible rootless environment.

## Codex Cloud

Create an environment for `thatguystephen/TweakMod` on desktop or web.
Use the default tools with Python 3. No setup script, signing key, or device
connection is needed. Publish it and start a task on the branch with these files.

Try asking Codex to run `python3 starter/ci/check.py` and preview
`MarkerStatus` from `starter/app/TweakModApp.swift`. The expected baseline
is **App running on its own**. A browser preview cannot load the marker.

## Native build

Once the workflow is on the default branch, open **Actions → Build TweakMod
starter → Run workflow**. It runs only on request. Check your Actions allowance
first. GitHub supplies the Mac and Xcode. The workflow uses Theos with the
runner's iPhone SDK and records the Xcode and SDK versions in the log.
Download the artifact from the completed run within seven days.

- `TweakMod-unsigned.ipa` needs signing and provisioning for ordinary iOS installation.
- The rootless `.deb` contains only the marker library and its filter.
- Run `shasum -a 256 -c SHA256SUMS` inside the extracted artifact to check both files.

On a Mac with Xcode, open `starter/app/TweakMod.xcodeproj` to run the app.
To reproduce the combined build on macOS, set `THEOS` to the recursive checkout
specified in the workflow, install its listed prerequisites, and run
`bash starter/ci/build.sh`. Output goes to `starter/build/artifacts/`.

## Device check

Confirm the phone's iOS build, package format and app signing method first.
The signed app must retain its bundle ID for the filter to match. Verify the
baseline on the phone, then relaunch with the marker installed on a compatible
test device. Expect **Marker loaded**. Remove the marker and relaunch to verify
the baseline returns. The workflow never installs or publishes either package.
