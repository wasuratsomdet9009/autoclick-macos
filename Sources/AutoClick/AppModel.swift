import AppKit
import CoreGraphics
import Observation
import UniformTypeIdentifiers

enum Speed: String, CaseIterable {
    case low, medium, max, custom
}

extension Double {
    var rateText: String { formatted(.number.precision(.fractionLength(0...2))) }
}

struct TargetApp: Codable, Identifiable, Equatable {
    let id: String
    let name: String
}

@MainActor @Observable
final class AppModel {
    static let permissionCheckFlag = "--check-permission"
    static let customRange = 0.1...200.0

    var speed: Speed { didSet { save(speed.rawValue, "speed"); applyLive() } }
    var customCPS: Double {
        didSet {
            let clamped = min(Swift.max(customCPS, Self.customRange.lowerBound), Self.customRange.upperBound)
            if clamped != customCPS { customCPS = clamped }
            save(customCPS, "customCPS")
            applyLive()
        }
    }
    var button: MouseButton { didSet { save(button.rawValue, "button"); applyLive() } }
    var isDouble: Bool { didSet { save(isDouble, "double"); applyLive() } }

    /// When on, clicking works only in `targets`.
    var onlyTargets: Bool { didSet { save(onlyTargets, "onlyTargets"); frontmostOrTargetsChanged() } }
    private(set) var targets: [TargetApp] {
        didSet { save(try? JSONEncoder().encode(targets), "targets"); frontmostOrTargetsChanged() }
    }
    private var frontmost = NSWorkspace.shared.frontmostApplication
    /// The app being clicked in. Leaving it stops clicking.
    private var clickingIn: pid_t?

    private var isAllowed: Bool { !onlyTargets || targets.contains { $0.id == frontmost?.bundleIdentifier } }
    /// Started from our own window or outside the selected apps: clicking begins at the next app that qualifies.
    var isWaiting: Bool { isRunning && clickingIn == nil }

    private(set) var shortcut: Shortcut
    private(set) var isRunning = false
    private(set) var clickCount = 0
    private(set) var isTrusted = CGPreflightPostEventAccess()
    private(set) var isRecording = false
    private(set) var shortcutError: String?

    /// Set by the app delegate, which owns the window.
    @ObservationIgnored var showWindow: () -> Void = {}

    /// Shows a short on-screen message. Set by the app delegate.
    @ObservationIgnored var notify: (Notice) -> Void = { _ in }

    @ObservationIgnored private let engine = ClickEngine()
    @ObservationIgnored private let hotKey = HotKeyCenter()
    @ObservationIgnored private var countTimer: Timer?
    @ObservationIgnored private var trustTimer: Timer?
    @ObservationIgnored private var recordMonitor: Any?

    var cps: Double { cps(for: speed) }

    func cps(for speed: Speed) -> Double {
        switch speed {
        case .low: 2
        case .medium: 10
        case .max: 100
        case .custom: customCPS
        }
    }

