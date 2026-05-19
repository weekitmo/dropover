import SwiftUI

struct ItemGroup: Identifiable, Codable {
    let id: UUID
    var name: String
    var items: [DropItem]

    init(id: UUID = UUID(), name: String, items: [DropItem] = []) {
        self.id = id
        self.name = name
        self.items = items
    }
}

final class AppState: ObservableObject {
    static let lockStateChangedNotification = Notification.Name("DropoverLockStateChanged")
    static let lockStateUserInfoKey = "isLocked"

    @Published var items: [DropItem] = []
    @Published var isWindowVisible: Bool = false
    @Published var groups: [ItemGroup] = [ItemGroup(name: "默认组")]
    @Published var currentGroupIndex: Int = 0
    @Published var isLocked: Bool = false {
        didSet {
            guard oldValue != isLocked else { return }
            NotificationCenter.default.post(
                name: Self.lockStateChangedNotification,
                object: self,
                userInfo: [Self.lockStateUserInfoKey: isLocked]
            )
        }
    }

    let persistence: PersistenceManager

    var currentGroupName: String {
        groups[currentGroupIndex].name
    }

    init(persistence: PersistenceManager = PersistenceManager()) {
        self.persistence = persistence
        groups = persistence.loadGroups()
        let selectedGroupID = persistence.selectedGroupID
        currentGroupIndex = groups.firstIndex { $0.id == selectedGroupID } ?? 0

        if persistence.isPersistenceEnabled {
            let persistedItems = persistence.loadItems()
            if !persistedItems.isEmpty {
                items = persistedItems
                syncItemsToCurrentGroup()
            } else {
                items = groups[currentGroupIndex].items
            }
        } else {
            items = groups[currentGroupIndex].items
        }
        persistCurrentGroupSelection()
    }

    func addItems(_ newItems: [DropItem]) {
        items.append(contentsOf: newItems)
        syncItemsToCurrentGroup()
        isWindowVisible = true
    }

    func removeItem(_ item: DropItem) {
        items.removeAll { $0.id == item.id }
        syncItemsToCurrentGroup()
    }

    func removeAll() {
        items.removeAll()
        syncItemsToCurrentGroup()
    }

    func createNewGroup() {
        syncItemsToCurrentGroup()
        let newGroup = ItemGroup(name: "组 \(groups.count + 1)")
        groups.append(newGroup)
        currentGroupIndex = groups.count - 1
        items = []
        persistCurrentGroupSelection()
    }

    func switchToGroup(_ index: Int) {
        guard index < groups.count else { return }
        syncItemsToCurrentGroup()
        currentGroupIndex = index
        items = groups[index].items
        persistCurrentGroupSelection()
    }

    func deleteCurrentGroup() {
        guard groups.count > 1 else { return }
        groups.remove(at: currentGroupIndex)
        if currentGroupIndex >= groups.count {
            currentGroupIndex = groups.count - 1
        }
        items = groups[currentGroupIndex].items
        persistCurrentGroupSelection()
    }

    func renameCurrentGroup(to name: String) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        groups[currentGroupIndex].name = name.trimmingCharacters(in: .whitespaces)
    }

    var themeMode: ThemeMode {
        get { persistence.themeMode }
        set { persistence.themeMode = newValue }
    }

    func clearCurrentGroup() {
        items.removeAll()
        syncItemsToCurrentGroup()
    }

    private func syncItemsToCurrentGroup() {
        groups[currentGroupIndex].items = items
    }

    private func persistCurrentGroupSelection() {
        guard groups.indices.contains(currentGroupIndex) else { return }
        persistence.selectedGroupID = groups[currentGroupIndex].id
    }

    func toggleWindow() {
        isWindowVisible.toggle()
    }

    func showWindow() {
        isWindowVisible = true
    }

    func hideWindow() {
        isWindowVisible = false
    }

    func save() {
        syncItemsToCurrentGroup()
        persistence.save(items: items, groups: groups, selectedGroupID: groups[currentGroupIndex].id)
    }
}
