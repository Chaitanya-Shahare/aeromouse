# AeroMouse

**Switch [AeroSpace](https://github.com/nikitabobko/AeroSpace) workspaces with your mouse or trackpad.** A small native macOS menu bar app with nothing to configure.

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

## Requirements

- macOS 13 or later
- [AeroSpace](https://github.com/nikitabobko/AeroSpace), installed and running
- Xcode or its Command Line Tools (`xcode-select --install`), to build the app

## Install

There is no download yet, so build it from source:

```bash
git clone https://github.com/Chaitanya-Shahare/aeromouse.git
cd aeromouse
./scripts/build-app.sh
mv build/AeroMouse.app /Applications/
open /Applications/AeroMouse.app
```

Then:

1. In **System Settings → Privacy & Security → Accessibility**, turn on **AeroMouse**. The menu bar icon changes from a warning triangle to a mouse within a few seconds.
2. Optional: turn on **Launch at Login** in the AeroMouse menu.

**To update:** quit AeroMouse, delete it from Applications, run `git pull`, then build and move it again.

## Permissions

AeroMouse needs only **Accessibility**. macOS requires it for apps that read mouse and trackpad events and hold back clicks. Without it, every click goes straight to your apps.

AeroMouse makes no network requests. The only setting it saves is whether it is on or off.

<details>
<summary>Keeping the permission after a rebuild</summary>

macOS ties the permission to the app's signature. The build script signs with your "Apple Development" certificate if you have one, so the permission should survive rebuilds. Set `SIGN_IDENTITY` to use another certificate.

Without a certificate, the app is signed ad hoc and you must grant the permission again after each rebuild: select AeroMouse in the Accessibility list, remove it with **−**, then open the app again and turn it on.

</details>

## Troubleshooting

| Problem | Fix |
| --- | --- |
| Nothing happens | Open the AeroMouse menu. The first line shows what is wrong, followed by the last failed switch, if any. |
| The menu says "The aerospace command was not found" | AeroMouse looks in `/opt/homebrew/bin`, `/usr/local/bin` and `/run/current-system/sw/bin`. Make sure that `aerospace` is in one of them. |
| The swipe also moves between full-screen apps or Spaces | In **System Settings → Trackpad → More Gestures**, set **Swipe between full-screen applications** to four fingers or off. |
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

If you only want a trackpad swipe and like to tune it, look at [SwipeAeroSpace](https://github.com/MediosZ/SwipeAeroSpace). It has settings for finger count, distance, wrap-around and more.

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

The website is plain HTML and CSS in `docs/`. Bug reports and pull requests are welcome.

## Uninstall

1. Turn off **Launch at Login** in the menu, then quit AeroMouse.
2. Delete AeroMouse from Applications.
3. Remove it from **System Settings → Privacy & Security → Accessibility** with **−**.
4. Optional: delete the saved setting with `defaults delete com.chaitanya.aeromouse`.

## License

[MIT](LICENSE). AeroMouse is an independent project and is not affiliated with AeroSpace.
