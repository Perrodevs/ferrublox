# Compatibility

| Scope | FerruBlox 0.6.0 Alpha |
| --- | --- |
| Declared | macOS 13.0 or later, Apple Silicon ARM64. The bundle and Swift package declare macOS 13, and the Rust build uses the same deployment target. |
| Built | The packaged Mach-O has an ARM64 slice and `LC_BUILD_VERSION minos 13.0`. GitHub Actions builds and tests with the `macos-15` ARM64 runner image. |
| Physically tested | Apple M5 Pro, macOS 27.0 (26A428). Native process startup, local storage and packaging checks are recorded in the QA report. Desktop interaction coverage is tracked separately. |
| Physical verification pending | Ventura, Sonoma, Sequoia, additional Apple Silicon models, and download and first launch under Gatekeeper with a notarized build. |
| Roblox on the test Mac | Roblox Player 0.748.0.7481526, ARM64, Roblox Corporation. The installed bundle's signature and SHA-256 matched the earlier control. The test did not start a Roblox session. |

Intel Mac and Windows builds are outside this release. Verify the [feature matrix](docs/FEATURE_MATRIX_06.md) for specific behavior and [distribution instructions](docs/INSTALLATION.md) for the signature status. Earlier hardware and software identification is recorded in the [Phase 00 inventory](docs/COMPATIBILITY.md).

El mínimo declarado es macOS 13 en Apple Silicon. El paquete se compiló para ese mínimo y la comprobación física de esta fase se hizo en macOS 27.0. Las demás versiones requieren su propia prueba en un equipo. [README en español](README.es.md)
