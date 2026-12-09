# Third-party notices

FerruBlox's Rust engine uses serde, serde_json, sha2 and libc, with transitives pinned by Cargo.lock. The version, registry, license and checksum inventory is maintained in [DEPENDENCIES.json](docs/DEPENDENCIES.json) and checked by `./scripts/audit`. License texts for the packaged code are in [CRATES_LICENSES.txt](docs/CRATES_LICENSES.txt) and the application's `Contents/Resources/THIRD-PARTY-NOTICES.txt`.

The Swift client uses Apple's system frameworks and system symbols through native APIs. The Pliegue mark, application icon source and launcher theme implementations belong to FerruBlox. Experience images are fetched on demand from Roblox's public CDN for the selected experience. They are not bundled or redistributed in the local archives.

FerruBlox uses protocol and product research as reference. Its own implementation does not bundle upstream bootstrappers, their executables or their visual assets. [Reviewed projects and licenses](docs/THIRD_PARTY.md) · [Integration references](docs/INTEGRATIONS_RESEARCH.md)

The original project's public license has not been adopted. Existing third-party licenses retain their own terms. Roblox, Roblox Studio, Discord and Apple product names are used for identification and do not imply affiliation.