    init() {
        let store = UserDefaults.standard
        speed = store.string(forKey: "speed").flatMap(Speed.init) ?? .medium
        customCPS = store.object(forKey: "customCPS") as? Double ?? 20
        button = store.string(forKey: "button").flatMap(MouseButton.init) ?? .left
        isDouble = store.bool(forKey: "double")
        onlyTargets = store.bool(forKey: "onlyTargets")
        targets = store.data(forKey: "targets")
            .flatMap { try? JSONDecoder().decode([TargetApp].self, from: $0) } ?? []
        shortcut = store.data(forKey: "shortcut")
            .flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? .standard

        hotKey.onPress = { [unowned self] in MainActor.assumeIsolated { toggle() } }
        updateHotKey()

        // Drop our own clicks when the pointer is over our windows, so we never press "stop" ourselves.
        NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
                                                    .otherMouseDown, .otherMouseUp]) { event in
            event.cgEvent?.getIntegerValueField(.eventSourceUserData) == ClickEngine.tag ? nil : event
        }

        let center = NotificationCenter.default
        center.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [unowned self] _ in
            MainActor.assumeIsolated { stop() }
        }
        center.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [unowned self] _ in
            MainActor.assumeIsolated { checkTrust() }
        }
        center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [unowned self] _ in
            MainActor.assumeIsolated { endRecording() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [unowned self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                frontmost = app
                frontmostOrTargetsChanged()
            }
        }
        checkTrust()
    }

    // MARK: Clicking

    func toggle() { isRunning ? stop() : start() }

    func start() {
        guard !isRunning else { return }
        checkTrust()
        guard isTrusted else {
            showWindow()
            requestTrust()
            return
        }
        engine.resetCount()
        clickCount = 0
        isRunning = true
        beginIfPossible()
        if isWaiting {
            notify(Notice(symbol: "hourglass", title: "พร้อมแล้ว",
                          detail: onlyTargets ? "จะเริ่มเมื่อสลับไปแอปที่เลือก" : "จะเริ่มเมื่อสลับไปแอปอื่น"))
        }
        countTimer = every(0.1) { [unowned self] in clickCount = engine.count }
    }

    /// `movedTo` is the app the user switched to, when that is why clicking stops.
    func stop(movedTo app: String? = nil) {
        guard isRunning else { return }
        engine.stop()
        countTimer?.invalidate()
        clickCount = engine.count
        isRunning = false
        clickingIn = nil
        updateHotKey()
        let total = "คลิกไป \(clickCount.formatted()) ครั้ง"
        notify(app.map { Notice(symbol: "stop.fill", title: "หยุดอัตโนมัติ", detail: "ย้ายไป \($0) · \(total)") }
            ?? Notice(symbol: "stop.fill", title: "หยุดแล้ว", detail: total))
    }

    private func beginIfPossible() {
        guard isAllowed, let frontmost, frontmost != .current else { return }
        clickingIn = frontmost.processIdentifier
        applyLive()
        notify(Notice(symbol: "cursorarrow.click.2", title: "เริ่มคลิกแล้ว",
                      detail: "\(cps.rateText) ครั้ง/วินาที · กด \(shortcut.display) เพื่อหยุด"))
    }

    /// Restarts the engine with the current settings.
    private func applyLive() {
        if clickingIn != nil { engine.start(cps: cps, button: button, double: isDouble) }
    }

    // MARK: Selected apps

    func addTarget(_ app: TargetApp) {
        if !targets.contains(where: { $0.id == app.id }) { targets.append(app) }
    }

    func removeTarget(_ app: TargetApp) { targets.removeAll { $0.id == app.id } }

    /// Apps with a Dock icon that are open now and not selected yet.
    var addableApps: [TargetApp] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0 != .current }
            .compactMap { app in app.bundleIdentifier.map { TargetApp(id: $0, name: app.localizedName ?? $0) } }
            .filter { app in !targets.contains { $0.id == app.id } }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func chooseTargetFromDisk() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(filePath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.prompt = "เพิ่ม"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let id = Bundle(url: url)?.bundleIdentifier else { continue }
            addTarget(TargetApp(id: id, name: FileManager.default.displayName(atPath: url.path)))
        }
    }

    private func frontmostOrTargetsChanged() {
        if isWaiting {
            beginIfPossible()
        } else if isRunning, clickingIn != frontmost?.processIdentifier || !isAllowed {
            stop(movedTo: frontmost?.localizedName)
        }
        updateHotKey()
    }

    // MARK: Permission

    /// Granted by the app's switch in the Accessibility list. `AXIsProcessTrusted` is not reliable here: it was
    /// true with the switch off, because of a session-only grant, while macOS dropped every click.
    func requestTrust() {
        _ = CGRequestPostEventAccess()
    }

    func openTrustSettings() {
        requestTrust()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    private func checkTrust() {
        isTrusted = CGPreflightPostEventAccess()
        if isTrusted {
            trustTimer?.invalidate()
            trustTimer = nil
        } else if trustTimer == nil {
            trustTimer = every(2) { [unowned self] in relaunchIfGranted() }
        }
    }

    /// macOS caches the permission per process, so a running app never sees the switch being turned on.
    /// A fresh child process does; once it is allowed, start over with a new copy of the app.
    private func relaunchIfGranted() {
        let check = Process()
        check.executableURL = Bundle.main.executableURL
        check.arguments = [Self.permissionCheckFlag]
        check.terminationHandler = { process in
            guard process.terminationStatus == 0 else { return }
            DispatchQueue.main.async { [self] in
                guard trustTimer != nil else { return }
                trustTimer?.invalidate()
                trustTimer = nil
                hotKey.unregister()
                let options = NSWorkspace.OpenConfiguration()
                options.createsNewApplicationInstance = true
                NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: options) { _, _ in
                    DispatchQueue.main.async { NSApp.terminate(nil) }
                }
            }
        }
        try? check.run()
    }

    // MARK: Shortcut

    func beginRecording() {
        guard !isRecording else { return }
        stop()
        shortcutError = nil
        isRecording = true
        updateHotKey()
        recordMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [unowned self] event in
            MainActor.assumeIsolated { record(event) }
            return nil
        }
    }

    func endRecording() {
        guard isRecording else { return }
        if let recordMonitor { NSEvent.removeMonitor(recordMonitor) }
        recordMonitor = nil
        isRecording = false
        updateHotKey()
    }

    private func record(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if event.keyCode == 53, modifiers.isEmpty {
            shortcutError = nil
            endRecording()
            return
        }
        guard let new = Shortcut.from(event) else {
            shortcutError = "ต้องมี ⌘ ⌃ หรือ ⌥ ร่วมด้วย"
            return
        }
        shortcutError = nil
        if hotKey.register(new) {
            shortcut = new
            save(try? JSONEncoder().encode(new), "shortcut")
        } else {
            shortcutError = "ใช้ \(new.display) ไม่ได้ ลองปุ่มอื่น"
        }
        endRecording()
    }

    /// Outside the selected apps the shortcut is released, so they receive the key themselves. While running it stays
    /// registered everywhere, so clicking can always be stopped.
    private func updateHotKey() {
        let wanted = !isRecording && (isAllowed || isRunning || frontmost == .current)
        if !wanted {
            hotKey.unregister()
        } else if !hotKey.register(shortcut) {
            shortcutError = "ใช้ \(shortcut.display) ไม่ได้ ลองปุ่มอื่น"
        }
    }

    // MARK: Helpers

    private func save(_ value: Any?, _ key: String) { UserDefaults.standard.set(value, forKey: key) }

    /// `.common` mode keeps ticking while a slider is dragged or a menu is open.
    private func every(_ seconds: Double, _ body: @escaping @MainActor () -> Void) -> Timer {
        let timer = Timer(timeInterval: seconds, repeats: true) { _ in MainActor.assumeIsolated(body) }
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }
}
