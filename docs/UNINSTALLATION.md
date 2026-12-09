# Uninstall FerruBlox

1. Quit FerruBlox from the app menu, or choose **Quit FerruBlox** in the optional menu bar companion. Closing its window can leave the companion active.
2. Move only `FerruBlox.app` to the Trash. Reinstalling with the same bundle identifier keeps the local settings and data unless you separately remove them.
3. To remove local data, first export the profiles, FastFlags drafts, and performance sessions you want to keep. In Finder, open `~/Library/Application Support/` and move only the folder `dev.posho.FerruBlox` to the Trash. This folder contains FerruBlox drafts, backups, resources, library, cache and performance sessions. After quitting the app, you can separately remove its preferences at `~/Library/Preferences/dev.posho.FerruBlox.plist` if that file exists. macOS may retain notification settings in System Settings.

Files you explicitly exported to other locations remain there. FerruBlox does not install launch agents or persistent services and the uninstall does not require changes to Roblox or Discord.

**Desinstalación en español.** Sal de FerruBlox y mueve la app a la Papelera. Conserva la carpeta de datos si quieres mantener los ajustes al reinstalar. Si quieres borrarlos, exporta primero tus perfiles y sesiones. [Privacidad](../PRIVACY.md)
