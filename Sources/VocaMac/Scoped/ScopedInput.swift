import AppKit
import Carbon.HIToolbox

/// Owned by HotKeyManager. Only the main run loop creates, drives and
/// invalidates the tap. No system events can be modified by a passive tap.
@MainActor
final class ScopedInput {
    private let registry = CarbonHotKeyRegistry()
    private var observer: NSObjectProtocol?
    private var target: ScopedTarget?
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var wantsModifiers = false
    private var combos: [UInt32: HotKeyCombo] = [:]
    private let monitor = SecureInputMonitor()
    var flagsChanged: ((CGEvent) -> Void)?
    var cancelled: (() -> Void)?
    var press: ((UInt32) -> Void)?
    var release: ((UInt32) -> Void)?
    var secureChanged: ((Bool) -> Void)?

    func start() {
        registry.onPress = { [weak self] key in
            guard let self, self.target?.active == true else { return }
            self.press?(key)
        }
        registry.onRelease = { [weak self] key in
            guard let self, self.target?.active == true else { return }
            self.release?(key)
        }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } }
        monitor.onChange = { [weak self] secure in
            self?.secureChanged?(secure)
            self?.refresh()
        }
        monitor.start()
    }

    func configure(modifier: Bool, bindings: [UInt32: HotKeyCombo]) {
        wantsModifiers = modifier
        combos = bindings
        refresh()
    }

    func refresh() {
        let next = IsSecureEventInputEnabled() ? nil : ScopedTarget.current
        if target != next {
            if target != nil { cancelled?() }
            removeTap()
            registry.unregisterAll()
            target = next
        }
        guard next != nil else { return }
        registry.register(combos)
        guard wantsModifiers else {
            removeTap()
            return
        }
        guard CGPreflightListenEventAccess() else {
            VocaLogger.warning(.hotKeyManager, "Modifier shortcut unavailable without Input Monitoring. Select a function key.")
            removeTap()
            return
        }
        if let tap, CGEvent.tapIsEnabled(tap: tap) { return }
        removeTap()
        installTap()
    }

    private func installTap() {
        let mask = CGEventMask(1) << CGEventType.flagsChanged.rawValue
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
            eventsOfInterest: mask, callback: { _, kind, event, raw in
                guard let raw else { return Unmanaged.passUnretained(event) }
                let input = Unmanaged<ScopedInput>.fromOpaque(raw).takeUnretainedValue()
                MainActor.assumeIsolated { input.receive(kind, event) }
                return Unmanaged.passUnretained(event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()
        ), let item = CFMachPortCreateRunLoopSource(nil, port, 0) else {
            VocaLogger.warning(.hotKeyManager, "Cannot start passive modifier listener")
            return
        }
        tap = port
        source = item
        CFRunLoopAddSource(CFRunLoopGetMain(), item, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
        VocaLogger.info(.hotKeyManager, "Passive modifier listener enabled for selected app")
    }

    private func receive(_ kind: CGEventType, _ event: CGEvent) {
        if kind == .tapDisabledByTimeout || kind == .tapDisabledByUserInput {
            cancelled?()
            if let tap, target?.active == true { CGEvent.tapEnable(tap: tap, enable: true) }
        } else if kind == .flagsChanged, target?.active == true {
            flagsChanged?(event)
        }
    }

    private func removeTap() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
    }

    func stop() {
        if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observer = nil
        monitor.onChange = nil
        monitor.stop()
        registry.unregisterAll()
        removeTap()
        target = nil
    }
}
