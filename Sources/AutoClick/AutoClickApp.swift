import SwiftUI

@main
enum Main {
    static func main() {
        if CommandLine.arguments.contains(AppModel.permissionCheckFlag) {
            exit(CGPreflightPostEventAccess() ? 0 : 1)
        }
        AutoClickApp.main()
    }
}

struct AutoClickApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            let model = delegate.model
            Button(model.isRunning ? "หยุด" : "เริ่มคลิก") { model.toggle() }
            Button("แสดงหน้าต่าง") { model.showWindow() }
            Divider()
            Button("ออกจาก AutoClick") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: delegate.model.isRunning ? "cursorarrow.click.2" : "cursorarrow.click")
                .accessibilityLabel(delegate.model.isRunning ? "AutoClick กำลังคลิก" : "AutoClick")
        }
    }
}

/// Owns the window directly. A SwiftUI `Window` with a hidden title bar that resizes to its content
/// crashes in AppKit's constraint pass on macOS 27.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var window: NSWindow!
    private let noticePanel = NoticePanel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: ContentView.width, height: 500),
                          styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "AutoClick"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false

        // Blurs the desktop behind the window; the glass controls sit on top of it.
        let backdrop = NSVisualEffectView()
        backdrop.material = .popover
        backdrop.blendingMode = .behindWindow
        window.contentView = backdrop

        let host = NSHostingView(rootView: ContentView(model: model) { [unowned self] in fit(height: $0) })
        host.sizingOptions = []
        host.safeAreaRegions = []
        host.frame = backdrop.bounds
        host.autoresizingMask = [.width, .height]
        backdrop.addSubview(host)

        window.center()
        window.setFrameAutosaveName("AutoClickWindow")
        model.notify = { [noticePanel] in noticePanel.show($0) }
        model.showWindow = { [unowned self] in
            window.makeKeyAndOrderFront(nil)
            NSApp.activate()
        }
        model.showWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        model.showWindow()
        return false
    }

    /// Grows or shrinks downwards. Deferred so the window never resizes inside a layout pass.
    private func fit(height: CGFloat) {
        DispatchQueue.main.async { [self] in
            var frame = window.frame
            frame.origin.y += frame.height - height
            frame.size.height = height
            window.setFrame(frame, display: true)
        }
    }
}
