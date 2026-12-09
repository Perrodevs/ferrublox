import AppKit

@MainActor
final class MenuBarCompanion: NSObject, NSMenuDelegate {
    private weak var state: AppState?
    private weak var integrations: IntegrationCoordinator?
    private let openWindow: () -> Void
    private let statusItem: NSStatusItem
    private var menuLanguage = AppLanguage.system
    private var loadingFavorites = false

    init(state: AppState, integrations: IntegrationCoordinator, openWindow: @escaping () -> Void) {
        self.state = state
        self.integrations = integrations
        self.openWindow = openWindow
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        statusItem.button?.image = NSImage(systemSymbolName: "shippingbox", accessibilityDescription: "FerruBlox")
        statusItem.button?.toolTip = "FerruBlox"
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func setLanguage(_ language: AppLanguage) { menuLanguage = language }

    func remove() {
        statusItem.menu = nil
        NSStatusBar.system.removeStatusItem(statusItem)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let integrations else { return }
        let t = menuLanguage.text
        menu.removeAllItems()

        menu.addItem(makeItem(t("Abrir FerruBlox", "Open FerruBlox"), action: #selector(showWindow)))
        menu.addItem(NSMenuItem(title: playerStatus, action: nil, keyEquivalent: ""))
        menu.addItem(makeItem(t("Rendimiento", "Performance"), action: #selector(showPerformance)))

        let favoritesItem = makeItem(t("Favoritos", "Favorites"))
        let favorites = NSMenu()
        let library = integrations.library
        if library.snapshot == nil && !loadingFavorites {
            loadingFavorites = true
            library.reload { [weak self, weak favorites] in
                guard let self else { return }
                self.loadingFavorites = false
                if let favorites { self.fillFavorites(favorites) }
            }
        }
        fillFavorites(favorites)
        favoritesItem.submenu = favorites
        menu.addItem(favoritesItem)

        menu.addItem(NSMenuItem(title: "Discord · " + integrations.discordStatus.title(menuLanguage), action: nil, keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(makeItem(t("Salir de FerruBlox", "Quit FerruBlox"), action: #selector(quit)))
    }

    private func fillFavorites(_ menu: NSMenu) {
        guard let library = integrations?.library else { return }
        let t = menuLanguage.text
        menu.removeAllItems()
        if let items = library.snapshot?.favorites, !items.isEmpty {
            for item in items.prefix(8) {
                let title = library.metadata[item.place_id]?.name ?? "Place ID \(item.place_id)"
                let menuItem = makeItem(title, action: #selector(showFavorite(_:)))
                menuItem.representedObject = NSNumber(value: item.place_id)
                menu.addItem(menuItem)
            }
            if items.count > 8 { menu.addItem(.separator()) }
        } else if loadingFavorites {
            menu.addItem(NSMenuItem(title: t("Cargando favoritos…", "Loading favorites…"), action: nil, keyEquivalent: ""))
        }
        menu.addItem(makeItem(t("Abrir biblioteca", "Open library"), action: #selector(showLibrary)))
    }

    private var playerStatus: String {
        let t = menuLanguage.text
        guard let report = state?.report else { return t("Player · Sin verificar", "Player · Unchecked") }
        return report.isRunning ? t("Player · Proceso verificado", "Player · Verified process")
            : t("Player · Sin proceso verificado", "Player · No verified process")
    }

    private func makeItem(_ title: String, action: Selector? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func show(_ destination: Panel? = nil) {
        if let destination { state?.panel = destination }
        openWindow()
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showWindow() { show() }
    @objc private func showPerformance() { show(.performance) }
    @objc private func showLibrary() { show(.library) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func showFavorite(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? NSNumber {
            integrations?.library.requestedFocus = id.uint64Value
        }
        show(.library)
    }
}
