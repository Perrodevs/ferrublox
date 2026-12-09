# Privacy

FerruBlox keeps app preferences and data on the Mac. The app has no telemetry uploader, account login, remote updater or crash-report submission service. macOS, Roblox and Discord apply their own policies to their products.

| Feature | Data | Where it goes |
| --- | --- | --- |
| App inspection and diagnostics | Local Roblox Player version, architecture, signing status and process observation. The copyable summary uses typed outcomes and omits local paths, PIDs and Place IDs. | Local unless you share the report. |
| Library | Public Place IDs, favorites, collection names and cached public title/creator. The original pasted URL, query and fragment are discarded. | Local storage. Only the IDs needed to request a public record go to the documented Roblox HTTPS hosts. Artwork is fetched from an accepted Roblox CDN and cached in RAM. |
| Optional history | FerruBlox launch request, date, outcome and verified Player version when available. A linked recording adds its local UUID and duration. | Local, opt-in. You can disable future records and clear existing ones. |
| Performance Lab | Local CPU and memory samples and the title or notes you enter. PID and process start identity are used transiently to check the process. | Local archive. Export writes to a location you select. |
| FastFlags and customization | Drafts, backups, profiles and PNG/WAV resources. Profile export can include the resources it references. | Local storage and explicit export destinations. |
| Optional Discord presence | Your Application ID and approved activity payload. A generic verified Player status can include the enabled duration or personal status text. | Local Discord Desktop via IPC. Your Discord activity and privacy settings determine visibility. |
| Optional native notifications | A bounded, general wording event for a local action. | The macOS notification center if you grant permission and enable notifications in FerruBlox. |

FerruBlox does not use Roblox cookies, Discord tokens, private server IDs, Player account logs or private process memory. A public query still exposes ordinary connection information, such as the requesting IP address, to the provider. For purposes and limits, see [Library and integrations](docs/INTEGRATIONS.md) and [Discord setup and privacy](docs/DISCORD_05.md).

Local files are under your user's Application Support folder in `dev.posho.FerruBlox`, and preferences use the same application identifier. See [Uninstall and local data removal](docs/UNINSTALLATION.md).
