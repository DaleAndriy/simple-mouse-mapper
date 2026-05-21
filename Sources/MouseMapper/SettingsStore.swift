import Foundation

final class SettingsStore {
    static let changedNotification = Notification.Name("SettingsStore.changedNotification")

    private let defaults: UserDefaults
    private let key = "MouseMapper.settings.v1"

    private(set) var settings: AppSettings {
        didSet {
            save()
            NotificationCenter.default.post(name: Self.changedNotification, object: self)
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if
            let data = defaults.data(forKey: key),
            let decoded = try? JSONDecoder().decode(AppSettings.self, from: data)
        {
            self.settings = decoded
        } else {
            self.settings = .defaults
        }
    }

    func update(_ change: (inout AppSettings) -> Void) {
        change(&settings)
    }

    func mapping(for buttonNumber: Int64) -> ButtonMapping? {
        guard settings.isGloballyEnabled else { return nil }
        return settings.mappings.first {
            $0.buttonNumber == buttonNumber && $0.isEnabled && $0.shortcut != nil
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}
