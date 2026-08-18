import Foundation
import NetworkExtension

@MainActor
final class GatewayDNSModel: ObservableObject {
    enum Status: Equatable {
        case loading
        case notInstalled
        case installedDisabled
        case active
        case saving
        case removing
        case failed(String)

        var title: String {
            switch self {
            case .loading: return "Checking configuration…"
            case .notInstalled: return "Not installed"
            case .installedDisabled: return "Installed, awaiting approval"
            case .active: return "DNS over TLS is active"
            case .saving: return "Installing configuration…"
            case .removing: return "Removing configuration…"
            case .failed: return "Action failed"
            }
        }
    }

    @Published var serverName: String
    @Published var serverAddresses: String
    @Published private(set) var status: Status = .loading
    @Published var validationMessage: String?
    @Published var isShowingRemovalConfirmation = false

    private let manager = NEDNSSettingsManager.shared()
    private let defaults: UserDefaults
    private var notificationObserver: NSObjectProtocol?

    private enum DefaultsKey {
        static let serverName = "gateway.serverName"
        static let serverAddresses = "gateway.serverAddresses"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        serverName = defaults.string(forKey: DefaultsKey.serverName) ?? ""
        serverAddresses = defaults.string(forKey: DefaultsKey.serverAddresses) ?? ""

        notificationObserver = NotificationCenter.default.addObserver(
            forName: .NEDNSSettingsConfigurationDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    deinit {
        if let notificationObserver {
            NotificationCenter.default.removeObserver(notificationObserver)
        }
    }

    var isBusy: Bool {
        status == .loading || status == .saving || status == .removing
    }

    var isInstalled: Bool {
        status == .installedDisabled || status == .active
    }

    var statusDetail: String {
        switch status {
        case .installedDisabled:
            return "Apple requires you to enable the saved DNS configuration in Settings."
        case .active:
            return "System DNS queries are using the configured Cloudflare Gateway resolver."
        case .notInstalled:
            return "Install a configuration to route system DNS queries through DoT."
        case let .failed(message):
            return message
        default:
            return "Please wait."
        }
    }

    func refresh() {
        status = .loading
        manager.loadFromPreferences { [weak self] error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.status = .failed(Self.readableMessage(for: error))
                    return
                }

                if let settings = self.manager.dnsSettings as? NEDNSOverTLSSettings {
                    if let savedName = settings.serverName, !savedName.isEmpty {
                        self.serverName = savedName
                    }
                    if !settings.servers.isEmpty {
                        self.serverAddresses = settings.servers.joined(separator: "\n")
                    }
                    self.persistForm()
                    self.status = self.manager.isEnabled ? .active : .installedDisabled
                } else {
                    self.status = .notInstalled
                }
            }
        }
    }

    func installOrUpdate() {
        validationMessage = nil

        let configuration: GatewayConfiguration
        do {
            configuration = try GatewayConfiguration(
                serverNameInput: serverName,
                serverAddressesInput: serverAddresses
            )
        } catch {
            validationMessage = error.localizedDescription
            return
        }

        serverName = configuration.serverName
        serverAddresses = configuration.serverAddressesText
        persistForm()
        status = .saving

        manager.loadFromPreferences { [weak self] loadError in
            Task { @MainActor in
                guard let self else { return }
                if let loadError {
                    self.status = .failed(Self.readableMessage(for: loadError))
                    return
                }

                let settings = NEDNSOverTLSSettings(servers: configuration.serverAddresses)
                settings.serverName = configuration.serverName
                settings.matchDomains = [""]
                settings.matchDomainsNoSearch = true

                self.manager.localizedDescription = "Cloudflare Gateway DNS over TLS"
                self.manager.dnsSettings = settings
                self.manager.onDemandRules = nil
                self.manager.saveToPreferences { [weak self] saveError in
                    Task { @MainActor in
                        guard let self else { return }
                        if let saveError {
                            self.status = .failed(Self.readableMessage(for: saveError))
                        } else {
                            self.refresh()
                        }
                    }
                }
            }
        }
    }

    func removeConfiguration() {
        status = .removing
        manager.loadFromPreferences { [weak self] loadError in
            Task { @MainActor in
                guard let self else { return }
                if let loadError {
                    self.status = .failed(Self.readableMessage(for: loadError))
                    return
                }

                self.manager.removeFromPreferences { [weak self] removeError in
                    Task { @MainActor in
                        guard let self else { return }
                        if let removeError {
                            self.status = .failed(Self.readableMessage(for: removeError))
                        } else {
                            self.status = .notInstalled
                        }
                    }
                }
            }
        }
    }

    func validateForDisplay() {
        guard !serverName.isEmpty || !serverAddresses.isEmpty else {
            validationMessage = nil
            return
        }

        do {
            let configuration = try GatewayConfiguration(
                serverNameInput: serverName,
                serverAddressesInput: serverAddresses
            )
            validationMessage = configuration.isCloudflareGatewayEndpoint
                ? nil
                : "This is a valid DoT configuration, but it is not a cloudflare-gateway.com hostname."
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private func persistForm() {
        defaults.set(serverName, forKey: DefaultsKey.serverName)
        defaults.set(serverAddresses, forKey: DefaultsKey.serverAddresses)
    }

    private static func readableMessage(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == "NEConfigurationErrorDomain" && nsError.code == 10 {
            return "The Network Extension entitlement is missing. Select a development team and enable DNS Settings in Signing & Capabilities."
        }
        return nsError.localizedDescription
    }
}
