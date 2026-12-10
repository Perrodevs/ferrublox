# Security

Report security problems privately to the maintainer through the FerruBlox repository's private contact channel. Include the affected version, impact, steps using synthetic fixtures, and the expected result. Avoid including login credentials, tokens, launch tickets, machine identifiers or private logs. This project has no published public security reporting endpoint.

FerruBlox checks Roblox Player's code signature for inspection and dispatch. The app-owned library, performance archive, profile store and FastFlags drafts have size and path controls. See the [Rust and file handling audit](docs/RUST_SECURITY_06.md) and the [Swift and integrations audit](docs/SWIFT_AUDIT_06.md) for the reviewed boundaries and remaining limitations. The [feature matrix](docs/FEATURE_MATRIX_06.md) names capabilities that are experimental or pending.

The community beta uses ad hoc code signing. Independent first-launch verification of the downloaded artifact is tracked separately from the checks performed on the local bundle. Developer ID and notarization remain pending for the notarized distribution path. [Distribution instructions](docs/INSTALLATION.md)
