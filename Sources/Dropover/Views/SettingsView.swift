import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var isEnabled: Bool
    @State private var savePath: String
    @State private var showFolderPicker = false
    @State private var selectedTheme: ThemeMode

    init(appState: AppState) {
        self.appState = appState
        _isEnabled = State(initialValue: appState.persistence.isPersistenceEnabled)
        _savePath = State(initialValue: appState.persistence.persistenceURL?.path ?? "")
        _selectedTheme = State(initialValue: appState.persistence.themeMode)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            VStack(spacing: 12) {
                settingsSection(
                    icon: "paintpalette.fill",
                    title: "外观"
                ) {
                    themeSegmentedControl
                }

                settingsSection(
                    icon: "externaldrive.fill",
                    title: "文件保存"
                ) {
                    fileSaveSwitch
                }

                if isEnabled {
                    saveLocationSection
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }

            footer
        }
        .padding(22)
        .frame(width: 460)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.settingsPanelBackground)
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.settingsStroke, lineWidth: 1)
                }
        }
        .onAppear { refreshState() }
        .fileImporter(
            isPresented: $showFolderPicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                let accessibleURL = url.startAccessingSecurityScopedResource() ? url : url
                let storageURL = appState.persistence.storageDirectoryURL(for: accessibleURL)
                try? FileManager.default.createDirectory(at: storageURL, withIntermediateDirectories: true)
                appState.persistence.persistenceURL = storageURL
                appState.persistence.isPersistenceEnabled = true
                savePath = storageURL.path
                withAnimation(.easeInOut(duration: 0.18)) {
                    isEnabled = true
                }
                appState.save()
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text("设置")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(.settingsPrimaryText)
            Spacer()

            Button(action: closeSettings) {
                circleIcon("xmark")
            }
            .buttonStyle(.plain)
            .help("关闭设置")
        }
    }

    private var themeSegmentedControl: some View {
        HStack(spacing: 0) {
            themeSegmentButton(.light, icon: "sun.max", title: "浅色")
            themeSegmentButton(.dark, icon: "moon", title: "深色")
            themeSegmentButton(.system, icon: "display", title: "跟随系统")
        }
        .padding(3)
        .frame(width: 244, height: 36)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.segmentedBackground)
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.settingsStroke, lineWidth: 1)
                }
        }
        .onChange(of: selectedTheme) { _, newValue in
            appState.themeMode = newValue
        }
    }

    private func themeSegmentButton(_ mode: ThemeMode, icon: String, title: String) -> some View {
        let isSelected = selectedTheme == mode

        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedTheme = mode
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundColor(isSelected ? .white : .settingsSecondaryText)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Color.accentColor : Color.clear)
                    .shadow(color: isSelected ? Color.accentColor.opacity(0.22) : .clear, radius: 6, x: 0, y: 2)
            }
        }
        .buttonStyle(.plain)
    }

    private var fileSaveSwitch: some View {
        Button {
            if isEnabled {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isEnabled = false
                }
                appState.persistence.isPersistenceEnabled = false
            } else if appState.persistence.persistenceURL == nil {
                showFolderPicker = true
            } else {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isEnabled = true
                }
                appState.persistence.isPersistenceEnabled = true
                appState.save()
            }
        } label: {
            ZStack(alignment: isEnabled ? .trailing : .leading) {
                Capsule()
                    .fill(isEnabled ? Color.accentColor : Color.switchOffBackground)
                    .frame(width: 46, height: 26)
                Circle()
                    .fill(Color.white)
                    .frame(width: 22, height: 22)
                    .shadow(color: .black.opacity(0.18), radius: 2, x: 0, y: 1)
                    .padding(2)
            }
        }
        .buttonStyle(.plain)
        .help(isEnabled ? "关闭持久保存" : "开启持久保存")
    }

    private func settingsSection<Accessory: View>(
        icon: String,
        title: String,
        @ViewBuilder accessory: () -> Accessory
    ) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.buttonCircle.opacity(0.9))
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.buttonIcon)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.settingsPrimaryText)
            }

            Spacer(minLength: 16)

            accessory()
        }
        .padding(14)
        .background(sectionBackground)
    }

    private var saveLocationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.accentColor)
                Text("保存位置")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.settingsPrimaryText)
                Spacer()
                Button {
                    showFolderPicker = true
                } label: {
                    Text("选择…")
                }
                .buttonStyle(SettingsTonalButtonStyle(size: .small))
            }

            Text(savePath.isEmpty ? "未设置保存文件夹" : savePath)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(.settingsSecondaryText)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.settingsFieldBackground)
                }

            if !savePath.isEmpty {
                Text("暂存数据会写入此目录下的 dropover_items.json。")
                    .font(.system(size: 10))
                    .foregroundColor(Color.settingsSecondaryText.opacity(0.9))
            }
        }
        .padding(14)
        .background(sectionBackground)
    }

    private var footer: some View {
        HStack {
            Text("更改会自动保存")
                .font(.system(size: 11))
                .foregroundColor(.settingsSecondaryText)
            Spacer()
            Button {
                closeSettings()
            } label: {
                Text("完成")
            }
            .buttonStyle(SettingsTonalButtonStyle(size: .regular))
        }
        .padding(.top, 2)
    }

    private var sectionBackground: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(Color.settingsSectionBackground)
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.settingsStroke, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.05), radius: 14, x: 0, y: 8)
    }

    private func circleIcon(_ systemName: String) -> some View {
        Circle()
            .fill(Color.buttonCircle)
            .frame(width: 32, height: 32)
            .overlay {
                Image(systemName: systemName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.buttonIcon)
            }
    }

    private func refreshState() {
        isEnabled = appState.persistence.isPersistenceEnabled
        savePath = appState.persistence.persistenceURL?.path ?? ""
        selectedTheme = appState.persistence.themeMode
    }

    private func closeSettings() {
        dismiss()
    }
}

private struct SettingsTonalButtonStyle: ButtonStyle {
    enum Size {
        case small
        case regular

        var horizontalPadding: CGFloat {
            switch self {
            case .small: return 12
            case .regular: return 16
            }
        }

        var height: CGFloat {
            switch self {
            case .small: return 26
            case .regular: return 30
            }
        }

        var fontSize: CGFloat {
            switch self {
            case .small: return 12
            case .regular: return 13
            }
        }
    }

    let size: Size

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: size.fontSize, weight: .semibold))
            .foregroundColor(.buttonIcon)
            .lineLimit(1)
            .padding(.horizontal, size.horizontalPadding)
            .frame(height: size.height)
            .background {
                Capsule()
                    .fill(Color.buttonCircle.opacity(configuration.isPressed ? 0.72 : 1))
            }
            .contentShape(Capsule())
    }
}
