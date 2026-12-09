import FerruPlatform
import SwiftUI

struct IntegrationsView: View {
    let language: AppLanguage
    @ObservedObject var services: IntegrationCoordinator
    @Environment(\.openURL) private var openURL
    @State private var draft = DiscordPresenceSettings()
    @State private var loaded = false

    private var t: (String, String) -> String { language.text }

    var body: some View {
        FluentPage {
            discord
            FluentCard(title: t("Barra de menús", "Menu bar")) {
                Toggle(t("Mostrar FerruBlox en la barra de menús", "Show FerruBlox in the menu bar"), isOn: $services.menuEnabled)
                    .accessibilityIdentifier("integrations.menu")
                Text(t("El icono permanece al cerrar las ventanas. Usa Salir en el menú para cerrar FerruBlox.",
                       "The icon stays when you close the windows. Choose Quit in the menu to close FerruBlox."))
                    .foregroundStyle(.secondary)
            }
            notifications
        }
        .onAppear {
            if !loaded {
                draft = services.discordSettings
                loaded = true
            }
            services.checkDiscordDesktop()
            services.refreshNotifications()
        }
    }

    private var discord: some View {
        FluentCard(title: "Discord Rich Presence") {
            HStack {
                FluentBadge(text: services.discordStatus.title(language), symbol: "circle.fill",
                            tone: services.discordStatus == .publishing ? .positive : .neutral)
                Spacer()
                Button(t("Comprobar Discord Desktop", "Check Discord Desktop")) { services.checkDiscordDesktop() }
            }
            LabeledContent("Discord Desktop", value: services.discordAvailable
                           ? t("Detectado", "Detected") : t("Sin proceso detectado", "No process detected"))
            Toggle(t("Activar Rich Presence", "Enable Rich Presence"), isOn: $draft.enabled)
                .accessibilityIdentifier("integrations.discord.enable")
            if draft.enabled || services.discordSettings.enabled {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("Application ID", text: $draft.applicationID).textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("integrations.discord.id")
                        Button(t("Portal de Discord", "Discord portal")) {
                            if let url = URL(string: "https://discord.com/developers/applications") { openURL(url) }
                        }
                    }
                    Text(t("Crea tu propia aplicación de FerruBlox y pega el Application ID. Guarda solo cuando quieras activar la publicación.",
                           "Create your own FerruBlox application and paste its Application ID. Save when you want to enable publishing."))
                        .foregroundStyle(.secondary)
                    Divider()
                    Toggle(t("Ocultar actividad", "Hide activity"), isOn: $draft.hideActivity)
                    Toggle(t("Usar estado genérico", "Use generic activity"), isOn: $draft.useGeneric)
                    Toggle(t("Mostrar duración desde la detección", "Show elapsed time since detection"), isOn: $draft.shareDuration)
                    Toggle(t("Mostrar nombre de la experiencia", "Show experience name"), isOn: $draft.shareName)
                    Toggle(t("Mostrar imagen", "Show image"), isOn: $draft.shareImage)
                    Toggle(t("Mostrar enlace público", "Show public link"), isOn: $draft.shareLink)
                    Text(t("Nombre, imagen y enlace requieren una experiencia confirmada. En esta versión solo se verifica el proceso de Player.",
                           "Name, image and link require a confirmed experience. This version verifies the Player process only."))
                        .foregroundStyle(.secondary)
                    TextField(t("Estado personalizado opcional", "Optional custom status"), text: $draft.customStatus)
                        .textFieldStyle(.roundedBorder)
                }
                .disabled(!draft.enabled)
            }
            if draft.validatedForStorage != draft {
                FluentNotice(text: t("Revisa el Application ID y el texto del estado. El estado debe ser breve y sin enlaces o datos de cuenta.",
                                     "Check the Application ID and status text. Use a short status without links or account data."),
                             symbol: "exclamationmark.circle", tone: .warning)
            }
            Button(t("Guardar preferencias de Discord", "Save Discord preferences")) {
                services.saveDiscord(draft)
                draft = services.discordSettings
            }
            .fluentButton(.primary)
            .disabled(draft == services.discordSettings || (draft.enabled && draft.validatedForStorage != draft))
            .accessibilityIdentifier("integrations.discord.save")
        }
    }

    private var notifications: some View {
        FluentCard(title: t("Notificaciones locales", "Local notifications")) {
            LabeledContent(t("Permiso de macOS", "macOS permission"), value: services.notificationAccess.title(language))
            if services.notificationAccess == .authorized {
                Toggle(t("Enviar notificaciones de FerruBlox", "Send FerruBlox notifications"), isOn: $services.notificationsEnabled)
            } else if services.notificationAccess == .notRequested {
                Button(t("Solicitar permiso", "Request permission")) { services.requestNotifications() }
                    .accessibilityIdentifier("integrations.notifications.request")
            }
            if services.notificationAccess == .denied {
                Text(t("Puedes cambiar el permiso en Ajustes del Sistema → Notificaciones.",
                       "You can change permission in System Settings → Notifications.")).foregroundStyle(.secondary)
            }
            Button(t("Volver a comprobar", "Check again")) { services.refreshNotifications() }
            if services.notificationError {
                FluentNotice(text: t("macOS informó un error de notificaciones.", "macOS reported a notification error."),
                             symbol: "exclamationmark.circle", tone: .warning)
            }
        }
    }
}

extension DiscordPresenceStatus {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .disabled: return language.text("Desactivado", "Disabled")
        case .requiresApplicationID: return language.text("Requiere Application ID propio", "Requires your Application ID")
        case .waitingForPlayer: return language.text("Esperando un Player verificado", "Waiting for verified Player")
        case .hidden: return language.text("Actividad oculta", "Activity hidden")
        case .connecting: return language.text("Conectando", "Connecting")
        case .connected: return language.text("Conectado a Discord Desktop", "Connected to Discord Desktop")
        case .publishing: return language.text("Discord aceptó la actividad", "Discord accepted the activity")
        case .unavailable: return language.text("Discord IPC no disponible", "Discord IPC unavailable")
        case .failed: return language.text("Discord IPC rechazado o interrumpido", "Discord IPC rejected or interrupted")
        }
    }
}

private extension NotificationAccess {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .unknown: return language.text("Sin comprobar", "Unchecked")
        case .notRequested: return language.text("Sin solicitar", "Not requested")
        case .authorized: return language.text("Autorizado", "Authorized")
        case .denied: return language.text("Denegado", "Denied")
        }
    }
}
