# Schnallbox for VI:MP

[![Support Dr. Schnalli on Buy Me a Coffee](https://img.shields.io/badge/Buy%20Dr.%20Schnalli%20a%20coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=151515)](https://buymeacoffee.com/drschnalli)

An independent SwiftUI server browser and optional VODKA launcher for Apple silicon Macs. The German interface includes search, local favorites, availability filters and a 30-second refresh. Press ⌘R to refresh manually.

## TV mode for Steam Link

![TV mode using fictional servers](docs/tv.png)

Click **TV-Modus** or add the app as a non-Steam shortcut on your Mac and set launch options to `--tv`. The app uses the current display's available area. The directory runs inside Schnallbox. There is no Steam matchmaking integration.

| Action | Controller | Keyboard / Steam Input |
| --- | --- | --- |
| Move | D-pad up/down or left stick | ↑ / ↓ |
| Filter | D-pad left/right or shoulders | ← / → |
| Jump five | Triggers | Page Up / Page Down |
| Select, then confirm | A twice | Return twice |
| Back to list or desktop | B | Escape |
| Favorite | X | Space |
| Refresh | Y | R |

TV mode starts with available servers. Release A before confirming. For iPad touch, select a row and tap the large action button. If Steam Link does not expose a gamepad to macOS, use a Steam Input keyboard layout. The launcher listens while focused. Keep your gameplay bindings separate. Test the display and input on your own devices before relying on remote control.

## Preview

![Server browser with fictional listings](docs/public.png)

The screenshots use fictional server data. **Pfade** lets you select the game executable, a built VODKA release checkout and Wine. **Grafik** controls the display profile for your next launch. Client modules and their verified hashes still require a local configuration. Back up existing settings before updating. Selecting a runner records hashes of the starter and executable and checks them again before launch.

![Launcher settings](docs/paths.png)

## Download and graphics settings

The [latest release](https://github.com/drschnalli/schnallbox-vimp/releases/latest) includes an Apple silicon DMG and a SHA-256 checksum. The app is ad-hoc signed and not notarized. macOS may block it. You can also build from source.

Click **Grafik** or press ⌘, to select Series S or Series X, 720p / 1080p / 1440p output, a 20 / 30 / 40 / 60 FPS target, MetalFX interpolation off or 2×, and windowed or borderless display. Choices persist in local defaults and apply on the next launch. **Zurücksetzen** restores the original profile. The header shows requested settings. Actual internal resolution, FPS and interpolation depend on your runner and hardware. Higher profiles may exceed available memory.

## Build and browse

Use macOS 13 or later with Xcode Command Line Tools, Swift and Python 3 available at `/usr/bin/python3`. Build from the repository root.

```sh
./build.sh
open "build/Schnallbox VIMP.app"
```

The build is locally ad-hoc signed. The browser reads the public directory at `masterlist.vimp.app` over HTTPS. Browsing requires no game files. Opening the app contacts that directory and favorites stay in local app preferences.

## Optional launch setup

1. Prepare a working dedicated [VODKA macOS](https://github.com/mathiash98/vodka-macos) release checkout, a compatible Wine and D3DMetal installation and your own authorized game files. The expected runner is `tools/macos/vodka.sh` with a prebuilt `target/x86_64-pc-windows-gnullvm/release/vodka.exe`. No dependencies, plugins, game data or binaries are bundled.
2. Obtain vimp.asi and a compatible ViceHook.dll separately from trusted, compatible sources. See the [VI:MP project](https://github.com/VI-MP/VI-MP). Use a dedicated folder containing only these native modules. Check release provenance and hashes before use. Local hashes detect subsequent changes, they do not establish trust.
3. Create your private config outside the repository.

```sh
dir="$HOME/Library/Application Support/Schnallbox/VIMP"
mkdir -p "$dir"
cp -n config.example.json "$dir/config.json"
open -e "$dir/config.json"
```

4. Replace all placeholder paths with absolute local paths. Use `shasum -a 256` on each verified module and enter its lowercase digest. Optional top-level keys `VODKA_GPTK_LIB` and `VODKA_FXC` point to an existing library directory and compiler DLL. Recheck hashes after updates.
5. By default the launcher requests Series S, 1080p output, 30 FPS and 2× frame generation. These are requested settings, not measured performance. Each edition uses its own Wine prefix, profile, cache and last-launch.log under the directory above. A fresh prefix may need additional setup. Keep local configs, logs and identity files private.

## Joining

Select a server and confirm **Beitreten**. The launcher fetches the directory again, checks for a free slot and an exact version match, and passes the selected address through VIMP_SERVER. Closed, unverified and unsupported listings remain visible. This version recognizes 0.3.2, 0.3.2-beta.1 and 0.3.1. Add a separate profile and directory for each client version you use. The launcher requests voice and log uploads off via environment variables. Check the client settings independently.

Only connect to servers you trust. Server listings are third-party data. The launcher does not bypass login, permissions or server checks. A successful process start does not confirm gameplay or connectivity.

## Checks

Run `/usr/bin/python3 -B test_launcher.py` for offline tests with synthetic data. Run `/usr/bin/python3 -B catalog.py` for a live directory check. No game starts during either check.

This is an unofficial community project, independent of VI:MP, VODKA and the game publisher.
