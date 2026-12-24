import SwiftUI
import ServiceManagement

// A live NSPopover already supplies its own material. Keep labels and icons
// above an opaque fill in the same SwiftUI hierarchy, without a second glass layer.
private struct PanelAction<S: Shape>: ButtonStyle {
    let shape: S
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let dark = scheme == .dark
        let ink: Color = dark ? .white : Color(white: 0.10)
        let base = dark ? (configuration.isPressed ? 0.20 : 0.29)
                        : (configuration.isPressed ? 0.82 : 0.94)
        return configuration.label
            .foregroundStyle(ink)
            .fixedSize()
            .background {
                ZStack {
                    shape.fill(ink.opacity(contrast == .increased ? 0.65 : 0.19))
                    shape.fill(LinearGradient(colors: [Color(white: base + 0.025), Color(white: base - 0.025)],
                                              startPoint: .top, endPoint: .bottom))
                        .padding(contrast == .increased ? 1.5 : 0.75)
                }
            }
            .contentShape(shape)
            .opacity(enabled ? 1 : 0.5)
    }
}

// The popover and the settings window always use the same control and source of truth.
struct SleepSwitch: View {
    @ObservedObject var model: PowerController
    @ObservedObject var saver: ScreenSaver
    var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var on: Bool { model.enabled == true }
    private var subtitle: String {
        if model.enabled == nil { return "상태를 확인할 수 없어요" }
        if !on { return "자동 잠자기 허용" }
        return saver.displayHeld ? "Mac과 화면이 깨어 있어요" : "Mac이 깨어 있어요"
    }

    var body: some View {
        HStack(spacing: expanded ? 14 : 11) {
            StateEmblem(state: model.enabled, diameter: expanded ? 60 : 48)
            VStack(alignment: .leading, spacing: 4) {
                Text("잠자기 방지")
                    .font(.system(size: expanded ? 19 : 16, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: expanded ? 13 : 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            ZStack {
                Toggle("잠자기 방지", isOn: Binding(
                    get: { on },
                    set: { target in Task { try? await model.change(to: target) } }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.large)
                .disabled(model.busy || model.enabled == nil || !model.installed)
                .opacity(model.busy ? 0 : 1)
                .accessibilityValue(PowerState.label(model.enabled))
                .help(on ? "자동 잠자기 허용" : "자동 잠자기 방지")
                if model.busy { ProgressView().controlSize(.small) }
            }
        }
        .padding(.horizontal, expanded ? 17 : 13)
        .padding(.vertical, expanded ? 16 : 14)
        .background { Sky(enabled: on) }
        .clipShape(RoundedRectangle(cornerRadius: expanded ? 20 : 17, style: .continuous))
        .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: model.enabled)
    }
}

struct Panel: View {
    @ObservedObject var model: PowerController
    var openPreferences: () -> Void
    @ObservedObject private var saver = ScreenSaver.shared

    private var issue: String? {
        model.warning ?? saver.linkWarning ?? (saver.linked ? saver.warning : nil)
            ?? (model.installed ? nil : "설정에서 전용 도우미를 설치해 주세요.")
    }

    var body: some View {
        VStack(spacing: 0) {
            SleepSwitch(model: model, saver: saver)

            if let issue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 7)
            }
            Color.clear.frame(height: 11)
            HStack(spacing: 9) {
                Label(saver.linked ? "화면 연동 켜짐" : "화면 연동 꺼짐",
                      systemImage: saver.linked ? "link" : "link.badge.plus")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
                Spacer(minLength: 3)
                Button(action: openPreferences) {
                    HStack(spacing: 6) {
                        Image(systemName: "gearshape").accessibilityHidden(true)
                        Text("설정")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14).frame(height: 32)
                }
                .buttonStyle(PanelAction(shape: Capsule()))
                .keyboardShortcut(",", modifiers: .command)
                .accessibilityLabel("설정")
                .help("깨움 설정 (⌘,)")
                Button { NSApp.terminate(nil) } label: {
                    Image(systemName: "power").font(.system(size: 14, weight: .semibold))
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(PanelAction(shape: Circle()))
                .disabled(model.busy)
                .keyboardShortcut("q", modifiers: .command)
                .help("깨움 종료 (⌘Q)").accessibilityLabel("깨움 종료")
            }
        }
        .padding(12)
        .frame(width: 340)
    }
}

@MainActor final class SettingsState: ObservableObject {
    @Published var login = SMAppService.mainApp.status
    @Published var changing = false
    @Published var removing = false
    @Published var guideVisible = false
    @Published var failure: String?

    func setLogin(_ enabled: Bool) {
        guard !changing else { return }
        changing = true
        failure = nil
        Task {
            defer { login = SMAppService.mainApp.status; changing = false }
            do {
                if enabled {
                    if SMAppService.mainApp.status == .requiresApproval {
                        SMAppService.openSystemSettingsLoginItems()
                    } else {
                        try SMAppService.mainApp.register()
                    }
                } else {
                    try await SMAppService.mainApp.unregister()
                }
            } catch {
                failure = "로그인 항목을 변경하지 못했어요. 시스템 설정에서 확인해 주세요."
            }
        }
    }
}

private struct PreferenceLabel: View {
    let symbol: String
    let color: Color
    let title: String
    let detail: String?

    init(_ title: String, symbol: String, color: Color, detail: String? = nil) {
        self.title = title
        self.symbol = symbol
        self.color = color
        self.detail = detail
    }

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 7))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13, weight: .medium))
                if let detail {
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }.padding(.vertical, 2)
    }
}

