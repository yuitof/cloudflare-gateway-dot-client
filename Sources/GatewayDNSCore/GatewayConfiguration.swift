import Darwin
import Foundation

public struct GatewayConfiguration: Codable, Equatable, Sendable {
    public var serverName: String
    public var serverAddresses: [String]

    public init(serverName: String, serverAddresses: [String]) {
        self.serverName = serverName
        self.serverAddresses = serverAddresses
    }

    public init(serverNameInput: String, serverAddressesInput: String) throws {
        let normalizedName = Self.normalizedServerName(serverNameInput)
        let addresses = Self.parseServerAddresses(serverAddressesInput)

        guard Self.isValidHostname(normalizedName) else {
            throw ValidationError.invalidServerName
        }
        guard !addresses.isEmpty else {
            throw ValidationError.missingServerAddresses
        }
        guard addresses.allSatisfy(Self.isIPAddress) else {
            throw ValidationError.invalidServerAddress
        }

        self.init(serverName: normalizedName, serverAddresses: addresses)
    }

    public var isCloudflareGatewayEndpoint: Bool {
        serverName == "dns.cloudflare-gateway.com"
            || serverName.hasSuffix(".cloudflare-gateway.com")
    }

    public var serverAddressesText: String {
        serverAddresses.joined(separator: "\n")
    }

    public static func normalizedServerName(_ input: String) -> String {
        var value = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        if let components = URLComponents(string: value),
           let scheme = components.scheme,
           !scheme.isEmpty,
           let host = components.host {
            value = host
        }

        while value.hasSuffix(".") {
            value.removeLast()
        }
        return value
    }

    public static func parseServerAddresses(_ input: String) -> [String] {
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;"))
        var seen = Set<String>()

        return input
            .components(separatedBy: separators)
            .filter { !$0.isEmpty }
            .filter { seen.insert($0).inserted }
    }

    public static func isValidHostname(_ hostname: String) -> Bool {
        guard !hostname.isEmpty, hostname.count <= 253, !hostname.contains(":") else {
            return false
        }

        let labels = hostname.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2 else { return false }

        return labels.allSatisfy { label in
            guard !label.isEmpty,
                  label.count <= 63,
                  label.first != "-",
                  label.last != "-" else {
                return false
            }
            return label.allSatisfy { character in
                character.isASCII && (character.isLetter || character.isNumber || character == "-")
            }
        }
    }

    public static func isIPAddress(_ value: String) -> Bool {
        var ipv4 = in_addr()
        var ipv6 = in6_addr()
        return value.withCString { pointer in
            inet_pton(AF_INET, pointer, &ipv4) == 1 || inet_pton(AF_INET6, pointer, &ipv6) == 1
        }
    }

    public enum ValidationError: LocalizedError, Equatable {
        case invalidServerName
        case missingServerAddresses
        case invalidServerAddress

        public var errorDescription: String? {
            switch self {
            case .invalidServerName:
                return "Enter a valid DoT hostname, such as your-location.cloudflare-gateway.com."
            case .missingServerAddresses:
                return "Enter at least one resolver IPv4 or IPv6 address."
            case .invalidServerAddress:
                return "Every resolver address must be a valid IPv4 or IPv6 address."
            }
        }
    }
}
