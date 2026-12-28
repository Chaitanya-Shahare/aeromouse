# AeroMouse

**Switch [AeroSpace](https://github.com/nikitabobko/AeroSpace) workspaces with your mouse's back and forward buttons.**

A small native macOS menu bar app. In browsers and other apps that use these buttons, they keep working as usual. Everywhere else, forward goes to the next workspace and back goes to the previous one.

- **It follows the pointer.** The app under the pointer decides whether to switch, and the monitor under the pointer is the one that switches.
- **It wraps around** and includes empty workspaces, like `aerospace workspace --wrap-around next`.
- **It stays out of the way.** If AeroSpace isn't running or the permission is missing, every click goes through to the app.

## Build

Requires macOS 13+, AeroSpace, and Xcode or its Command Line Tools.

```bash
./scripts/build-app.sh
```

This creates `build/AeroMouse.app`. Run the tests with `swift test` (needs Xcode).

## Install

1. Quit AeroMouse if it is running, then drag `build/AeroMouse.app` to `/Applications` and open it.
2. In **System Settings → Privacy & Security → Accessibility**, turn on **AeroMouse**. The menu bar icon changes from a warning triangle to a mouse within a few seconds.
3. Optional: turn on **Launch at Login** in the menu.

### Rebuilding and the Accessibility permission

macOS ties the permission to the app's signature. The build script signs with your "Apple Development" certificate if you have one, so the permission should survive rebuilds. Set `SIGN_IDENTITY` to use another certificate.

Without a certificate, the app is signed ad hoc and you must grant the permission again after each rebuild: select AeroMouse in the Accessibility list, remove it with **−**, then open the app again and turn it on.

## Pass-through apps

In these apps, the buttons go to the app. The default list covers common browsers, Finder, VS Code, Cursor, Android Studio, some JetBrains IDEs, Claude and T3 Code; the exact ids are in [`PassThroughList.swift`](Sources/AeroMouseCore/PassThroughList.swift).

- **Add or remove the current app:** click **Pass Buttons Through in _App_** in the menu.
- **Remove any app:** click it under **Pass-Through Apps**. Only installed apps are shown.
- **Start over:** **Pass-Through Apps → Restore Default List**.

Web apps installed from a browser follow that browser's setting. The bare desktop always switches, so you can't get stuck on an empty workspace.

## Troubleshooting

- **Nothing happens:** open the menu. The first line shows the current state, and the last failed switch if there was one.
- **The menu says it's ready, but the buttons do nothing:** mouse software such as Logi Options+ may be remapping them. Set them to the standard back and forward buttons there.
- **Logs:** `log stream --predicate 'subsystem == "com.chaitanya.aeromouse"'`

## License

[MIT](LICENSE)
