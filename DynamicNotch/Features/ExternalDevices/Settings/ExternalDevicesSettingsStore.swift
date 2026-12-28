import Combine
import Foundation

@MainActor
final class ExternalDevicesSettingsStore: SettingsStoreBase {
    @StoredDefault(key: GeneralSettingsStorage.Keys.externalDrivesNotificationsEnabled, defaultValue: true)
    var isExternalDrivesNotificationsEnabled: Bool

    @StoredDefault(
        key: GeneralSettingsStorage.Keys.externalDrivesNotificationDuration,
        defaultValue: 8,
        transform: SettingsStoreBase.clampNotificationDuration
    )
    var externalDrivesNotificationDuration: Int

    @StoredDefault(key: GeneralSettingsStorage.Keys.externalDrivesShowEjected, defaultValue: true)
    var isExternalDrivesShowEjectedEnabled: Bool

    @StoredDefault(key: GeneralSettingsStorage.Keys.appNotificationsEnabled, defaultValue: true)
    var isAppNotificationsEnabled: Bool

    @StoredDefault(key: GeneralSettingsStorage.Keys.appNotificationsShowText, defaultValue: true)
    var isAppNotificationTextShown: Bool

    @StoredDefault(key: GeneralSettingsStorage.Keys.appNotificationsHideBanner, defaultValue: true)
    var isSystemBannerHidden: Bool

    override init(defaults: UserDefaults) {
        super.init(defaults: defaults)
    }

    func reset() {
        isExternalDrivesNotificationsEnabled = defaultBool(for: GeneralSettingsStorage.Keys.externalDrivesNotificationsEnabled)
        externalDrivesNotificationDuration = Self.defaultNotificationDuration(for: GeneralSettingsStorage.Keys.externalDrivesNotificationDuration)
        isExternalDrivesShowEjectedEnabled = defaultBool(for: GeneralSettingsStorage.Keys.externalDrivesShowEjected)
        isAppNotificationsEnabled = defaultBool(for: GeneralSettingsStorage.Keys.appNotificationsEnabled)
        isAppNotificationTextShown = defaultBool(for: GeneralSettingsStorage.Keys.appNotificationsShowText)
        isSystemBannerHidden = defaultBool(for: GeneralSettingsStorage.Keys.appNotificationsHideBanner)
    }
}


