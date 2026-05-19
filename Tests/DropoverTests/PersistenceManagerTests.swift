import XCTest
@testable import Dropover

final class PersistenceManagerTests: XCTestCase {
    func testLoadGroupsFiltersDeletedFileReferences() throws {
        let defaults = try makeIsolatedDefaults()
        let persistence = PersistenceManager(userDefaults: defaults.userDefaults)
        let fileURL = try makeTemporaryFile()
        let bookmark = try makeBookmark(for: fileURL)
        let fileItem = DropItem(type: .file, name: fileURL.lastPathComponent, fileBookmark: bookmark)
        let textItem = DropItem(type: .text, name: "note", textContent: "still valid")
        let group = ItemGroup(name: "工作区", items: [fileItem, textItem])

        persistence.save(items: group.items, groups: [group], selectedGroupID: group.id)
        try FileManager.default.removeItem(at: fileURL)

        let loadedGroup = try XCTUnwrap(persistence.loadGroups().first)
        XCTAssertEqual(loadedGroup.items.map(\.type), [.text])
    }

    func testLoadItemsFiltersDeletedFileReferencesWhenPersistenceIsEnabled() throws {
        let defaults = try makeIsolatedDefaults()
        let persistence = PersistenceManager(userDefaults: defaults.userDefaults)
        let persistenceDirectory = try makeTemporaryDirectory()
        let fileURL = try makeTemporaryFile()
        let bookmark = try makeBookmark(for: fileURL)
        let fileItem = DropItem(type: .file, name: fileURL.lastPathComponent, fileBookmark: bookmark)
        let textItem = DropItem(type: .text, name: "note", textContent: "still valid")

        persistence.isPersistenceEnabled = true
        persistence.persistenceURL = persistenceDirectory
        persistence.save(items: [fileItem, textItem], groups: [ItemGroup(name: "工作区", items: [fileItem, textItem])])
        try FileManager.default.removeItem(at: fileURL)

        XCTAssertEqual(persistence.loadItems().map(\.type), [.text])
    }

    func testPersistenceIsEffectivelyDisabledWithoutDirectory() throws {
        let defaults = try makeIsolatedDefaults()
        let persistence = PersistenceManager(userDefaults: defaults.userDefaults)

        persistence.isPersistenceEnabled = true

        XCTAssertFalse(persistence.isPersistenceEnabled)
    }

    func testStorageDirectoryUsesDedicatedDropoverSubdirectory() throws {
        let defaults = try makeIsolatedDefaults()
        let persistence = PersistenceManager(userDefaults: defaults.userDefaults)
        let selectedDirectory = URL(fileURLWithPath: "/tmp/UserSelectedFolder", isDirectory: true)

        XCTAssertEqual(
            persistence.storageDirectoryURL(for: selectedDirectory).path,
            "/tmp/UserSelectedFolder/Dropover"
        )
    }

    func testFileDuplicateDetectionUsesResolvedPathNotBookmarkBytes() throws {
        let fileURL = try makeTemporaryFile()
        let first = DropItem(type: .file, name: fileURL.lastPathComponent, fileBookmark: try makeBookmark(for: fileURL))
        let second = DropItem(type: .file, name: fileURL.lastPathComponent, fileBookmark: try makeBookmark(for: fileURL))

        XCTAssertTrue(second.isDuplicate(of: first))
    }

    func testImageFileDuplicateDetectionUsesImageContentAcrossDifferentPaths() throws {
        let firstURL = try makeTemporaryImageFile(contents: Data("same image".utf8))
        let secondURL = try makeTemporaryImageFile(contents: Data("same image".utf8))
        let first = DropItem(
            type: .file,
            name: firstURL.lastPathComponent,
            fileBookmark: try makeBookmark(for: firstURL),
            thumbnailData: try Data(contentsOf: firstURL)
        )
        let second = DropItem(
            type: .file,
            name: secondURL.lastPathComponent,
            fileBookmark: try makeBookmark(for: secondURL),
            thumbnailData: try Data(contentsOf: secondURL)
        )

        XCTAssertTrue(second.isDuplicate(of: first))
    }

    func testImageDataAndImageFileDuplicateDetectionUsesImageContent() throws {
        let data = Data("same image".utf8)
        let fileURL = try makeTemporaryImageFile(contents: data)
        let imageItem = DropItem(type: .image, name: "Image", imageData: data)
        let fileItem = DropItem(
            type: .file,
            name: fileURL.lastPathComponent,
            fileBookmark: try makeBookmark(for: fileURL),
            thumbnailData: data
        )

        XCTAssertTrue(fileItem.isDuplicate(of: imageItem))
    }

    func testBatchDragPayloadExportsFilesImagesAndTextAsFileURLs() throws {
        let fileURL = try makeTemporaryFile()
        let fileItem = DropItem(type: .file, name: fileURL.lastPathComponent, fileBookmark: try makeBookmark(for: fileURL))
        let imageItem = DropItem(type: .image, name: "Image", imageData: Data("image".utf8))
        let textItem = DropItem(type: .text, name: "Text", textContent: "hello")

        let payload = [fileItem, imageItem, textItem].batchDragPayload()

        XCTAssertEqual(payload.fileURLs.count, 3)
        XCTAssertEqual(payload.draggingItems.count, 3)
        XCTAssertTrue(payload.fileURLs.contains { $0.pathExtension == "png" })
        XCTAssertTrue(payload.fileURLs.contains { $0.pathExtension == "txt" })
    }

    func testAppStateRestoresLastSelectedGroup() throws {
        let defaults = try makeIsolatedDefaults()
        let persistence = PersistenceManager(userDefaults: defaults.userDefaults)
        let first = ItemGroup(name: "组 1")
        let second = ItemGroup(name: "组 2")

        persistence.save(items: [], groups: [first, second], selectedGroupID: second.id)

        let appState = AppState(persistence: persistence)
        XCTAssertEqual(appState.currentGroupName, "组 2")
    }

    func testAppStateFallsBackWhenSelectedGroupNoLongerExists() throws {
        let defaults = try makeIsolatedDefaults()
        let persistence = PersistenceManager(userDefaults: defaults.userDefaults)
        let first = ItemGroup(name: "默认保底")

        persistence.save(items: [], groups: [first], selectedGroupID: UUID())

        let appState = AppState(persistence: persistence)
        XCTAssertEqual(appState.currentGroupName, "默认保底")
    }

    private func makeIsolatedDefaults() throws -> (suiteName: String, userDefaults: UserDefaults) {
        let suiteName = "DropoverTests.\(UUID().uuidString)"
        let userDefaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        userDefaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock {
            userDefaults.removePersistentDomain(forName: suiteName)
        }
        return (suiteName, userDefaults)
    }

    private func makeTemporaryFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DropoverTests-\(UUID().uuidString)")
            .appendingPathExtension("txt")
        try "temporary".write(to: url, atomically: true, encoding: .utf8)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: url)
        }
        return url
    }

    private func makeTemporaryImageFile(contents data: Data) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DropoverTests-\(UUID().uuidString)")
            .appendingPathExtension("png")
        try data.write(to: url)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: url)
        }
        return url
    }

    private func makeTemporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DropoverTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: url)
        }
        return url
    }

    private func makeBookmark(for url: URL) throws -> Data {
        try url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
    }
}
