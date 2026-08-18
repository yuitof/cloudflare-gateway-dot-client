import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: GatewayDNSModel

    var body: some View {
        NavigationStack {
            Form {
                statusSection
                configurationSection
                actionSection
                helpSection
            }
            .formStyle(.grouped)
            .navigationTitle("Gateway DNS")
            .toolbar {
                ToolbarItem(placement: refreshPlacement) {
                    Button {
                        model.refresh()
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .disabled(model.isBusy)
                }
            }
            .confirmationDialog(
                "Remove the system DNS configuration?",
                isPresented: $model.isShowingRemovalConfirmation,
                titleVisibility: .visible
            ) {
                Button("Remove Configuration", role: .destructive) {
                    model.removeConfiguration()
                }
            } message: {
                Text("Your endpoint stays in this app so you can install it again later.")
            }
        }
    }

    private var statusSection: some View {
        Section("Status") {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: statusSymbol)
                    .font(.title2)
                    .foregroundStyle(statusColor)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.status.title)
                        .font(.headline)
                    Text(model.statusDetail)
                        .foregroundStyle(.secondary)
                }
            }

            if model.status == .installedDisabled {
                Button("Open Settings") {
                    PlatformSettings.open()
                }
            }
        }
    }

    private var configurationSection: some View {
        Section {
            TextField(
                "9y65g5srsm.cloudflare-gateway.com",
                text: $model.serverName,
                prompt: Text("Location-specific DoT hostname")
            )
#if os(iOS)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .keyboardType(.URL)
#endif

            VStack(alignment: .leading, spacing: 6) {
                Text("Resolver IP addresses")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextEditor(text: $model.serverAddresses)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 72)
                    .overlay {
                        if model.serverAddresses.isEmpty {
                            Text("One IPv4 or IPv6 address per line")
                                .foregroundStyle(.tertiary)
                                .allowsHitTesting(false)
                        }
                    }
#if os(iOS)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
#endif
            }

            if let validationMessage = model.validationMessage {
                Label(validationMessage, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.orange)
            }
        } header: {
            Text("Cloudflare Gateway endpoint")
        } footer: {
            Text("Copy the DoT hostname and its IP addresses from the DNS location’s setup instructions in Cloudflare One.")
        }
        .onChange(of: model.serverName) { _ in model.validateForDisplay() }
        .onChange(of: model.serverAddresses) { _ in model.validateForDisplay() }
    }

    private var actionSection: some View {
        Section {
            Button {
                model.installOrUpdate()
            } label: {
                Label(
                    model.isInstalled ? "Update Configuration" : "Install Configuration",
                    systemImage: "lock.shield"
                )
            }
            .disabled(model.isBusy)

            if model.isInstalled {
                Button(role: .destructive) {
                    model.isShowingRemovalConfirmation = true
                } label: {
                    Label("Remove Configuration", systemImage: "trash")
                }
                .disabled(model.isBusy)
            }
        }
    }

    private var helpSection: some View {
        Section("How it works") {
            Label("DNS is sent to Cloudflare over TLS on port 853.", systemImage: "network.badge.shield.half.filled")
            Label("The hostname validates TLS and selects your Gateway DNS location.", systemImage: "mappin.and.ellipse")
            Label("Apple requires explicit approval before the configuration becomes active.", systemImage: "hand.raised")
        }
        .foregroundStyle(.secondary)
    }

    private var statusSymbol: String {
        switch model.status {
        case .active: return "checkmark.shield.fill"
        case .installedDisabled: return "exclamationmark.shield.fill"
        case .failed: return "xmark.octagon.fill"
        case .loading, .saving, .removing: return "hourglass"
        case .notInstalled: return "shield.slash"
        }
    }

    private var statusColor: Color {
        switch model.status {
        case .active: return .green
        case .installedDisabled: return .orange
        case .failed: return .red
        default: return .secondary
        }
    }

    private var refreshPlacement: ToolbarItemPlacement {
#if os(macOS)
        .automatic
#else
        .topBarTrailing
#endif
    }
}

#if os(macOS)
private struct SettingsView: View {
    @EnvironmentObject private var model: GatewayDNSModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Gateway DNS")
                .font(.headline)
            Text("Configuration is managed from the main window. The current system status is “\(model.status.title)”.")
                .foregroundStyle(.secondary)
        }
    }
}
#endif
