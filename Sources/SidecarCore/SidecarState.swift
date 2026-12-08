/// How a Sidecar session reaches the iPad.
public enum SidecarLink: Equatable, Sendable {
    /// USB cable: `anpi*` (an iPad plugged straight into one of the Mac's USB-C ports) or
    /// `anri*` (an iPad reached through the USB device stack).
    case wired
    /// Peer-to-peer Wi-Fi (`awdl0`) or a Wi-Fi network interface.
    case wireless
    /// Sidecar is running but the link could not be identified.
    case unknown
}

public enum SidecarState: Equatable, Sendable {
    case inactive
    case active(link: SidecarLink, interface: String?)

    public var summary: String {
        switch self {
        case .inactive:
            return "Sidecar: not connected"
        case let .active(link, interface):
            let suffix = interface.map { " (\($0))" } ?? ""
            switch link {
            case .wired: return "Sidecar: wired, USB\(suffix)"
            case .wireless: return "Sidecar: wireless, Wi-Fi\(suffix)"
            case .unknown: return "Sidecar: connected, link unknown\(suffix)"
            }
        }
    }
}

public enum LinkClassifier {
    /// Classifies the network interface a Sidecar connection runs on.
    /// - Parameter wifiInterfaces: BSD names of the Mac's Wi-Fi interfaces (usually `en0`).
    public static func classify(interface: String, wifiInterfaces: Set<String>) -> SidecarLink {
        if interface.hasPrefix("awdl") || interface.hasPrefix("llw") || wifiInterfaces.contains(interface) {
            return .wireless
        }
        if interface.hasPrefix("anpi") || interface.hasPrefix("anri") || interface.hasPrefix("en") {
            return .wired
        }
        return .unknown
    }

    /// Decides the overall state from what the probe saw.
    /// - Parameters:
    ///   - agentInterfaces: interfaces of SidecarDisplayAgent's established TCP connections
    ///     (the agent only holds a connection while a session is up). `nil` entries are
    ///     connections whose interface could not be found.
    ///   - relayInterfaces: the same for SidecarRelay, used only to identify the link.
    ///   - sidecarScreenPresent: a screen named "Sidecar…" is attached.
    public static func resolve(
        agentInterfaces: [String?],
        relayInterfaces: [String?],
        sidecarScreenPresent: Bool,
        wifiInterfaces: Set<String>
    ) -> SidecarState {
        guard !agentInterfaces.isEmpty || sidecarScreenPresent else { return .inactive }

        let candidates = (agentInterfaces + relayInterfaces).compactMap { $0 }
        for name in candidates {
            let link = classify(interface: name, wifiInterfaces: wifiInterfaces)
            if link != .unknown { return .active(link: link, interface: name) }
        }
        return .active(link: .unknown, interface: candidates.first)
    }
}
