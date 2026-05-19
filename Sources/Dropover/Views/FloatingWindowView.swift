import SwiftUI
import UniformTypeIdentifiers

struct FloatingWindowView: View {
    @EnvironmentObject var appState: AppState
    @State private var currentIndex: Int = 0
    @State private var isDropTargeted = false
    @State private var dragOutSessionId: UUID?
    @State private var showRenamePopover = false
    @State private var showMorePopover = false
    @State private var renameText = ""

    private let frontCardSize = CGSize(width: 170, height: 280)
    private let stackRotation: Double = 6.0
    private let stackOffsetX: CGFloat = 22
    private let topSideControlsWidth: CGFloat = 58
    private let popoverTextColor = Color(nsColor: NSColor(
        red: 102/255,
        green: 102/255,
        blue: 102/255,
        alpha: 1
    ))

    var body: some View {
        VStack(spacing: 0) {
            // Top buttons
            topButtons
                .padding(16)

            // Content area
            if appState.items.isEmpty {
                emptyState
                    .padding(.horizontal, 16)
            } else {
                cardStackArea
                    .padding(.horizontal, 16)
            }

            Spacer(minLength: 0)

            // Bottom action bar
            if !appState.items.isEmpty {
                bottomBar
                    .padding(16)
            } else {
                bottomBarEmpty
                    .padding(16)
            }
        }
        .frame(width: 340, height: 450)
        .background(Color.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .onDrop(
            of: [.fileURL, .image, .plainText, .utf8PlainText],
            isTargeted: $isDropTargeted
        ) { providers, _ in
            // Ignore self-drag (dragging item out and dropping back)
            guard dragOutSessionId == nil else { return false }
            handleDrop(providers: providers)
            return true
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            appState.save()
        }
        .onChange(of: appState.items.count) { oldCount, newCount in
            if newCount > 0 {
                currentIndex = newCount - 1
            }
        }
        .onChange(of: showRenamePopover) { _, newValue in
            if newValue { presentRenameAlert() }
        }
    }

    // MARK: - Top Buttons

    private var topButtons: some View {
        HStack(spacing: 0) {
            Group {
                if !appState.items.isEmpty {
                    Button(action: closeOrDelete) {
                        circleIcon("xmark")
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: 32, height: 32)
                }
            }
            .frame(width: topSideControlsWidth, alignment: .leading)

            // Native drag handle (disabled when locked, but always present to avoid layout shift)
            windowGrabber

            HStack(spacing: 6) {
                // Lock toggle
                Button(action: {
                    appState.isLocked.toggle()
                }) {
                    Image(systemName: appState.isLocked ? "lock.fill" : "lock.open")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(appState.isLocked ? .accentColor : .buttonIcon)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help(appState.isLocked ? "解锁窗口" : "锁定窗口")

                Button {
                    showMorePopover.toggle()
                } label: {
                    circleIcon("ellipsis")
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .background {
                    InstantPopoverAnchor(isPresented: $showMorePopover) {
                        morePopover
                    }
                }
            }
            .frame(width: topSideControlsWidth, alignment: .trailing)
        }
    }

    private var morePopover: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !appState.items.isEmpty {
                popoverButton("删除当前", systemImage: "trash") {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        removeCurrentItem()
                    }
                }
                popoverButton("清空当前组", systemImage: "xmark.bin") {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        currentIndex = 0
                        appState.clearCurrentGroup()
                    }
                }
                Divider()
            }

            if appState.groups.count > 1 {
                Text("切换分组")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(popoverTextColor)
                    .padding(.horizontal, 8)
                    .padding(.top, 4)

                ForEach(Array(appState.groups.enumerated()), id: \.element.id) { index, group in
                    popoverButton(group.name, systemImage: index == appState.currentGroupIndex ? "checkmark.circle.fill" : "circle") {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            currentIndex = 0
                            appState.switchToGroup(index)
                        }
                    }
                }
                Divider()
            }

            Text("分组管理")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(popoverTextColor)
                .padding(.horizontal, 8)
                .padding(.top, 4)

