import SwiftUI

struct Notice: Equatable {
    let symbol: String
    let title: String
    let detail: String
}

/// A small glass pill at the top of the screen. Unlike Notification Center banners it also shows over
/// full-screen games and during Focus. It ignores the mouse, so clicks pass through it.
@MainActor
final class NoticePanel {
    private let panel: NSPanel
    private var hide: DispatchWorkItem?

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        // Draw once while invisible: the first glass render takes over 100 ms.
        panel.alphaValue = 0
        layOut(Notice(symbol: "stop.fill", title: " ", detail: " "))
        panel.orderFrontRegardless()
    }

    private func layOut(_ notice: Notice) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? .main else { return }
        let host = NSHostingView(rootView: NoticeView(notice: notice))
        host.safeAreaRegions = []
        let size = host.fittingSize
        panel.contentView = host
        // Below the menu bar or notch.
        let top = min(screen.visibleFrame.maxY, screen.frame.maxY - screen.safeAreaInsets.top)
        panel.setFrame(NSRect(x: screen.frame.midX - size.width / 2, y: top - size.height,
                              width: size.width, height: size.height), display: true)
    }

    func show(_ notice: Notice) {
        layOut(notice)
        // No fade-in: it has to appear the moment the shortcut is pressed.
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            panel.animator().alphaValue = 1
        }
        panel.orderFrontRegardless()

        hide?.cancel()
        let work = DispatchWorkItem { [panel] in
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                panel.animator().alphaValue = 0
            }
        }
        hide = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)

        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: "\(notice.title) \(notice.detail)", .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }
}

private struct NoticeView: View {
    let notice: Notice

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: notice.symbol).font(.title2).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(notice.title).font(.headline)
                Text(notice.detail).font(.callout).monospacedDigit().opacity(0.85)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 22)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .capsule)
        .padding(16)
        .fixedSize()
    }
}
