import AppKit
import SwiftUI

final class DropoverWindowController {
    private var window: DropoverWindow?
    private let clipboardMonitor = ClipboardMonitor()
    private var lockObserver: NSObjectProtocol?
    private var moveObserver: NSObjectProtocol?

    deinit {
        if let lockObserver {
            NotificationCenter.default.removeObserver(lockObserver)
        }
        if let moveObserver {
            NotificationCenter.default.removeObserver(moveObserver)
        }
    }

    func show(appState: AppState) {
        if let existing = window {
            existing.makeKeyAndOrderFront(nil)
            existing.orderFrontRegardless()
            return
        }

        let contentView = FloatingWindowView()
            .environmentObject(appState)

        let hostingController = NSHostingController(rootView: contentView)

        let window = DropoverWindow(contentViewController: hostingController)
        self.window = window
        window.applyLockState(isLocked: appState.isLocked)
        window.restoreFrame(from: appState.persistence.windowFrame)

        lockObserver = NotificationCenter.default.addObserver(
            forName: AppState.lockStateChangedNotification,
            object: appState,
            queue: .main
        ) { [weak window] notification in
            guard let isLocked = notification.userInfo?[AppState.lockStateUserInfoKey] as? Bool else { return }
            window?.applyLockState(isLocked: isLocked)
        }

        moveObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: window,
            queue: .main
        ) { [weak appState, weak window] _ in
            guard let window else { return }
            appState?.persistence.windowFrame = window.frame
        }

        clipboardMonitor.startMonitoring(in: window, appState: appState)

        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    func hide() {
        clipboardMonitor.stopMonitoring()
        window?.orderOut(nil)
    }

    func toggle(appState: AppState) {
        if let window = window, window.isVisible {
            hide()
            appState.isWindowVisible = false
        } else {
            show(appState: appState)
            appState.isWindowVisible = true
        }
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    var windowFrame: NSRect? {
        window?.frame
    }
}

final class DropoverWindow: NSWindow {
    convenience init(contentViewController: NSViewController) {
        let initialRect = NSRect(x: 0, y: 0, width: 340, height: 450)
        self.init(
            contentRect: initialRect,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        self.contentViewController = contentViewController
        self.level = .floating
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.isMovable = true
        self.isMovableByWindowBackground = false
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        self.titlebarAppearsTransparent = true
        self.isReleasedWhenClosed = false

        centerWindow()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func restoreFrame(from savedFrame: NSRect?) {
        guard let savedFrame, let screen = bestScreen(for: savedFrame) else {
            centerWindow()
            return
        }

        let visibleFrame = screen.visibleFrame
        let x = min(max(savedFrame.origin.x, visibleFrame.minX), visibleFrame.maxX - savedFrame.width)
        let y = min(max(savedFrame.origin.y, visibleFrame.minY), visibleFrame.maxY - savedFrame.height)
        setFrameOrigin(NSPoint(x: x, y: y))
    }

    func applyLockState(isLocked: Bool) {
        // Locked means genuinely immovable at AppKit level. This keeps the
        // user's global NSWindowShouldDragOnGesture preference from bypassing
        // Dropover's lock button.
        isMovable = !isLocked

        // Do not turn on full-background dragging here: the whole SwiftUI root
        // view is also the drop zone, and the front card owns drag-out. Leaving
        // background dragging off preserves existing file drop/drag behavior;
        // the explicit DragHandle still uses NSWindow.performDrag when unlocked.
        isMovableByWindowBackground = false

        level = isLocked ? .floating : .normal
        collectionBehavior = isLocked
            ? [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            : [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    private func centerWindow() {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let windowFrame = self.frame
        let x = screenFrame.midX - windowFrame.width / 2
        let y = screenFrame.midY - windowFrame.height / 2
        self.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func bestScreen(for frame: NSRect) -> NSScreen? {
        NSScreen.screens.first { $0.visibleFrame.intersects(frame) } ?? NSScreen.main
    }
}
