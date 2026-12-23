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

    // Once an AX action has been dispatched, even a timeout can mean success.
    // Never follow an attempted write with another automatic insertion.
    @MainActor func pressPaste(text: String, changeCount: Int) -> String {
        guard active else { return "manual: target inactive" }
        guard AXIsProcessTrusted() else { return "manual: accessibility unavailable" }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.3)
        let code = bundle == "com.microsoft.VSCode"
        let focus = code ? Self.focused(app) : nil
        func unchanged() -> Bool {
            guard active, NSPasteboard.general.changeCount == changeCount else { return false }
            guard let focus else { return true }
            guard let current = Self.focused(app) else { return false }
            return CFEqual(current, focus)
        }

        var disabledShortcut = false
        var namedPaste: AXUIElement?
        var reason = "no menu bar"
        if let value = Self.attribute(app, kAXMenuBarAttribute), let bar = AXCast.element(value) {
            reason = "no paste item"
            for top in Self.children(bar) {
                guard let menu = Self.children(top).first else { continue }
                let edit = code && ["Edit", "Editar", "Edición"].contains(Self.title(top))
                for item in Self.children(menu) {
                    let key = Self.attribute(item, kAXMenuItemCmdCharAttribute) as? String
                    let shortcut = key?.lowercased() == "v" &&
                        (Self.attribute(item, kAXMenuItemCmdModifiersAttribute) as? NSNumber)?.intValue == 0
                    guard shortcut || (edit && ["Paste", "Pegar"].contains(Self.title(item))) else { continue }
                    guard Self.attribute(item, kAXEnabledAttribute) as? Bool == true else {
                        if shortcut { disabledShortcut = true }
                        reason = "paste disabled"
                        continue
                    }
                    if shortcut {
                        guard unchanged() else { return "manual: context changed" }
                        return Self.press(item, via: "shortcut")
                    }
                    namedPaste = item
                }
            }
        }
        if let namedPaste {
            guard unchanged() else { return "manual: context changed" }
            return Self.press(namedPaste, via: "edit menu")
        }
        // Copilot can accept the physical shortcut while the native menu is
        // disabled and Electron exposes no focused AX control. Never broadcast
        // keys to the session, request PostEvent access, or retry after posting.
        if code, disabledShortcut, focus == nil {
            guard let key = TextInjector.keyCode(forCharacter: "v"),
                  let down = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true),
                  let up = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: false) else {
                return "manual: no paste shortcut for layout"
            }
            down.flags = [.maskCommand]
            up.flags = [.maskCommand]
            guard unchanged(), Self.focused(app) == nil else { return "manual: context changed" }
            down.postToPid(pid)
            up.postToPid(pid)
            return "requested VS Code paste by PID (disabled menu)"
        }
        guard code, let focus else { return "manual: \(reason), no eligible focus" }
        var owner: pid_t = 0
        guard AXUIElementGetPid(focus, &owner) == .success, owner == pid else {
            return "manual: focus owner mismatch"
        }
        let role = Self.attribute(focus, kAXRoleAttribute) as? String
        let subrole = Self.attribute(focus, kAXSubroleAttribute) as? String
        var writable = DarwinBoolean(false)
        guard Self.permitsSelectionWrite(role: role, subrole: subrole),
              AXUIElementIsAttributeSettable(focus, kAXSelectedTextAttribute as CFString, &writable) == .success,
              writable.boolValue else { return "manual: \(reason), selection unavailable" }
        guard unchanged() else { return "manual: context changed" }
        let result = AXUIElementSetAttributeValue(focus, kAXSelectedTextAttribute as CFString, text as CFString)
        return "selection after \(reason), AX result \(result.rawValue)"
    }

    private static func focused(_ app: AXUIElement) -> AXUIElement? {
        guard let value = attribute(app, kAXFocusedUIElementAttribute) else { return nil }
        return AXCast.element(value)
    }

    private static func title(_ item: AXUIElement) -> String {
        attribute(item, kAXTitleAttribute) as? String ?? ""
    }

    private static func press(_ item: AXUIElement, via route: String) -> String {
        let result = AXUIElementPerformAction(item, kAXPressAction as CFString)
        return "paste via \(route), AX result \(result.rawValue)"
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
