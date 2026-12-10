# Install FerruBlox Community Beta

Use an Apple Silicon Mac. The 1.0.0-beta.1 artifacts are community beta candidates marked with an ad hoc signature. A matching checksum confirms the bytes match the supplied manifest. It does not establish Developer ID identity or notarization.

1. Put the two packages and `SHA256SUMS.txt` in the same directory and run `shasum -a 256 -c SHA256SUMS.txt`. If you received one package, compare its `shasum -a 256 <file>` result with its line in the manifest.
2. Mount the DMG or extract the ZIP and copy `FerruBlox.app` to Applications or another folder you control. Keep one copy when testing reinstall behavior.
3. On a trusted local development build, open FerruBlox and check About for **1.0.0-beta.1**. The installer copy itself does not open Roblox or install system services.

macOS may warn about an unidentified developer or block an externally downloaded copy. Keep Gatekeeper and quarantine protections enabled. Apple documents a manual **Open Anyway** option for one app in Privacy & Security if macOS offers it after a first open attempt. Consider it only for a copy you obtained from the official release and verified against its manifest. If the system reports damage, tampering or malware, stop. A local build from trusted source is also available. [Apple support on opening apps safely](https://support.apple.com/en-us/102445)

### Developer ID distribution and notarization

An authorized maintainer needs a **Developer ID Application** certificate, a hardened runtime signature with a secure timestamp, and a successful submission to Apple using `notarytool` or Xcode. Attach and validate the notarization ticket. For ZIP distribution, staple the app and build the final ZIP from it. For DMG distribution, notarize and staple the image using Apple's recommended container workflow. Verify the final artifacts on another Apple Silicon Mac with normal download quarantine and Gatekeeper, then compute their SHA-256 and scan what will be distributed. No certificate, credentials, or notarization submission forms part of this community beta candidate. [Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/) · [Notarizing software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) · [Notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

**Instalación en español.** Comprueba el SHA-256, abre el DMG o descomprime el ZIP y copia FerruBlox a Aplicaciones. El paquete comunitario usa firma ad hoc. Si macOS ofrece **Abrir de todas formas**, Apple documenta esa decisión manual para una sola app de origen confiable. Conserva las protecciones del Mac y detente si el archivo aparece como dañado, alterado o malicioso. [Compatibilidad](../COMPATIBILITY.md) · [Desinstalación](UNINSTALLATION.md)
