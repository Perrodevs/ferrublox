import FerruPlatform
import SwiftUI

@MainActor
final class ConnectivityController: ObservableObject {
    @Published private(set) var result: ConnectivityResult?
    @Published private(set) var busy = false
    @Published private(set) var cooling = false

    func check() {
        guard !busy, !cooling else { return }
        busy = true
        Task {
            result = await ConnectivityProbe.check()
            busy = false
            cooling = true
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            cooling = false
        }
    }
}

struct ConnectivitySection: View {
    let language: AppLanguage
    @ObservedObject var connection: ConnectivityController

    var body: some View {
        Button(language.text("Probar HTTPS de Roblox", "Test Roblox HTTPS")) { connection.check() }
            .disabled(connection.busy || connection.cooling)
            .accessibilityIdentifier("diagnostics.https")
        Text("clientsettingscdn.roblox.com")
            .font(.caption).foregroundStyle(.secondary)
        if connection.busy { FluentProgress(text: language.text("Comprobando HTTPS…", "Checking HTTPS…")) }
        if let result = connection.result {
            LabeledContent(language.text("Respuesta HTTP", "HTTP response"), value: result.statusCode.map(String.init) ?? "—")
            LabeledContent(language.text("Tiempo de la solicitud", "Request duration"), value: milliseconds(result.requestMilliseconds))
            LabeledContent("DNS", value: result.dnsMilliseconds.map(milliseconds) ?? language.text("Sin muestra", "No sample"))
            if let failure = result.failure {
                FluentNotice(text: message(failure), symbol: "exclamationmark.circle", tone: .error)
            }
        }
        Text(language.text("La solicitud mide el servicio de versiones. El ping de la partida se consulta en Roblox.",
                           "This request measures the version service. Check match ping in Roblox."))
            .font(.caption).foregroundStyle(.secondary)
        Link(language.text("Estado oficial de Roblox", "Official Roblox status"), destination: ConnectivityProbe.statusPage)
    }

    private func milliseconds(_ time: Double) -> String { "\(Int(time.rounded())) ms" }

    private func message(_ failure: String) -> String {
        switch failure {
        case "dns": return language.text("Falló la resolución DNS.", "DNS lookup failed.")
        case "tls": return language.text("Falló la validación TLS.", "TLS validation failed.")
        case "timeout": return language.text("Se agotó el tiempo de espera.", "The request timed out.")
        case "offline": return language.text("Se perdió la conexión o no está disponible.", "The connection is unavailable or was lost.")
        case "http": return language.text("El servicio respondió fuera del rango 2xx.", "The service responded outside the 2xx range.")
        default: return language.text("No se pudo conectar al servicio.", "Could not connect to the service.")
        }
    }
}
