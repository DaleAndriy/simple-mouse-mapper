import AppKit
import CoreGraphics
import Foundation

final class EventTapManager {
    typealias CaptureHandler = (Int64) -> Void

    private let store: SettingsStore
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var capturedButtonHandler: CaptureHandler?
    private var swallowedButtons = Set<Int64>()

    init(store: SettingsStore) {
        self.store = store
    }

    deinit {
        stop()
    }

    func start() {
        guard eventTap == nil else { return }

        let mask =
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.otherMouseUp.rawValue) |
            (1 << CGEventType.tapDisabledByTimeout.rawValue) |
            (1 << CGEventType.tapDisabledByUserInput.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: EventTapManager.eventCallback,
            userInfo: userInfo
        ) else {
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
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
    }

    func beginCapture(_ handler: @escaping CaptureHandler) {
        capturedButtonHandler = handler
        start()
    }

    func cancelCapture() {
        capturedButtonHandler = nil
    }

    private func handle(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap {
                CGEvent.tapEnable(tap: eventTap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        let buttonNumber = event.getIntegerValueField(.mouseEventButtonNumber)
        guard buttonNumber > 2 else {
            return Unmanaged.passUnretained(event)
        }

        switch type {
        case .otherMouseDown:
            if let handler = capturedButtonHandler {
                capturedButtonHandler = nil
                DispatchQueue.main.async {
                    handler(buttonNumber)
                }
                return nil
            }

            guard let mapping = store.mapping(for: buttonNumber), let shortcut = mapping.shortcut else {
                return Unmanaged.passUnretained(event)
            }

            swallowedButtons.insert(buttonNumber)
            send(shortcut: shortcut)
            return nil

        case .otherMouseUp:
            if swallowedButtons.remove(buttonNumber) != nil {
                return nil
            }
            return Unmanaged.passUnretained(event)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    private func send(shortcut: KeyboardShortcut) {
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }

        let down = CGEvent(keyboardEventSource: source, virtualKey: shortcut.keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: shortcut.keyCode, keyDown: false)
        down?.flags = shortcut.cgFlags
        up?.flags = shortcut.cgFlags
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    private static let eventCallback: CGEventTapCallBack = { proxy, type, event, userInfo in
        guard let userInfo else { return Unmanaged.passUnretained(event) }
        let manager = Unmanaged<EventTapManager>.fromOpaque(userInfo).takeUnretainedValue()
        return manager.handle(proxy: proxy, type: type, event: event)
    }
}
