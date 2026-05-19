import SwiftUI
import UniformTypeIdentifiers
import AVFoundation
import AppKit

enum DropItemType: String, Codable {
    case image
    case file
    case text
}

struct DropItem: Identifiable, Codable {
    let id: UUID
    let type: DropItemType
    let name: String
    let textContent: String?
    let fileBookmark: Data?
    let imageData: Data?
    let thumbnailData: Data?

    init(id: UUID = UUID(), type: DropItemType, name: String, textContent: String? = nil, fileBookmark: Data? = nil, imageData: Data? = nil, thumbnailData: Data? = nil) {
        self.id = id
        self.type = type
        self.name = name
        self.textContent = textContent
        self.fileBookmark = fileBookmark
        self.imageData = imageData
        self.thumbnailData = thumbnailData
    }

    var nsImage: NSImage? {
        guard type == .image, let data = imageData else { return nil }
        return NSImage(data: data)
    }

    var fileURL: URL? {
        guard type == .file, let data = fileBookmark else { return nil }
        var isStale = false
        return try? URL(resolvingBookmarkData: data, options: .withoutUI, bookmarkDataIsStale: &isStale)
    }

    var normalizedFilePath: String? {
        guard type == .file, let url = fileURL else { return nil }
        return url.standardizedFileURL.resolvingSymlinksInPath().path
    }

    var imageFingerprintData: Data? {
        switch type {
        case .image:
            return imageData
        case .file:
            guard isImageFile, let url = fileURL else { return nil }
            return (try? Data(contentsOf: url)) ?? thumbnailData
        case .text:
            return nil
        }
    }

    var isValidForPersistence: Bool {
        switch type {
        case .image, .text:
            return true
        case .file:
            guard let url = fileURL else { return false }
            return FileManager.default.fileExists(atPath: url.path)
        }
    }

    var thumbnail: NSImage {
        if let data = thumbnailData, let img = NSImage(data: data) {
            return img
        }
        switch type {
        case .image:
            if let img = nsImage {
                let size = img.size
                let maxDim: CGFloat = 48
                let scale = min(maxDim / size.width, maxDim / size.height)
                if scale < 1.0 {
                    let newSize = NSSize(width: size.width * scale, height: size.height * scale)
                    return img.resized(to: newSize) ?? img
                }
                return img
            }
            return NSImage(systemSymbolName: "photo", accessibilityDescription: nil) ?? NSImage()
        case .file:
            if let url = fileURL {
                return NSWorkspace.shared.icon(forFile: url.path)
            }
            return NSImage(systemSymbolName: "doc", accessibilityDescription: nil) ?? NSImage()
        case .text:
            return NSImage(systemSymbolName: "doc.text", accessibilityDescription: nil) ?? NSImage()
        }
    }

    var isVideo: Bool {
        guard type == .file, let url = fileURL else { return false }
        let videoTypes: [UTType] = [.mpeg4Movie, .movie, .video, .quickTimeMovie, .avi]
        let ext = url.pathExtension.lowercased()
        let videoExtensions = ["mov", "mp4", "m4v", "avi", "mkv", "webm", "flv", "wmv", "3gp"]
        if videoExtensions.contains(ext) { return true }
        if let utType = UTType(filenameExtension: ext) {
            return videoTypes.contains(where: { utType.conforms(to: $0) })
        }
        return false
    }

    var isImageFile: Bool {
        guard type == .file, let url = fileURL else { return false }
        let imageExtensions = ["png", "jpg", "jpeg", "gif", "heic", "heif", "webp", "tiff", "bmp"]
        let ext = url.pathExtension.lowercased()
        if imageExtensions.contains(ext) { return true }
        if let utType = UTType(filenameExtension: ext) {
            return utType.conforms(to: .image)
        }
        return false
    }

    static func generateVideoThumbnail(from url: URL) -> Data? {
        let asset = AVAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 400, height: 400)
        let time = CMTime(seconds: 0, preferredTimescale: 600)
        do {
            let cgImage = try generator.copyCGImage(at: time, actualTime: nil)
            let nsImage = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
            return nsImage.tiffRepresentation
        } catch {
            return nil
        }
    }

    func exportFileURL() -> URL? {
        switch type {
        case .file:
            return fileURL
        case .image:
            guard let data = imageData else { return nil }
            let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("dropover_drag", isDirectory: true)
            try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
            let fileURL = tmpDir.appendingPathComponent("\(id.uuidString).png")
            try? data.write(to: fileURL)
            return fileURL
        case .text:
            guard let text = textContent else { return nil }
            let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("dropover_drag", isDirectory: true)
            try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
            let fileURL = tmpDir.appendingPathComponent("\(id.uuidString).txt")
            try? text.write(to: fileURL, atomically: true, encoding: .utf8)
            return fileURL
        }
    }

    func itemProvider() -> NSItemProvider {
        if let url = exportFileURL() {
            return NSItemProvider(contentsOf: url) ?? NSItemProvider(object: url as NSURL)
        }
        return NSItemProvider()
    }

    func isDuplicate(of existing: DropItem) -> Bool {
        switch (type, existing.type) {
        case (.image, .image):
            return imageData == existing.imageData
        case (.file, .file):
            if let newPath = normalizedFilePath, let existingPath = existing.normalizedFilePath {
                if newPath == existingPath { return true }
            }
            if let newImageData = imageFingerprintData,
               let existingImageData = existing.imageFingerprintData {
                return newImageData == existingImageData
            }
            if let newBM = fileBookmark, let existingBM = existing.fileBookmark {
                return newBM == existingBM
            }
            return name == existing.name
        case (.image, .file), (.file, .image):
            guard let newImageData = imageFingerprintData,
                  let existingImageData = existing.imageFingerprintData else { return false }
            return newImageData == existingImageData
        case (.text, .text):
            return textContent == existing.textContent
        default:
            return false
        }
    }
}

extension Array where Element == DropItem {
    func validForPersistence() -> [DropItem] {
        filter(\.isValidForPersistence)
    }
}

struct BatchDragPayload {
    let fileURLs: [URL]
    let draggingItems: [NSDraggingItem]

    var isEmpty: Bool { fileURLs.isEmpty || draggingItems.isEmpty }
}

extension Array where Element == DropItem {
    func batchDragPayload() -> BatchDragPayload {
        let fileURLs = compactMap { $0.exportFileURL() }
        let draggingItems = fileURLs.map { url -> NSDraggingItem in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            let icon = NSWorkspace.shared.icon(forFile: url.path)
            item.setDraggingFrame(NSRect(x: 0, y: 0, width: 44, height: 44), contents: icon)
            return item
        }
        return BatchDragPayload(fileURLs: fileURLs, draggingItems: draggingItems)
    }
}

extension NSImage {
    func resized(to newSize: NSSize) -> NSImage? {
        let newImage = NSImage(size: newSize)
        newImage.lockFocus()
        draw(in: NSRect(origin: .zero, size: newSize),
             from: NSRect(origin: .zero, size: size),
             operation: .copy, fraction: 1.0)
        newImage.unlockFocus()
        return newImage
    }
}
