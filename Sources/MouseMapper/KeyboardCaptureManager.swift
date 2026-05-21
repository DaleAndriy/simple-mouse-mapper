import CoreGraphics
import Foundation

final class KeyboardCaptureManager {
    typealias RecordHandler = (KeyboardShortcut) -> Void
    typealias CancelHandler = () -> Void

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var onRecord: RecordHandler?
    private var onCancel: CancelHandler?

    deinit {
        stop()
    }

    @discardableResult
    func start(onRecord: @escaping RecordHandler, onCancel: @escaping CancelHandler) -> Bool {
        stop()
        self.onRecord = onRecord
        self.onCancel = onCancel

        let mask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << CGEventType.tapDisabledByTimeout.rawValue) |
            (1 << CGEventType.tapDisabledByUserInput.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: KeyboardCaptureManager.eventCallback,
            userInfo: userInfo
        ) else {
            stop()
            return false
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func stop() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        onRecord = nil
        onCancel = nil
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return nil
        }

        guard type == .keyDown else {
            return nil
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        if keyCode == 53 {
            DispatchQueue.main.async { [weak self] in
                let onCancel = self?.onCancel
                self?.stop()
                onCancel?()
            }
            return nil
        }

        let flags = shortcutFlags(from: event.flags)
        let shortcut = KeyboardShortcut(
            keyCode: keyCode,
            modifierRawValue: UInt(flags.rawValue),
            displayName: ShortcutFormatter.displayName(for: keyCode, flags: flags)
        )

        DispatchQueue.main.async { [weak self] in
            let onRecord = self?.onRecord
            self?.stop()
            onRecord?(shortcut)
        }
        return nil
    }

    private func shortcutFlags(from flags: CGEventFlags) -> CGEventFlags {
        var shortcutFlags: CGEventFlags = []
        if flags.contains(.maskControl) { shortcutFlags.insert(.maskControl) }
        if flags.contains(.maskAlternate) { shortcutFlags.insert(.maskAlternate) }
        if flags.contains(.maskShift) { shortcutFlags.insert(.maskShift) }
        if flags.contains(.maskCommand) { shortcutFlags.insert(.maskCommand) }
        if flags.contains(.maskSecondaryFn) { shortcutFlags.insert(.maskSecondaryFn) }
        return shortcutFlags
    }

    private static let eventCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else { return nil }
        let manager = Unmanaged<KeyboardCaptureManager>.fromOpaque(userInfo).takeUnretainedValue()
        return manager.handle(type: type, event: event)
    }
}
