# Gateway DNS

> [!IMPORTANT]
> **This project is no longer maintained.** I have decided to pursue a different approach, so there will be no further development, bug fixes, or support for this repository. The existing code and documentation will remain available for reference, and anyone interested is welcome to fork the project.
>
> My replacement approach is [k8s-unbound](https://github.com/yuitof/k8s-unbound), which runs Unbound in Kubernetes and can forward DNS queries to Cloudflare Zero Trust Gateway.

Gateway DNS is a small SwiftUI app for installing a system-wide Cloudflare Gateway DNS-over-TLS configuration on macOS and iOS. It uses Apple's [built-in encrypted DNS settings](https://developer.apple.com/documentation/networkextension/dns-settings) through `NEDNSSettingsManager` and `NEDNSOverTLSSettings`; it does not run a local DNS proxy or implement TLS itself.

The repository contains two native app targets that share the same Swift sources:

- `GatewayDNS-macOS` for macOS 13 and later
- `GatewayDNS-iOS` for iOS/iPadOS 16 and later

Apple's underlying DNS Settings API is available from macOS 11 and iOS 14. The app's deployment targets are intentionally newer to keep the SwiftUI implementation compact.

## Configure the Cloudflare endpoint

Cloudflare DoT does not use an HTTPS URL. It needs:

1. A location-specific TLS hostname, such as `9y65g5srsm.cloudflare-gateway.com`.
2. One or more resolver IPv4/IPv6 addresses assigned to that DNS location.

In Cloudflare One, go to **Networks > Resolvers & Proxies**, select the DNS location, and copy the **DoT endpoint** hostname and addresses from its setup instructions. Paste the hostname and IP addresses into the app, then select **Install Configuration**.

Use the location-specific hostname rather than `dns.cloudflare-gateway.com`. Cloudflare's generic DoT hostname requires a custom EDNS OPT record to identify the location, and Apple's built-in DoT settings API cannot add that record.

After installation, approve/enable the DNS configuration in System Settings on macOS or Settings on iOS. Apple deliberately requires this user action; `NEDNSSettingsManager.isEnabled` is read-only.

Cloudflare references:

- [DNS over TLS](https://developers.cloudflare.com/cloudflare-one/networks/resolvers-and-proxies/dns/dns-over-tls/)
- [DNS resolver IPs and hostnames](https://developers.cloudflare.com/cloudflare-one/networks/resolvers-and-proxies/dns/locations/dns-resolver-ips/)

## Build and run

Requirements:

- A full Xcode installation (Xcode 16 or later is recommended)
- An Apple Developer team selected for code signing
- A unique bundle identifier for each target
- The Network Extensions **DNS Settings** capability

Open [GatewayDNS.xcodeproj](GatewayDNS.xcodeproj) in Xcode. For each target:

1. Open **Signing & Capabilities**.
2. Select your development team.
3. Replace the `com.example.GatewayDNS.*` bundle identifier with one owned by your team.
4. Confirm **Network Extensions > DNS Settings** is enabled. The checked-in entitlement is `com.apple.developer.networking.networkextension = [dns-settings]`.
5. Choose a physical Mac or iPhone/iPad and run the target.

The macOS target has App Sandbox and Hardened Runtime enabled. A Developer ID build distributed outside the Mac App Store needs a Developer ID provisioning profile whose App ID has the Network Extension capability; see Apple's [Network Extensions entitlement documentation](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.networking.networkextension).

## Test

The input parser and validator are isolated in `GatewayDNSCore` and tested with Swift Testing:

```sh
swift test
```

Installing and activating a DNS configuration cannot be meaningfully tested in a command-line unit test. Exercise that flow on a signed physical device, then confirm queries appear under **Gateway DNS activity logs** in Cloudflare One.

## Scope and limitations

- The configuration applies to all DNS names by using an empty match domain.
- The DoT hostname is used for TLS certificate validation and Cloudflare location matching; port 853 is selected by Apple's implementation.
- This implements location-based Cloudflare Gateway filtering. Authenticated, per-user Gateway DNS uses an authorization header with DoH and cannot be represented by Apple's `NEDNSOverTLSSettings`.
- The app remembers the form values locally so a removed configuration can be installed again. It stores no Cloudflare API token or user credential.
- Only one DNS Settings configuration owned by this app is managed. The app does not modify configurations created by other apps.
