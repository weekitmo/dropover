import Foundation
import AppKit

enum ThemeMode: String, CaseIterable {
    case system
    case light
    case dark

    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light:  return "浅色"
        case .dark:   return "深色"
        }
    }

    func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light:  NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:   NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

final class PersistenceManager {
    private let groupsKey = "dropover_groups"
    private let persistenceEnabledKey = "dropover_persistence_enabled"
    private let persistenceURLKey = "dropover_persistence_url"
    private let themeKey = "dropover_theme_mode"
    private let windowFrameKey = "dropover_window_frame"
    private let selectedGroupIDKey = "dropover_selected_group_id"
    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    var isPersistenceEnabled: Bool {
        get { userDefaults.bool(forKey: persistenceEnabledKey) && persistenceURL != nil }
        set { userDefaults.set(newValue, forKey: persistenceEnabledKey) }
    }

    func storageDirectoryURL(for selectedDirectory: URL) -> URL {
        selectedDirectory.appendingPathComponent("Dropover", isDirectory: true)
    }

    var persistenceURL: URL? {
        get {
            guard let bookmark = userDefaults.data(forKey: persistenceURLKey) else { return nil }
            var isStale = false
            return try? URL(resolvingBookmarkData: bookmark, options: .withoutUI, bookmarkDataIsStale: &isStale)
        }
        set {
            if let url = newValue {
                let bookmark = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
                userDefaults.set(bookmark, forKey: persistenceURLKey)
            } else {
                userDefaults.removeObject(forKey: persistenceURLKey)
            }
        }
    }

    var selectedGroupID: UUID? {
        get {
            guard let rawValue = userDefaults.string(forKey: selectedGroupIDKey) else { return nil }
            return UUID(uuidString: rawValue)
        }
        set {
            if let newValue {
                userDefaults.set(newValue.uuidString, forKey: selectedGroupIDKey)
            } else {
                userDefaults.removeObject(forKey: selectedGroupIDKey)
            }
        }
    }

    var themeMode: ThemeMode {
        get {
            guard let raw = userDefaults.string(forKey: themeKey),
                  let mode = ThemeMode(rawValue: raw) else { return .system }
            return mode
        }
        set {
            userDefaults.set(newValue.rawValue, forKey: themeKey)
            newValue.apply()
        }
    }

    var windowFrame: NSRect? {
        get {
            guard let string = userDefaults.string(forKey: windowFrameKey) else { return nil }
            let rect = NSRectFromString(string)
            return rect.isEmpty ? nil : rect
        }
        set {
            if let newValue {
                userDefaults.set(NSStringFromRect(newValue), forKey: windowFrameKey)
            } else {
                userDefaults.removeObject(forKey: windowFrameKey)
            }
        }
    }

    func save(items: [DropItem], groups: [ItemGroup], selectedGroupID: UUID? = nil) {
        if let selectedGroupID {
            self.selectedGroupID = selectedGroupID
        }

        let filteredGroups = groups.map { group in
            ItemGroup(id: group.id, name: group.name, items: group.items.validForPersistence())
        }

        if let data = try? JSONEncoder().encode(filteredGroups) {
            userDefaults.set(data, forKey: groupsKey)
        }

        guard isPersistenceEnabled, let directoryURL = persistenceURL else { return }
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            let fileURL = directoryURL.appendingPathComponent("dropover_items.json")
            let data = try JSONEncoder().encode(items.validForPersistence())
            try data.write(to: fileURL)
        } catch {
            print("Dropover: failed to save items: \(error)")
        }
    }

    func loadGroups() -> [ItemGroup] {
        guard let data = userDefaults.data(forKey: groupsKey),
              let groups = try? JSONDecoder().decode([ItemGroup].self, from: data) else {
            return [ItemGroup(name: "默认组")]
        }

        let filteredGroups = groups.map { group in
            ItemGroup(id: group.id, name: group.name, items: group.items.validForPersistence())
        }

        return filteredGroups.isEmpty ? [ItemGroup(name: "默认组")] : filteredGroups
    }

    func loadItems() -> [DropItem] {
        guard isPersistenceEnabled, let directoryURL = persistenceURL else { return [] }
        let fileURL = directoryURL.appendingPathComponent("dropover_items.json")
        guard let data = try? Data(contentsOf: fileURL),
              let items = try? JSONDecoder().decode([DropItem].self, from: data) else {
            return []
        }
        return items.validForPersistence()
    }
}
