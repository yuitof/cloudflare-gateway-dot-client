import Testing
@testable import GatewayDNSCore

@Suite("Gateway configuration")
struct GatewayConfigurationTests {
    @Test("Normalizes Cloudflare inputs")
    func buildsConfigurationFromCloudflareInputs() throws {
        let configuration = try GatewayConfiguration(
            serverNameInput: " 9Y65G5SRSM.cloudflare-gateway.com. ",
            serverAddressesInput: "162.159.36.5, 2606:4700:4700::1111\n162.159.36.5"
        )

        #expect(configuration.serverName == "9y65g5srsm.cloudflare-gateway.com")
        #expect(configuration.serverAddresses == ["162.159.36.5", "2606:4700:4700::1111"])
        #expect(configuration.isCloudflareGatewayEndpoint)
    }

    @Test("Extracts the host when a URL is pasted")
    func extractsHostnameWhenAURLIsPasted() throws {
        let configuration = try GatewayConfiguration(
            serverNameInput: "tls://example.cloudflare-gateway.com:853",
            serverAddressesInput: "162.159.36.5"
        )

        #expect(configuration.serverName == "example.cloudflare-gateway.com")
    }

    @Test("Rejects a path in place of a hostname")
    func rejectsHTTPSPathWithoutAHostname() {
        #expect(throws: GatewayConfiguration.ValidationError.invalidServerName) {
            try GatewayConfiguration(
                serverNameInput: "not a hostname/dns-query",
                serverAddressesInput: "162.159.36.5"
            )
        }
    }

    @Test("Requires a resolver address")
    func rejectsMissingAddresses() {
        #expect(throws: GatewayConfiguration.ValidationError.missingServerAddresses) {
            try GatewayConfiguration(
                serverNameInput: "example.cloudflare-gateway.com",
                serverAddressesInput: ""
            )
        }
    }

    @Test("Rejects an invalid resolver address")
    func rejectsInvalidAddress() {
        #expect(throws: GatewayConfiguration.ValidationError.invalidServerAddress) {
            try GatewayConfiguration(
                serverNameInput: "example.cloudflare-gateway.com",
                serverAddressesInput: "162.159.36.999"
            )
        }
    }

    @Test("Recognizes the generic Cloudflare endpoint")
    func recognizesGenericCloudflareEndpoint() {
        let configuration = GatewayConfiguration(
            serverName: "dns.cloudflare-gateway.com",
            serverAddresses: ["162.159.36.5"]
        )

        #expect(configuration.isCloudflareGatewayEndpoint)
    }
}
