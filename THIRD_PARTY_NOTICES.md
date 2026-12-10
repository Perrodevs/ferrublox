# Third-party notices

The root [MIT license](LICENSE) covers FerruBlox's original software and accompanying documentation. The name and Pliegue brand artwork identify FerruBlox and do not grant rights to use third-party trademarks. The bundled notice applies to the relevant third-party components under their own terms.

| Material | Provenance and terms |
| --- | --- |
| Rust crates | Versions, registries, license expressions and checksums are pinned in [DEPENDENCIES.json](docs/DEPENDENCIES.json). FerruBlox uses the MIT option for dual-licensed crates. Unicode-3.0 text and notices are included where applicable. [License texts](docs/CRATES_LICENSES.txt) |
| GitHub Actions checkout | The CI workflow references the MIT-licensed GitHub action at a pinned revision. The action is not bundled. [Action license](https://github.com/actions/checkout/blob/d23441a48e516b6c34aea4fa41551a30e30af803/LICENSE) |
| SwiftUI, Charts, AppKit and system symbols | Accessed through system APIs. System frameworks and standalone SF Symbols files are not redistributed in FerruBlox packages. [Apple SF Symbols guidance](https://developer.apple.com/design/human-interface-guidelines/sf-symbols) |
| Pliegue, graphics and launcher styles | Original FerruBlox sources in [assets/branding](assets/branding), with the app icon built from the project implementation. Documentation screenshots depict FerruBlox and are not packaged with the app. |
| FastFlags catalog | Public identifiers from Roblox's published allowlist, with FerruBlox descriptions and evidence labels. [Catalog](assets/data/fastflags.json) · [Official allowlist](https://devforum.roblox.com/t/allowlist-for-local-client-configuration-via-fast-flags/3966569) |
| Experience metadata | The app requests public metadata on demand. Roblox experience images are not bundled or included in the selected documentation screenshots. [Integration research](docs/INTEGRATIONS_RESEARCH.md) |
| Upstream bootstrappers | AppleBlox, Corestrap, Bloxstrap, Fishstrap, MacStrap and Vinegar were consulted as references. The candidate includes no identified upstream source snippets, executables or design assets. [Reviewed revisions and licenses](docs/THIRD_PARTY.md) |

Both binary archives include the project MIT text in `Contents/Resources/LICENSE.txt` and the dependency notices in `Contents/Resources/THIRD-PARTY-NOTICES.txt`. Roblox, Roblox Studio, Discord, Corestrap and AppleBlox are referenced by name for product identification and attribution. FerruBlox is independently maintained by poshoDEV.
