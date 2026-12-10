# <img src="assets/branding/pliegue.svg" width="40" alt="Pliegue"> FerruBlox

A lightweight native Roblox bootstrapper and companion for macOS, powered by Rust and SwiftUI.

[Español](README.es.md) · [Installation](docs/INSTALLATION.md) · [Compatibility](COMPATIBILITY.md)

![FerruBlox General panel in dark mode, showing the verified Roblox Player installation](assets/screenshots/general.jpg)

## Features

- **Launcher and diagnostics** inspect the installed Player and its publisher. Open the official client or send it a public Place ID. An earlier alpha verified real launch and handoff. The current candidate was tested without opening Roblox.
- **Library** keeps favorites, collections, an optional request history and cached public metadata locally.
- **Performance Lab** records and compares available process CPU and resident memory, with system context. FPS and frame time are unavailable.
- **FastFlags** edits, validates, saves and exports local drafts with backups. Direct application to the current Player is blocked.
- **Customization** provides five FerruBlox launcher styles, portable profiles and PNG/WAV previews. In-game visual and sound changes have not been verified.
- **Integrations** include an optional menu bar companion and native notifications. Discord Rich Presence is experimental and off by default. Automatic experience-change detection is pending.

[Library](assets/screenshots/library.jpg) · [Performance Lab](assets/screenshots/performance.jpg) · [FastFlags](assets/screenshots/fastflags.jpg) · [Customization](assets/screenshots/customization.jpg) · [Integrations](assets/screenshots/integrations.jpg) · Launcher previews [Classic](assets/screenshots/launcher-classic.jpg) and [Midnight](assets/screenshots/launcher-midnight.jpg)

Screenshots are from the previous visual QA run. Launcher previews use sample states.

## Requirements and installation

FerruBlox targets **Apple Silicon and macOS 13 or later**. macOS 13 is the declared and compiled minimum. Physical testing was on Apple Silicon with macOS 27. Windows is on the roadmap. [Compatibility matrix](COMPATIBILITY.md)

For the community beta, verify the ARM64 DMG or ZIP against the SHA-256 manifest, then copy FerruBlox to Applications. The beta carries an ad hoc signature and has no Apple notarization. Gatekeeper may block the first open of a downloaded copy. The installation guide describes Apple's documented options and how to build locally. [Install](docs/INSTALLATION.md) · [Uninstall](docs/UNINSTALLATION.md) · [Limitations](docs/FAQ.md)

## Build from source

Use Xcode, Rust and Cargo 1.89 or newer, and Python 3.11 or newer on an Apple Silicon Mac.

```sh
./scripts/test
./scripts/build
./scripts/package
./scripts/verify-package
```

SwiftUI owns the app and its macOS adapters. Rust handles portable parsing, configuration, customization, library data and performance analysis across a C ABI. The app bundle is in `build/`; packages and checksums are in `dist/`. [Architecture](docs/ARCHITECTURE.md) · [Windows roadmap](docs/PORTING_WINDOWS.md) · [Contributing](CONTRIBUTING.md)

## License and credits

FerruBlox's original code is provided under [MIT](LICENSE). Dependency notices, artwork and source attribution are documented separately. FerruBlox is maintained by **poshoDEV** and is independent of Roblox, Discord, Corestrap and AppleBlox. [Third-party notices](THIRD_PARTY_NOTICES.md) · [Security](SECURITY.md) · [Privacy](PRIVACY.md) · [Changelog](CHANGELOG.md)
