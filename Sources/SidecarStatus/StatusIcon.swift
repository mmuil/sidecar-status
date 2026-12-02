import AppKit
import SidecarCore

/// Menu bar icons: an iPad, plus a cable or Wi-Fi badge beside it while Sidecar is connected.
@MainActor
enum StatusIcon {
    static func image(for state: SidecarState) -> NSImage {
        switch state {
        case .inactive:
            return symbol("ipad.landscape", pointSize: 15, label: "Sidecar not connected")
        case .active(.wired, _):
            return composite(badge: "cable.connector.horizontal", label: "Sidecar wired")
        case .active(.wireless, _):
            return composite(badge: "wifi", label: "Sidecar wireless")
        case .active(.unknown, _):
            return composite(badge: "questionmark", label: "Sidecar connected, link unknown")
        }
    }

    private static func symbol(_ name: String, pointSize: CGFloat, weight: NSFont.Weight = .regular, label: String) -> NSImage {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: weight)
        let image = NSImage(systemSymbolName: name, accessibilityDescription: label)?
            .withSymbolConfiguration(config) ?? NSImage()
        image.isTemplate = true
        return image
    }

    private static func composite(badge: String, label: String) -> NSImage {
        let ipad = symbol("ipad.landscape", pointSize: 15, label: label)
        let mark = symbol(badge, pointSize: 11, weight: .semibold, label: label)
        let gap: CGFloat = 2
        let height = max(ipad.size.height, mark.size.height)
        let size = NSSize(width: ipad.size.width + gap + mark.size.width, height: height)
        let image = NSImage(size: size, flipped: false) { _ in
            ipad.draw(in: NSRect(x: 0, y: (height - ipad.size.height) / 2, width: ipad.size.width, height: ipad.size.height))
            mark.draw(in: NSRect(x: ipad.size.width + gap, y: (height - mark.size.height) / 2,
                                 width: mark.size.width, height: mark.size.height))
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = label
        return image
    }
}
