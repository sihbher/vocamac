import Foundation

/// Narrow the hotkey and delivery to the two selected application bundles.
/// The same process must remain active for the lifetime of the recording.
struct ScopedTarget: Equatable {
    let pid: pid_t
    let bundle: String

    init?(pid: pid_t, bundle: String?, path: String?) {
        guard pid > 0, let bundle, let path else { return nil }
        switch (bundle, path) {
        case ("com.microsoft.VSCode", "/Applications/Visual Studio Code.app"),
             ("com.microsoft.clawpilot", "/Applications/Microsoft Scout.app"):
            self.pid = pid
            self.bundle = bundle
        default: return nil
        }
    }

    func permits(_ current: ScopedTarget?, secure: Bool) -> Bool {
        !secure && current == self
    }
}

extension ScopedTarget {
    static func permitsSelectionWrite(role: String?, subrole: String?) -> Bool {
        (role == "AXTextArea" || role == "AXTextField") && subrole != "AXSecureTextField"
    }
}
