import AppKit
import SwiftUI

struct BatchDragSource: NSViewRepresentable {
    let items: [DropItem]
    let onDragStarted: () -> Void
    let onDragEnded: () -> Void

    func makeNSView(context: Context) -> BatchDragSourceView {
        let view = BatchDragSourceView()
        view.items = items
        view.onDragStarted = onDragStarted
        view.onDragEnded = onDragEnded
        return view
    }

    func updateNSView(_ nsView: BatchDragSourceView, context: Context) {
        nsView.items = items
        nsView.onDragStarted = onDragStarted
        nsView.onDragEnded = onDragEnded
    }
}

final class BatchDragSourceView: NSView, NSDraggingSource {
    var items: [DropItem] = []
    var onDragStarted: () -> Void = {}
    var onDragEnded: () -> Void = {}
    private var mouseDownEvent: NSEvent?

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        mouseDownEvent = event
    }

    override func mouseDragged(with event: NSEvent) {
        guard let mouseDownEvent else { return }
        let payload = items.batchDragPayload()
        guard !payload.isEmpty else {
            super.mouseDragged(with: event)
            return
        }

        self.mouseDownEvent = nil
        onDragStarted()
        beginDraggingSession(with: payload.draggingItems, event: mouseDownEvent, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        mouseDownEvent = nil
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        onDragEnded()
    }
}
