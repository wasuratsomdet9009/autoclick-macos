import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var label: String

    static let standard = Shortcut(keyCode: UInt32(kVK_ANSI_C), modifiers: UInt32(controlKey | optionKey), label: "C")

    private static let modifierMap: [(NSEvent.ModifierFlags, Int, String)] = [
        (.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘"),
    ]

    private static let functionKeys = [
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    ]

    private static let namedKeys: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌅", kVK_Tab: "⇥", kVK_Escape: "⎋",
        kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
    ]

    var display: String {
        Self.modifierMap.filter { modifiers & UInt32($0.1) != 0 }.map(\.2).joined() + label
    }

    /// F-keys work alone; any other key needs ⌘, ⌃ or ⌥ so normal typing never triggers it.
    static func from(_ event: NSEvent) -> Shortcut? {
        let code = Int(event.keyCode)
        let held = modifierMap.filter { event.modifierFlags.contains($0.0) }
        let modifiers = UInt32(held.reduce(0) { $0 | $1.1 })
        if let index = functionKeys.firstIndex(of: code) {
            return Shortcut(keyCode: UInt32(code), modifiers: modifiers, label: "F\(index + 1)")
        }
        guard modifiers & UInt32(cmdKey | controlKey | optionKey) != 0,
              let label = namedKeys[code] ?? latinLabel(for: event.keyCode) else { return nil }
        return Shortcut(keyCode: UInt32(code), modifiers: modifiers, label: label)
    }

    /// The key's Latin letter even when a Thai (or other non-Latin) layout is active.
    private static func latinLabel(for keyCode: UInt16) -> String? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var length = 0
        var chars = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes {
            UCKeyTranslate($0.bindMemory(to: UCKeyboardLayout.self).baseAddress, keyCode, UInt16(kUCKeyActionDisplay),
                           0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                           &deadKeys, chars.count, &length, &chars)
        }
        let text = String(utf16CodeUnits: chars, count: length).uppercased()
        return status == noErr && !text.isEmpty ? text : nil
    }
}

/// One system-wide shortcut. Carbon hotkeys need no Accessibility permission.
final class HotKeyCenter {
    var onPress: () -> Void = {}
    private var hotKey: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init() {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            Unmanaged<HotKeyCenter>.fromOpaque(context!).takeUnretainedValue().onPress()
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }

    func register(_ shortcut: Shortcut) -> Bool {
        unregister()
        let id = EventHotKeyID(signature: 0x4143_4C4B, id: 1)
        return RegisterEventHotKey(shortcut.keyCode, shortcut.modifiers, id,
                                   GetApplicationEventTarget(), 0, &hotKey) == noErr
    }

    func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
    }
}
