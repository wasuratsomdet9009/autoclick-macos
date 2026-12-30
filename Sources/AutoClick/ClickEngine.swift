import CoreGraphics
import Foundation
import os

enum MouseButton: String, CaseIterable {
    case left, right, middle

    fileprivate var events: (down: CGEventType, up: CGEventType, button: CGMouseButton) {
        switch self {
        case .left: (.leftMouseDown, .leftMouseUp, .left)
        case .right: (.rightMouseDown, .rightMouseUp, .right)
        case .middle: (.otherMouseDown, .otherMouseUp, .center)
        }
    }
}

/// Posts mouse clicks at the pointer at a fixed rate. Call `start` and `stop` from one thread.
final class ClickEngine {
    /// Marks our own events so the app can ignore clicks that land on itself.
    static let tag: Int64 = 0x4143_4C4B

    private let queue = DispatchQueue(label: "click", qos: .userInteractive)
    private let counter = OSAllocatedUnfairLock(initialState: 0)
    private var stopSignal: DispatchSemaphore?
    private var activity: NSObjectProtocol?

    /// Where clicks go. Tests replace it to count events without clicking.
    var send: (CGEvent) -> Void = { $0.post(tap: .cghidEventTap) }

    var count: Int { counter.withLock { $0 } }

    func resetCount() { counter.withLock { $0 = 0 } }

    func start(cps: Double, button: MouseButton, double: Bool) {
        stop()
        let source = CGEventSource(stateID: .hidSystemState)
        // The default 0.25 s would freeze the real mouse after every click.
        source?.localEventsSuppressionInterval = 0

        let interval = 1 / cps
        // Up to 35 ms (two frames at 60 fps) so games that check the button once per frame see the press. A double click has three waits: press, gap, press.
        let hold = min(interval * 0.4 / (double ? 3 : 1), 0.035)
        let kind = button.events
        let send = send

        func post(_ type: CGEventType, at point: CGPoint, click: Int64) {
            guard let event = CGEvent(mouseEventSource: source, mouseType: type,
                                      mouseCursorPosition: point, mouseButton: kind.button) else { return }
            // Without this a still-held ⌃ from the shortcut turns every click into a right-click.
            event.flags = []
            event.setIntegerValueField(.mouseEventClickState, value: click)
            event.setIntegerValueField(.eventSourceUserData, value: Self.tag)
            send(event)
        }

        activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical],
                                                         reason: "Auto clicking")
        let signal = DispatchSemaphore(value: 0)
        stopSignal = signal
        queue.async { [counter] in
            var waiter = Waiter(stop: signal)
            var next = DispatchTime.now()
            while true {
                let point = CGEvent(source: nil)?.location ?? .zero
                post(kind.down, at: point, click: 1)
                var stopped = waiter.wait(until: .now() + hold)
                post(kind.up, at: point, click: 1)
                if double, !stopped {
                    stopped = waiter.wait(until: .now() + hold)
                    if stopped { return }
                    post(kind.down, at: point, click: 2)
                    stopped = waiter.wait(until: .now() + hold)
                    post(kind.up, at: point, click: 2)
                }
                counter.withLock { $0 += 1 }
                if stopped { return }

                // Keep the average rate after a late wake-up, but drop anything older than a quarter second.
                next = max(next + interval, .now() - 0.25)
                if waiter.wait(until: next) { return }
            }
        }
    }

    /// When this returns the last press has been released and no more clicks will follow.
    func stop() {
        guard let stopSignal else { return }
        stopSignal.signal()
        queue.sync {}
        self.stopSignal = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
    }
}

/// Sleeps until a deadline or until stopped. While a full-screen game runs, macOS delays the timers of
/// background apps by up to 100 ms and no priority setting avoids it. When a sleep comes back late,
/// short waits busy-wait for the next second instead, then sleeping is tried again.
private struct Waiter {
    let stop: DispatchSemaphore
    private var spinUntil = DispatchTime(uptimeNanoseconds: 0)

    init(stop: DispatchSemaphore) { self.stop = stop }

    /// Returns true when a stop was requested.
    mutating func wait(until deadline: DispatchTime) -> Bool {
        let now = DispatchTime.now()
        if now < spinUntil, deadline < now + 0.15 {
            repeat {
                if stop.wait(timeout: .now()) == .success { return true }
            } while .now() < deadline
            return false
        }
        if stop.wait(timeout: deadline) == .success { return true }
        // Compare with the later of the two: a deadline already in the past is not a late wake-up.
        if .now() > max(deadline, now) + 0.003 { spinUntil = .now() + 1 }
        return false
    }
}
