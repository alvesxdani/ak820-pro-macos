# AK820 Pro for macOS

[Português](README.md) | **English**

A native configurator for the Ajazz AK820 Pro ANSI keyboard, written in Swift. Set up its lights, screen and clock right on your Mac, no Windows needed.

![Per-key color page, with each key painted a different color](docs/images/per-key-color.en.png)

## Features

- **Lighting effects:** 19 effects, with color, brightness, speed and direction.
- **Per-key color:** paint each key on a drawing of the keyboard.
- **Screen:** send an image or GIF, with crop and zoom.
- **Settings:** clock, sleep timer and key response time.

The app is available in English and Brazilian Portuguese, and only writes to the keyboard when you click Apply, Send or Set Clock.

## Requirements

- Ajazz AK820 Pro **ANSI** keyboard (USB `0C45:800A`), connected with the USB cable and with its switch in wired mode
- macOS 26 or later, on an Apple silicon or Intel Mac

## Installation

1. Download the DMG from the [releases page](https://github.com/alvesxdani/ak820-pro-macos/releases) and drag AK820 Pro to the Applications folder.
2. Open the app. macOS will block it because it isn't notarized by Apple. Close the warning without moving the app to the Trash.
3. In **System Settings > Privacy & Security**, click **Open Anyway**.

## Limitations

- It doesn't work over Bluetooth or the wireless receiver.
- Sending an image or GIF replaces the current animation, which the app can't back up first.
- Key remapping, macros and music-reactive lighting aren't available yet.
- The app doesn't update the keyboard's firmware, and never will.

## Development

Requires Xcode with Swift 6.2 or later.

```sh
swift run AK820App                  # open the app (in Portuguese)
swift run ak820                     # list the command-line tool's commands
swift test                          # run the tests; no keyboard needed
./scripts/build-app.sh --install    # build the app and copy it to /Applications
./scripts/build-app.sh --dmg        # create the DMG in dist/
```

| Path | Contents |
|---|---|
| `Sources/AK820Kit` | Protocol and USB communication |
| `Sources/AK820App` | SwiftUI interface |
| `Sources/ak820` | Command-line tool |
| `Packaging` | Icon, `Info.plist` and the English and Portuguese texts |
| [`docs/PROTOCOLO.md`](docs/PROTOCOLO.md) | Packet format and the source of each finding (in Portuguese) |

The command-line tool and code comments are in Portuguese.

## Credits

The protocol was documented by analyzing the official Windows driver, with help from the [ak820pro-modder](https://github.com/wsclx/ak820pro-modder) and [EPOMAKER-Ajazz-AK820-Pro](https://github.com/gohv/EPOMAKER-Ajazz-AK820-Pro) projects.

Independent project, not affiliated with AJAZZ. Names and trademarks belong to their owners.
