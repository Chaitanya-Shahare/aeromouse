<img src="docs/assets/app-icon.png" width="128" height="128" alt="">

# AeroMouse

**Switch [AeroSpace](https://github.com/nikitabobko/AeroSpace) workspaces with your mouse or trackpad.** A small native macOS menu bar app that works without any setup beyond one permission.

![Three gestures: hold left and right and drag, swipe with three fingers, or press a side button](docs/assets/gestures.svg)

[Website](https://chaitanyashahare.com/aeromouse/) · [Install](#install) · [Troubleshooting](#troubleshooting) · [Known limits](#known-limits)

## Three ways to switch

| Gesture | Where it works | Next workspace | Previous workspace |
| --- | --- | --- | --- |
| Hold left and right buttons, then drag | anywhere | drag left | drag right |
| Swipe with three fingers | trackpad | swipe left | swipe right |
| Press a side button | menu bar, wallpaper, gaps between windows | forward | back |

- **One switch per gesture.** Release the buttons or lift your fingers before the next one.
- **One monitor.** Only the workspaces of the monitor under the pointer are used, including empty ones. They wrap around at the ends.
- **Side buttons still work in apps.** Over an app window, back and forward do what they always do.

### Sensitivity

If a gesture switches too easily or takes too much movement, choose another level under **Drag Sensitivity** or **Swipe Sensitivity** in the AeroMouse menu. It applies at once.

| Level | Drag, on screen | Swipe, on the trackpad |
| --- | --- | --- |
| Highest | 20 points | 9 mm |
| High | 30 points | 12 mm |
| **Default** | 50 points | 18 mm |
| Low | 90 points | 25 mm |
| Lowest | 150 points | 35 mm |

## Requirements

- macOS 13 or later
- [AeroSpace](https://github.com/nikitabobko/AeroSpace), installed and running

## Install

```bash
brew install --cask chaitanya-shahare/formulae/aeromouse
open /Applications/AeroMouse.app
```

Then:

1. In **System Settings → Privacy & Security → Accessibility**, turn on **AeroMouse**. The **!** next to the menu bar mouse disappears within a few seconds.
2. Optional: turn on **Launch at Login** in the AeroMouse menu.

**To update:** run `brew update && brew upgrade --cask aeromouse`, open AeroMouse again, then [grant the permission again](#keeping-the-permission-after-an-update).

<details>
<summary>Build from source instead</summary>

You need Xcode or its Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Chaitanya-Shahare/aeromouse.git
cd aeromouse
./scripts/build-app.sh
mv build/AeroMouse.app /Applications/
open /Applications/AeroMouse.app
```

To update, quit AeroMouse, delete it from Applications, run `git pull`, then build and move it again.

</details>

## Permissions

AeroMouse needs only **Accessibility**. macOS requires it for apps that read mouse and trackpad events and hold back clicks. Without it, every click goes straight to your apps.

AeroMouse makes no network requests. It saves only whether it is on or off and the two sensitivity levels.

### Keeping the permission after an update

macOS ties the permission to the app's signature. Releases are signed ad hoc, so each version counts as a new app. After an update, or when you change between a Homebrew and a source build:

1. Quit AeroMouse, select it in the Accessibility list and remove it with **−**.
2. Open AeroMouse again and turn it on in the list.

If you build from source, the build script signs with your "Apple Development" certificate if you have one, so the permission should survive rebuilds. Set `SIGN_IDENTITY` to use another certificate.

## Troubleshooting

| Problem | Fix |
| --- | --- |
| Nothing happens | Open the AeroMouse menu. The first line shows what is wrong, followed by the last failed switch, if any. |
| The menu says "The aerospace command was not found" | AeroMouse looks in `/opt/homebrew/bin`, `/usr/local/bin` and `/run/current-system/sw/bin`. Make sure that `aerospace` is in one of them. |
| The swipe also moves between full-screen apps or Spaces | In **System Settings → Trackpad → More Gestures**, set **Swipe between full-screen applications** to four fingers or off. |
| The drag selects text or moves a window instead | Press both buttons together, before you move the mouse. Sensitivity doesn't change this. |
| Side buttons do nothing | Mouse software such as Logi Options+ may be remapping them. Set them to the standard back and forward buttons there. |

To see the logs:

```bash
log stream --predicate 'subsystem == "com.chaitanya.aeromouse"'
```

## Known limits

- **Early version.** Testing so far has mostly used simulated input. External trackpads and notched displays are untested.
- **Presses wait up to 80 ms** for the other button, or until you release or move. Buttons and links act on release, so they feel the same, but context menus and press highlights can appear slightly later.
- **macOS owns the three-finger swipe too.** AeroMouse can't block it, so change the setting above if both react.
- **After some wakes from sleep,** macOS stops sending trackpad touches. AeroMouse notices and restarts itself, so one swipe may be lost.

If you only want a trackpad swipe and like to tune it in detail, look at [SwipeAeroSpace](https://github.com/MediosZ/SwipeAeroSpace). It has settings for finger count, distance, wrap-around and more.

## How it works

- **Reading input:** event taps watch the mouse buttons and trackpad. Touches come from public AppKit API; no private frameworks are used.
- **Drag gesture:** the first press is held back until the other button joins, so apps never see either press.
- **Switching:** AeroMouse runs the `aerospace` command to find and focus the neighbouring workspace.
- **Keeping focus:** if an app has windows on two monitors, macOS can focus the wrong one. AeroMouse watches for this for about half a second and moves the focus back. It also keeps the pointer where it is.

The gesture logic is in `Sources/AeroMouseCore`, and the macOS parts are in `Sources/AeroMouse`.

## Development

```bash
./scripts/build-app.sh   # creates build/AeroMouse.app
swift test               # needs Xcode
```

The icons are drawn as SVGs in `Resources/icons`. After changing one, run `./scripts/make-icons.swift` and commit the results. It updates the app icon, the menu bar icons, and the website and README images.

To cut a release:

1. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `Resources/Info.plist`, and merge that to `main`.
2. On an up-to-date `main`, run `./scripts/package-release.sh`. It builds a universal, ad-hoc signed `build/release/AeroMouse-<version>.zip` and prints its SHA-256.
3. Publish it: `gh release create v<version> build/release/AeroMouse-<version>.zip --target main --title "AeroMouse <version>"`.
4. In [homebrew-formulae](https://github.com/Chaitanya-Shahare/homebrew-formulae), set `version` and `sha256` in `Casks/aeromouse.rb`.

The website is plain HTML and CSS in `docs/`. Bug reports and pull requests are welcome.

## Uninstall

1. Turn off **Launch at Login** in the menu, then quit AeroMouse.
2. Run `brew uninstall --cask aeromouse`, or delete AeroMouse from Applications if you built it.
3. Remove it from **System Settings → Privacy & Security → Accessibility** with **−**.
4. Optional: delete the saved settings with `defaults delete com.chaitanya.aeromouse`.

## License

[MIT](LICENSE). AeroMouse is an independent project and is not affiliated with AeroSpace.