            popoverButton("重命名当前分组", systemImage: "pencil") {
                renameText = appState.currentGroupName
                showRenamePopover = true
            }
            popoverButton("新建分组", systemImage: "plus") {
                withAnimation(.easeInOut(duration: 0.25)) {
                    currentIndex = 0
                    appState.createNewGroup()
                }
            }
            if appState.groups.count > 1 {
                popoverButton("删除当前分组", systemImage: "minus.circle") {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        currentIndex = 0
                        appState.deleteCurrentGroup()
                    }
                }
            }

            Divider()

            popoverButton("设置...", systemImage: "gearshape") {
                openSettings()
            }
            popoverButton("退出 Dropover", systemImage: "power") {
                appState.save()
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(8)
        .frame(width: 210)
    }

    private func popoverButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                showMorePopover = false
            }

            DispatchQueue.main.async {
                action()
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 16)
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Spacer()
            }
            .foregroundColor(popoverTextColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private struct InstantPopoverAnchor<PopoverContent: View>: NSViewRepresentable {
        @Binding var isPresented: Bool
        @ViewBuilder var content: () -> PopoverContent

        func makeCoordinator() -> Coordinator {
            Coordinator(isPresented: $isPresented, content: content)
        }

        func makeNSView(context: Context) -> NSView {
            let view = NSView(frame: .zero)
            context.coordinator.hostView = view
            return view
        }

        func updateNSView(_ nsView: NSView, context: Context) {
            context.coordinator.content = content
            context.coordinator.update(isPresented: isPresented)
        }

        final class Coordinator: NSObject, NSPopoverDelegate {
            @Binding private var isPresented: Bool
            var content: () -> PopoverContent
            weak var hostView: NSView?

            private var popover: NSPopover?

            init(isPresented: Binding<Bool>, content: @escaping () -> PopoverContent) {
                _isPresented = isPresented
                self.content = content
            }

            func update(isPresented: Bool) {
                if isPresented {
                    showPopover()
                } else {
                    closePopover()
                }
            }

            private func showPopover() {
                guard popover == nil, let hostView else { return }

                let popover = NSPopover()
                popover.animates = false
                popover.behavior = .transient
                popover.contentViewController = NSHostingController(rootView: content())
                popover.delegate = self
                popover.show(relativeTo: hostView.bounds, of: hostView, preferredEdge: .maxY)
                self.popover = popover
            }

            private func closePopover() {
                popover?.close()
                popover = nil
            }

            func popoverDidClose(_ notification: Notification) {
                popover = nil
                if isPresented {
                    isPresented = false
                }
            }
        }
    }

    private func circleIcon(_ systemName: String, iconSize: CGFloat = 12, iconOpacity: Double = 1) -> some View {
        Circle()
            .fill(Color.buttonCircle)
            .frame(width: 32, height: 32)
            .overlay {
                Image(systemName: systemName)
                    .font(.system(size: iconSize, weight: .bold))
                    .foregroundColor(.buttonIcon)
                    .opacity(iconOpacity)
            }
    }

    private var windowGrabber: some View {
        ZStack {
            DragHandle(isEnabled: !appState.isLocked)
                .frame(maxWidth: .infinity, minHeight: 32, maxHeight: 32)

            Capsule()
                .fill(Color.secondaryText.opacity(appState.isLocked ? 0.18 : 0.42))
                .frame(width: 56, height: 5)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, minHeight: 32, maxHeight: 32)
        .contentShape(Rectangle())
        .help(appState.isLocked ? "窗口已锁定" : "拖动窗口")
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 20) {
            Spacer().frame(height: 20)

            // Pigeon placeholder
            ZStack {
                Image(systemName: "bird.fill")
                    .font(.system(size: 60))
                    .foregroundColor(Color.emptyIcon)
            }
            .frame(width: 120, height: 100)

            Text("拖拽文件到这里")
                .font(.system(size: 16))
                .foregroundColor(Color.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var bottomBarEmpty: some View {
        HStack {
            Text("全部清除")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.primaryText)
            Spacer()
            HStack(spacing: 6) {
                circleIcon("chevron.left", iconSize: 11, iconOpacity: 0.25)
                Text("0 文件")
                    .font(.system(size: 14))
                    .foregroundColor(Color.secondaryText)
                circleIcon("chevron.right", iconSize: 11, iconOpacity: 0.25)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(Color.bottomBarBg)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Card Stack

    private var cardStackArea: some View {
        ZStack {
            // Left-behind card
            if let leftItem = leftBehindItem {
                behindCardView(for: leftItem, rotation: -stackRotation, offsetX: -stackOffsetX)
            }

            // Right-behind card
            if let rightItem = rightBehindItem {
                behindCardView(for: rightItem, rotation: stackRotation, offsetX: stackOffsetX)
            }

            // Front card
            frontCardView
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var leftBehindItem: DropItem? {
        guard appState.items.count > 1 else { return nil }
        if currentIndex > 0 { return appState.items[currentIndex - 1] }
        return appState.items.last
    }

    private var rightBehindItem: DropItem? {
        guard appState.items.count > 2 else { return nil }
        if currentIndex < appState.items.count - 1 { return appState.items[currentIndex + 1] }
        return appState.items.first
    }

    private func behindCardView(for item: DropItem, rotation: Double, offsetX: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(.white)
            .frame(width: frontCardSize.width, height: frontCardSize.height)
            .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 4)
            .overlay {
                behindCardContent(for: item)
            }
            .rotationEffect(.degrees(rotation))
            .offset(x: offsetX, y: abs(offsetX) * 0.15)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func behindCardContent(for item: DropItem) -> some View {
        switch item.type {
        case .image:
            if let nsImage = item.nsImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: frontCardSize.width, height: frontCardSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Color.gray.opacity(0.1)
            }
        case .file:
            if (item.isImageFile || item.isVideo), let thumbData = item.thumbnailData, let thumbImage = NSImage(data: thumbData) {
                Image(nsImage: thumbImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: frontCardSize.width, height: frontCardSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                VStack(spacing: 8) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: item.fileURL?.path ?? ""))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 48, height: 36)
                    Text(item.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.primaryText)
                        .lineLimit(2)
                        .padding(.horizontal, 12)
                }
            }
        case .text:
            Text(item.textContent ?? "")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.primaryText)
                .lineLimit(6)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private var frontCardView: some View {
        let item = appState.items[currentIndex]

        return RoundedRectangle(cornerRadius: 8)
            .fill(.white)
            .frame(width: frontCardSize.width, height: frontCardSize.height)
            .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 6)
            .overlay {
                frontCardContent(for: item)
            }
            .onDrag {
                startDragOutSession()
                return item.itemProvider()
            }
            .contextMenu {
                Button("删除当前") {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        removeCurrentItem()
                    }
                }
            }
    }

    @ViewBuilder
    private func frontCardContent(for item: DropItem) -> some View {
        switch item.type {
        case .image:
            if let nsImage = item.nsImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: frontCardSize.width, height: frontCardSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "photo")
                        .font(.system(size: 40))
                        .foregroundColor(Color.secondaryText)
                    Text(item.name)
                        .font(.system(size: 11))
                        .foregroundColor(Color.secondaryText)
                }
            }
        case .file:
            if (item.isImageFile || item.isVideo), let thumbData = item.thumbnailData, let thumbImage = NSImage(data: thumbData) {
                Image(nsImage: thumbImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: frontCardSize.width, height: frontCardSize.height)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(alignment: .bottomLeading) {
                        HStack(spacing: 4) {
                            Image(systemName: "play.rectangle.fill")
                                .font(.system(size: 10))
                            Text(item.name)
                                .font(.system(size: 10))
                                .lineLimit(1)
                        }
                        .foregroundColor(.white)
                        .padding(6)
                        .background(Color.black.opacity(0.5))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .padding(6)
                    }
            } else {
                VStack(spacing: 10) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: item.fileURL?.path ?? ""))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 80, height: 60)
                    Text(item.name)
                        .font(.system(size: 11))
                        .foregroundColor(Color.secondaryText)
                        .lineLimit(3)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
            }
        case .text:
            VStack(spacing: 8) {
                Image(systemName: "doc.text")
                    .font(.system(size: 36))
                    .foregroundColor(Color.secondaryText)
                Text(item.textContent ?? "")
                    .font(.system(size: 10))
                    .foregroundColor(Color.secondaryText)
                    .lineLimit(10)
                    .padding(.horizontal, 12)
            }
        }
    }

    // MARK: - Bottom Bar

    private var itemTypeLabel: String {
        guard !appState.items.isEmpty else { return "文件" }
        switch appState.items[currentIndex].type {
        case .image: return "张图片"
        case .file:  return "个文件"
        case .text:  return "段文本"
        }
    }

    private var bottomBar: some View {
        HStack {
            Button(action: {
                withAnimation(.easeInOut(duration: 0.25)) {
                    currentIndex = 0
                    appState.clearCurrentGroup()
                }
            }) {
                Text("全部清除")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.accentColor)
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 6) {
                Button(action: {
                    guard currentIndex > 0 else { return }
                    previousItem()
                }) {
                    circleIcon("chevron.left", iconSize: 11, iconOpacity: currentIndex > 0 ? 1 : 0.25)
                }
                .buttonStyle(.plain)

                ZStack {
                    Text("\(currentIndex + 1)/\(appState.items.count) \(itemTypeLabel)")
                        .font(.system(size: 14))
                        .foregroundColor(Color.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 4)

                    Color.clear
                        .contentShape(Rectangle())
                        BatchDragSource(
                            items: appState.items,
                            onDragStarted: startDragOutSession,
                            onDragEnded: endDragOutSession
                        )
                }
                .help("拖动这里可批量拖出当前组全部内容")

                Button(action: {
                    guard currentIndex < appState.items.count - 1 else { return }
                    nextItem()
                }) {
                    circleIcon("chevron.right", iconSize: 11, iconOpacity: currentIndex < appState.items.count - 1 ? 1 : 0.25)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(Color.bottomBarBg)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Actions

    private func closeOrDelete() {
        withAnimation(.easeInOut(duration: 0.25)) {
            removeCurrentItem()
        }
    }

    private func removeCurrentItem() {
        let removed = appState.items[currentIndex]
        appState.removeItem(removed)
        if currentIndex >= appState.items.count {
            currentIndex = max(0, appState.items.count - 1)
        }
    }

    private func previousItem() {
        guard currentIndex > 0 else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            currentIndex -= 1
        }
    }

    private func nextItem() {
        guard currentIndex < appState.items.count - 1 else { return }
        withAnimation(.easeInOut(duration: 0.25)) {
            currentIndex += 1
        }
    }

    private func startDragOutSession() {
        let sessionId = UUID()
        dragOutSessionId = sessionId
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if dragOutSessionId == sessionId {
                dragOutSessionId = nil
            }
        }
    }

    private func endDragOutSession() {
        DispatchQueue.main.async {
            dragOutSessionId = nil
        }
    }

    // MARK: - Settings

    private func presentRenameAlert() {
        let alert = NSAlert()
        alert.messageText = "重命名分组"
        alert.informativeText = "为「\(appState.currentGroupName)」输入新名称"

        let textField = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        textField.stringValue = renameText
        textField.placeholderString = "分组名称"
        alert.accessoryView = textField

        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")

        alert.window.initialFirstResponder = textField
        if let parentWindow = NSApp.keyWindow {
            positionChildWindow(alert.window, relativeTo: parentWindow)
        }

        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            let newName = textField.stringValue
            if !newName.trimmingCharacters(in: .whitespaces).isEmpty {
                appState.renameCurrentGroup(to: newName)
            }
        }
        showRenamePopover = false
    }

    private func positionChildWindow(_ childWindow: NSWindow, relativeTo parentWindow: NSWindow) {
        let parentFrame = parentWindow.frame
        let childFrame = childWindow.frame
        let origin = NSPoint(
            x: parentFrame.midX - childFrame.width / 2,
            y: parentFrame.midY - childFrame.height / 2
        )
        childWindow.setFrameOrigin(clampedWindowOrigin(origin, size: childFrame.size))
    }

    private func openSettings() {
        let settingsView = SettingsView(appState: appState)
        let hostingController = NSHostingController(rootView: settingsView)
        let window = SettingsWindow(contentViewController: hostingController)
        window.styleMask = [.borderless, .fullSizeContentView]
        window.title = "Dropover 设置"
        window.level = .floating
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = true
        window.titlebarAppearsTransparent = true
        positionSettingsWindow(window)
        window.makeKeyAndOrderFront(nil)
    }

    private func positionSettingsWindow(_ settingsWindow: NSWindow) {
        guard let parentWindow = NSApp.keyWindow else {
            settingsWindow.center()
            return
        }

        settingsWindow.layoutIfNeeded()
        let parentFrame = parentWindow.frame
        let settingsFrame = settingsWindow.frame
        let origin = NSPoint(
            x: parentFrame.midX - settingsFrame.width / 2,
            y: parentFrame.midY - settingsFrame.height / 2
        )
        settingsWindow.setFrameOrigin(clampedWindowOrigin(origin, size: settingsFrame.size))
    }

    private func clampedWindowOrigin(_ origin: NSPoint, size: NSSize) -> NSPoint {
        guard let screen = NSScreen.screens.first(where: { $0.visibleFrame.contains(origin) }) ?? NSScreen.main else {
            return origin
        }

        let frame = screen.visibleFrame
        return NSPoint(
            x: min(max(origin.x, frame.minX), frame.maxX - size.width),
            y: min(max(origin.y, frame.minY), frame.maxY - size.height)
        )
    }

    // MARK: - Drop Handling

    private func handleDrop(providers: [NSItemProvider]) {
        var newItems: [DropItem] = []
        let group = DispatchGroup()

        for provider in providers {
            // Prefer file URLs over image data. Apps like Finder/VS Code often
            // expose image files as both public.file-url and public.image; if
            // image wins, dragging a Dropover-created screenshot out and back
            // becomes a new in-memory image instead of the same file reference.
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { urlData, _ in
                    let url: URL? = {
                        if let data = urlData as? Data {
                            return URL(dataRepresentation: data, relativeTo: nil)
                        }
                        if let nsurl = urlData as? NSURL {
                            return nsurl as URL
                        }
                        if let url = urlData as? URL {
                            return url
                        }
                        return nil
                    }()
                    if let url = url {
                        let bookmark = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
                        let thumbData: Data? = {
                            if let type = UTType(filenameExtension: url.pathExtension),
                               type.conforms(to: .image) {
                                return try? Data(contentsOf: url)
                            }
                            let videoExtensions = ["mov", "mp4", "m4v", "avi", "mkv", "webm", "flv", "wmv", "3gp"]
                            guard videoExtensions.contains(url.pathExtension.lowercased()) else { return nil }
                            return DropItem.generateVideoThumbnail(from: url)
                        }()
                        newItems.append(DropItem(type: .file, name: url.lastPathComponent, fileBookmark: bookmark, thumbnailData: thumbData))
                    }
                    group.leave()
                }
                continue
            }

            if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                group.enter()
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    if let data = data {
                        newItems.append(DropItem(type: .image, name: "Image", imageData: data))
                    }
                    group.leave()
                }
                continue
            }

            if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.plainText.identifier, options: nil) { text, _ in
                    if let text = text as? String {
                        let preview = String(text.prefix(50)).replacingOccurrences(of: "\n", with: " ")
                        newItems.append(DropItem(type: .text, name: preview, textContent: text))
                    }
                    group.leave()
                }
            }
        }

        group.notify(queue: .main) {
            let filtered = newItems.filter { newItem in
                !appState.items.contains { newItem.isDuplicate(of: $0) }
            }
            if !filtered.isEmpty {
                appState.addItems(filtered)
            }
        }
    }
}

private final class SettingsWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
