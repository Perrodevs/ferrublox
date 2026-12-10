# Compatibility

| Scope | FerruBlox 1.0.0-beta.1 |
| --- | --- |
| Declared | macOS 13.0 or later, Apple Silicon ARM64. The bundle and Swift package declare macOS 13, and the Rust build uses the same deployment target. |
| Built | The packaged Mach-O has an ARM64 slice and `LC_BUILD_VERSION minos 13.0`. GitHub Actions builds and tests with the `macos-15` ARM64 runner image. |
| Physically tested | Apple M5 Pro, macOS 27.0 (26A428). First opening of a local beta copy with isolated preferences is recorded in beta QA. [Beta QA](docs/BETA_QA.md) The previous candidate covered the nine sections, launcher previews, keyboard and resizing. [Interactive QA](docs/QA_061.md) |
| Physical verification pending | Ventura, Sonoma, Sequoia, additional Apple Silicon models, and download and first launch under Gatekeeper with a notarized build. |
| Roblox on the test Mac | Roblox Player 0.748.0.7481526, ARM64, Roblox Corporation. The installed bundle's signature and SHA-256 matched the earlier control. The test did not start a Roblox session. |

Intel Mac and Windows builds are outside this release. Verify the [feature matrix](docs/FEATURE_MATRIX_06.md) for specific behavior and [distribution instructions](docs/INSTALLATION.md) for the signature status. Earlier hardware and software identification is recorded in the [Phase 00 inventory](docs/COMPATIBILITY.md).

El mínimo declarado es macOS 13 en Apple Silicon. El paquete se compiló para ese mínimo y la comprobación física de esta fase se hizo en macOS 27.0. Las demás versiones requieren su propia prueba en un equipo. [README en español](README.es.md)

## API availability

The compatibility check compared the shipping ARM64 deployment target with the SDK availability annotations. The single-window scene, `NavigationSplitView`, `OpenWindowAction`, scene positioning and Swift Charts' `Chart` target macOS 13. System frameworks and Swift runtime libraries account for the dynamic links. The network and integration adapters use Foundation URLSession, AppKit's native status item, UserNotifications and macOS Security. The compiler accepted the production sources with the 13.0 deployment target. No physical Ventura execution was inferred from those checks. [NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview) · [OpenWindowAction](https://developer.apple.com/documentation/swiftui/openwindowaction) · [Swift Charts](https://developer.apple.com/documentation/charts/chart)
