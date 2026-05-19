import SwiftUI
import AppKit

/// Native drag handle that uses performDrag for smooth window movement.
/// When disabled, mouse events pass through without dragging.
struct DragHandle: NSViewRepresentable {
    let isEnabled: Bool

    init(isEnabled: Bool = true) {
        self.isEnabled = isEnabled
    }

    func makeNSView(context: Context) -> DragHandleView {
        let view = DragHandleView()
        view.isEnabled = isEnabled
        return view
    }

    func updateNSView(_ nsView: DragHandleView, context: Context) {
        nsView.isEnabled = isEnabled
    }
}

final class DragHandleView: NSView {
    private var trackingArea: NSTrackingArea?

    var isEnabled: Bool = true {
        didSet {
            window?.invalidateCursorRects(for: self)
            updatePointer()
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()

        if let trackingArea {
            removeTrackingArea(trackingArea)
        }

        let trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingArea)
        self.trackingArea = trackingArea

        updatePointer()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else {
            super.mouseDown(with: event)
            return
        }
        NSCursor.closedHand.set()
        window?.performDrag(with: event)
        updatePointer()
    }

    override func mouseEntered(with event: NSEvent) {
        updatePointer()
    }

    override func mouseExited(with event: NSEvent) {
        NSCursor.arrow.set()
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: isEnabled ? .openHand : .arrow)
    }

    private func updatePointer() {
        guard let window, bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) else { return }
        (isEnabled ? NSCursor.openHand : NSCursor.arrow).set()
    }
}
