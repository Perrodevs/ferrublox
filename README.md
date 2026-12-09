# FerruBlox

**Built with Rust. Crafted for Mac.** · [Español](README.es.md)

FerruBlox is a native Apple Silicon launcher for the official Roblox Player. It verifies the local installation and can hand off a public experience by Place ID. The library keeps favorites and collections locally, and Performance Lab records and compares CPU and memory measurements from a verified Player process.

**0.6.0 Alpha** is a private beta candidate. Its DMG and ZIP are intended for local evaluation. They carry an ad hoc signature and have no Apple notarization.

## What you can use

- **Library.** Save a Place ID or an official Roblox experience URL, organize favorites, and view a public title, creator, and cover when Roblox provides them. Previously cached text remains available offline.
- **Performance Lab.** Record, compare, and export local CPU and memory sessions. A launch request and a verified Player process are recorded as separate evidence when optional history is enabled.
- **FastFlags and customization.** Prepare and export drafts, restore local backups, choose among five launcher themes, and preview PNG or WAV resources. The app does not apply FastFlags, cursors, sounds, or visual assets to the official Player.
- **Integrations.** Enable the optional menu bar companion, local notifications, or Discord Rich Presence. Live Discord publication remains unverified. The implementation uses a generic verified-process status when the active experience is unknown.

[Install](docs/INSTALLATION.md) · [Uninstall](docs/UNINSTALLATION.md) · [FAQ and known limitations](docs/FAQ.md) · [Compatibility](COMPATIBILITY.md) · [Feature matrix](docs/FEATURE_MATRIX_06.md)

## Build and verify

On an Apple Silicon Mac with Xcode, Rust/Cargo 1.89 or later and Python 3.11 or later:

```sh
./scripts/test
./scripts/build
./scripts/package
./scripts/verify-package
```

The build produces `build/FerruBlox.app`. The packaging script places the ARM64 DMG, ZIP, and checksum manifest in `dist/`.

[Change log](CHANGELOG.md) · [Security](SECURITY.md) · [Privacy](PRIVACY.md) · [Contributing](CONTRIBUTING.md) · [Third-party notices](THIRD_PARTY_NOTICES.md) · [Future Windows port](docs/PORTING_WINDOWS.md) · [Beta readiness](docs/RELEASE_READINESS_06.md)

FerruBlox is developed independently by poshoDEV. Roblox and Roblox Studio are trademarks of their respective owners.
