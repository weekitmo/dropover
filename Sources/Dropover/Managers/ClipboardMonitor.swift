import AppKit
import SwiftUI

final class ClipboardMonitor {
    private var localMonitor: Any?

    func startMonitoring(in window: NSWindow, appState: AppState) {
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak window] event in
            guard let window = window, window.isKeyWindow else { return event }

            // Cmd+V paste
            if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "v" {
                self.pasteFromClipboard(appState: appState)
                return nil
            }
            return event
        }
    }

    func stopMonitoring() {
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            localMonitor = nil
        }
    }

    private func pasteFromClipboard(appState: AppState) {
        let pasteboard = NSPasteboard.general

        // Try image first
        if let image = NSImage(pasteboard: pasteboard),
           let tiffData = image.tiffRepresentation,
           let bitmap = NSBitmapImageRep(data: tiffData),
           let pngData = bitmap.representation(using: .png, properties: [:]) {
            let fileURL = temporaryPasteDirectory()
                .appendingPathComponent("Screenshot-\(Self.timestamp()).png")
            try? pngData.write(to: fileURL)
            let bookmark = try? fileURL.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
            let item = DropItem(
                type: .file,
                name: fileURL.lastPathComponent,
                fileBookmark: bookmark,
                thumbnailData: pngData
            )
            appState.addItems([item])
            return
        }

        // Try file URLs
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL], !urls.isEmpty {
            let items = urls.map { url -> DropItem in
                let bookmark = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
                return DropItem(type: .file, name: url.lastPathComponent, fileBookmark: bookmark)
            }
            appState.addItems(items)
            return
        }

        // Try text
        if let text = pasteboard.string(forType: .string) {
            let preview = String(text.prefix(50)).replacingOccurrences(of: "\n", with: " ")
            let item = DropItem(type: .text, name: preview, textContent: text)
            appState.addItems([item])
        }
    }

    private func temporaryPasteDirectory() -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("dropover_paste", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter.string(from: Date())
    }
}
