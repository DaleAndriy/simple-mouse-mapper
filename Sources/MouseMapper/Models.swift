import AppKit
import CoreGraphics
import Foundation

struct KeyboardShortcut: Codable, Equatable {
    var keyCode: UInt16
    var modifierRawValue: UInt
    var displayName: String

    var cgFlags: CGEventFlags {
        CGEventFlags(rawValue: UInt64(modifierRawValue))
    }
}

struct ButtonMapping: Codable, Equatable, Identifiable {
    var id: UUID
    var buttonNumber: Int64
    var buttonName: String
    var shortcut: KeyboardShortcut?
    var isEnabled: Bool

    init(buttonNumber: Int64) {
        self.id = UUID()
        self.buttonNumber = buttonNumber
        self.buttonName = "按钮 \(buttonNumber)"
        self.shortcut = nil
        self.isEnabled = true
    }
}

struct AppSettings: Codable, Equatable {
    var mappings: [ButtonMapping]
    var isGloballyEnabled: Bool
    var launchAtLogin: Bool

    static let defaults = AppSettings(
        mappings: [],
        isGloballyEnabled: true,
        launchAtLogin: true
    )
}

extension NSEvent.ModifierFlags {
    var shortcutFlags: NSEvent.ModifierFlags {
        intersection([.command, .option, .control, .shift, .function])
    }

    var cgEventFlags: CGEventFlags {
        var flags: CGEventFlags = []
        if contains(.command) { flags.insert(.maskCommand) }
        if contains(.option) { flags.insert(.maskAlternate) }
        if contains(.control) { flags.insert(.maskControl) }
        if contains(.shift) { flags.insert(.maskShift) }
        if contains(.function) { flags.insert(.maskSecondaryFn) }
        return flags
    }
}

enum ShortcutFormatter {
    static func displayName(for keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> String {
        let modifierText = [
            modifiers.contains(.control) ? "^" : nil,
            modifiers.contains(.option) ? "⌥" : nil,
            modifiers.contains(.shift) ? "⇧" : nil,
            modifiers.contains(.command) ? "⌘" : nil,
            modifiers.contains(.function) ? "fn" : nil
        ]
        .compactMap { $0 }
        .joined()

        return modifierText + keyName(for: keyCode)
    }

    static func displayName(for keyCode: UInt16, flags: CGEventFlags) -> String {
        let modifierText = [
            flags.contains(.maskControl) ? "^" : nil,
            flags.contains(.maskAlternate) ? "⌥" : nil,
            flags.contains(.maskShift) ? "⇧" : nil,
            flags.contains(.maskCommand) ? "⌘" : nil,
            flags.contains(.maskSecondaryFn) ? "fn" : nil
        ]
        .compactMap { $0 }
        .joined()

        return modifierText + keyName(for: keyCode)
    }

    static func keyName(for keyCode: UInt16) -> String {
        let names: [UInt16: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X",
            8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
            16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6",
            23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0",
            30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 36: "Return",
            37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",",
            44: "/", 45: "N", 46: "M", 47: ".", 48: "Tab", 49: "Space",
            50: "`", 51: "Delete", 53: "Esc", 96: "F5", 97: "F6", 98: "F7",
            99: "F3", 100: "F8", 101: "F9", 103: "F11", 105: "F13",
            107: "F14", 109: "F10", 111: "F12", 113: "F15", 114: "Help",
            115: "Home", 116: "Page Up", 117: "Forward Delete", 118: "F4",
            119: "End", 120: "F2", 121: "Page Down", 122: "F1", 123: "←",
            124: "→", 125: "↓", 126: "↑"
        ]
        return names[keyCode] ?? "Key \(keyCode)"
    }
}