struct PreferencesView: View {
    @ObservedObject var model: PowerController
    @StateObject private var prefs = SettingsState()
    @ObservedObject private var saver = ScreenSaver.shared
    private var needsApproval: Bool { prefs.login == .requiresApproval }

    var body: some View {
        VStack(spacing: 0) {
            SleepSwitch(model: model, saver: saver, expanded: true)
                .padding(.horizontal, 20).padding(.top, 17)
            Form {
                Section("디스플레이") {
                    Toggle(isOn: Binding(
                        get: { saver.linked }, set: { value in
                            model.refresh()
                            saver.setLinked(value, sleepDisabled: model.enabled)
                        }
                    )) {
                        PreferenceLabel("잠자기 방지와 화면 연동", symbol: "display", color: .teal,
                            detail: "방지 중에는 화면을 켜 두고, 해제하면 화면 보호기를 켭니다.")
                    }
                    .disabled(model.busy)
                    .accessibilityLabel("잠자기 방지와 화면 연동")
                    screenSaverRow
                    if let message = saver.linkWarning ?? saver.warning { warning(message) }
                }
                Section {
                    Toggle(isOn: Binding(
                        get: { prefs.login == .enabled }, set: { prefs.setLogin($0) }
                    )) {
                        PreferenceLabel("로그인 시 깨움 실행", symbol: "power", color: .blue)
                    }
                    .disabled(prefs.changing)
                    .accessibilityLabel("로그인 시 깨움 실행")
                    if needsApproval || prefs.failure != nil {
                        HStack {
                            warning(prefs.failure ?? "시스템 설정에서 승인이 필요합니다.")
                            Spacer()
                            Button("로그인 항목 열기") { SMAppService.openSystemSettingsLoginItems() }
                        }
                    }
                    helperRow
                    if let message = model.warning { warning(message) }
                } header: {
                    Text("일반")
                } footer: {
                    Text(saver.linked
                         ? "깨움을 종료하면 잠자기 설정은 그대로 유지되고 화면은 원래 설정에 따라 꺼집니다."
                         : "깨움을 종료해도 Mac의 잠자기 설정은 유지됩니다.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .formStyle(.grouped)
            .toggleStyle(.switch)
            .scrollBounceBehavior(.basedOnSize)
            footer
        }
        .frame(width: 488, height: 528)
        .task { await loadState() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            saver.refresh()
            prefs.login = SMAppService.mainApp.status
        }
        .alert("전용 도우미를 삭제할까요?", isPresented: $prefs.removing) {
            Button("취소", role: .cancel) {}
            Button("삭제", role: .destructive) { Task { await model.configure(install: false) } }
        } message: {
            Text("현재 잠자기 설정이 유지됩니다. 다시 설치하기 전까지 깨움에서 설정을 바꿀 수 없습니다.")
        }
    }

    @ViewBuilder private var screenSaverRow: some View {
        if saver.linked || saver.managed {
            LabeledContent {
                Text(saver.enabled ? saver.detail : "꺼짐")
                    .foregroundStyle(.secondary).font(.callout)
            } label: {
                PreferenceLabel("화면 보호기", symbol: "photo.on.rectangle", color: .indigo,
                                detail: saver.managed ? "관리자가 설정함" : "화면 연동을 끄면 직접 설정할 수 있어요.")
            }
        } else {
            Toggle(isOn: Binding(get: { saver.enabled }, set: { saver.setEnabled($0) })) {
                PreferenceLabel("화면 보호기 자동 시작", symbol: "photo.on.rectangle", color: .indigo,
                                detail: saver.detail)
            }
            .accessibilityLabel("화면 보호기 자동 시작")
        }
    }

    private var helperRow: some View {
        HStack(spacing: 9) {
            PreferenceLabel("전용 도우미", symbol: "lock.shield.fill", color: .gray)
            Spacer()
            if model.busy {
                ProgressView().controlSize(.small)
            } else if model.helperReady {
                Label("연결됨", systemImage: "checkmark.circle.fill")
                    .labelStyle(.titleAndIcon).font(.callout)
                    .foregroundStyle(.secondary).symbolRenderingMode(.multicolor)
            } else {
                Button(model.installed ? "다시 설치…" : "설치…") {
                    Task { await model.configure(install: true) }
                }.controlSize(.small)
            }
            if model.installed {
                Menu {
                    Button("도우미 삭제…", role: .destructive) { prefs.removing = true }
                } label: { Image(systemName: "ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden)
                .fixedSize().disabled(model.busy).help("도우미 관리").accessibilityLabel("도우미 관리")
            }
        }
    }

    private var footer: some View {
        HStack {
            Button { prefs.guideVisible = true } label: {
                HStack(spacing: 7) {
                    Image(systemName: "square.grid.2x2").accessibilityHidden(true)
                    Text("위젯 추가 방법")
                }
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 14).frame(height: 32)
            }
            .buttonStyle(PanelAction(shape: Capsule()))
            .popover(isPresented: $prefs.guideVisible, arrowEdge: .bottom) { WidgetGuide() }
            Spacer()
            Button {
                model.refresh(force: true)
                Task { await loadState() }
            } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 14, weight: .medium))
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(PanelAction(shape: Circle()))
            .keyboardShortcut("r", modifiers: .command)
            .disabled(model.busy).accessibilityLabel("새로 고침").help("새로 고침 (⌘R)")
        }
        .padding(.horizontal, 20).padding(.top, 6).padding(.bottom, 16)
    }

    private func loadState() async {
        saver.refresh()
        prefs.login = SMAppService.mainApp.status
        await model.checkConnection()
    }

    private func warning(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.circle.fill")
            .font(.callout).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct WidgetGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("위젯 추가 방법").font(.title3.weight(.semibold))
            PreferenceLabel("제어 센터", symbol: "switch.2", color: .indigo,
                            detail: "제어 항목 편집에서 ‘깨움’을 검색하고 잠자기 방지를 원하는 위치에 끌어다 놓으세요.")
            Divider()
            PreferenceLabel("바탕화면", symbol: "macwindow", color: .teal,
                            detail: "바탕화면의 빈 곳을 우클릭한 뒤 위젯 편집에서 ‘깨움’을 찾아 원하는 크기를 선택하세요.")
        }.padding(20).frame(width: 314)
    }
}
