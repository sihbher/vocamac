import AppKit
import Carbon.HIToolbox

extension ScopedTarget {
    @MainActor static var current: ScopedTarget? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        return ScopedTarget(pid: app.processIdentifier, bundle: app.bundleIdentifier,
                            path: app.bundleURL?.standardizedFileURL.path)
    }

    @MainActor var active: Bool {
        permits(Self.current, secure: IsSecureEventInputEnabled())
    }

    /// Use the target's own Paste action. Never synthesize session events.
    /// An unavailable or disabled menu leaves the explicit manual paste path.
    @MainActor func pressPaste(changeCount: Int) -> Bool {
        guard active, AXIsProcessTrusted() else { return false }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        guard let value = Self.attribute(app, kAXMenuBarAttribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return false }
        let bar = value as! AXUIElement
        for top in Self.children(bar) {
            guard let menu = Self.children(top).first else { continue }
            for item in Self.children(menu) {
                guard let character = Self.attribute(item, kAXMenuItemCmdCharAttribute) as? String,
                      character.lowercased() == "v",
                      (Self.attribute(item, kAXMenuItemCmdModifiersAttribute) as? NSNumber)?.intValue == 0,
                      (Self.attribute(item, kAXEnabledAttribute) as? Bool) == true else { continue }
                guard active, NSPasteboard.general.changeCount == changeCount else { return false }
                return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
            }
        }
        return false
    }

    private static func attribute(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
        return value
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }
}
