import SwiftUI
import ServiceManagement

struct Panel: View {
    @ObservedObject var model: PowerController
    var openPreferences: () -> Void
    private var enabled: Bool { model.enabled == true }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Text("깨움")
                    .font(.system(size: 14, weight: .semibold))
                Spacer()
                Button(action: openPreferences) {
                    Image(systemName: "gearshape").frame(width: 23, height: 23)
                }.help("설정").accessibilityLabel("설정").keyboardShortcut(",", modifiers: .command)
                Button { NSApp.terminate(nil) } label: {
                    Image(systemName: "power").frame(width: 23, height: 23)
                }.help("깨움 종료").accessibilityLabel("깨움 종료")
                    .disabled(model.busy).keyboardShortcut("q", modifiers: .command)
            }
            .foregroundStyle(.secondary).buttonStyle(.plain)

            HStack(spacing: 12) {
                StateMark(enabled: enabled)
                    .frame(width: 27, height: 27)
                    .frame(width: 46, height: 46)
                    .background { Sky(enabled: enabled) }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text("잠자기 방지").font(.system(size: 15, weight: .semibold))
                    Text(model.enabled == nil ? "상태 확인 필요" : (enabled ? "Mac이 깨어 있어요" : "자동 잠자기 허용"))
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 6)
                if model.busy {
                    ProgressView().controlSize(.small)
                } else {
                    Toggle("잠자기 방지", isOn: Binding(get: { enabled }, set: { desired in
                        Task { try? await model.change(to: desired) }
                    }))
                    .toggleStyle(.switch).labelsHidden()
                    .controlSize(.large)
                    .tint(Color(red: 0.02, green: 0.65, blue: 0.52))
                    .disabled(model.enabled == nil || !model.installed)
                }
            }.padding(.bottom, 4)
            if let message = model.warning ?? (model.installed ? nil : "설정에서 전용 도우미를 설치해 주세요.") {
                Divider()
                HStack {
                    Text(message).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("설정", action: openPreferences).controlSize(.small)
                }
            }
        }.padding(.horizontal, 18).padding(.vertical, 14).frame(width: 296)
    }
}

@MainActor final class SettingsState: ObservableObject {
    @Published var login = SMAppService.mainApp.status
    @Published var changing = false
    @Published var removing = false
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

struct PreferencesView: View {
    @ObservedObject var model: PowerController
    @StateObject private var prefs = SettingsState()
    @StateObject private var saver = ScreenSaver()
    private var needsApproval: Bool { prefs.login == .requiresApproval }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    badge("power", .blue)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("로그인 시 깨움 실행")
                        Text("잠자기 설정을 유지하고 메뉴 막대에 표시합니다.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("로그인 시 깨움 실행", isOn: Binding(
                        get: { prefs.login == .enabled }, set: { prefs.setLogin($0) }
                    )).labelsHidden().toggleStyle(.switch).disabled(prefs.changing)
                }
                HStack(spacing: 12) {
                    badge("photo.on.rectangle.angled", .orange)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("화면 보호기 자동 시작")
                        Text(saver.detail).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("화면 보호기 자동 시작", isOn: Binding(
                        get: { saver.enabled }, set: { saver.setEnabled($0) }
                    )).labelsHidden().toggleStyle(.switch).disabled(saver.managed)
                }
                if let message = saver.warning {
                    Text(message).font(.callout).foregroundStyle(.orange)
                }
                if needsApproval || prefs.failure != nil {
                    HStack {
                        Text(prefs.failure ?? "시스템 설정에서 승인이 필요합니다.")
                            .font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        Button("로그인 항목 열기") { SMAppService.openSystemSettingsLoginItems() }
                    }
                }
            }
            Section("위젯 추가") {
                row("switch.2", .indigo, "제어 센터", "제어 항목 편집 → 깨움 → 잠자기 방지")
                row("macwindow", .teal, "바탕화면", "빈 곳 우클릭 → 위젯 편집 → 깨움")
            }
            Section("잠자기 방지") {
                HStack(spacing: 12) {
                    badge("lock.shield.fill", .gray)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("전용 도우미")
                        HStack(spacing: 5) {
                            Circle().fill(model.helperReady ? Color.green : Color.secondary)
                                .frame(width: 7, height: 7)
                            Text(model.busy ? "변경 중" : (model.helperReady ? "사용 가능" :
                                 (model.installed ? "연결 확인 필요" : "설치 필요")))
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if !model.helperReady {
                        Button(model.installed ? "다시 설치" : "설치") { Task { await model.configure(install: true) } }
                            .disabled(model.busy)
                    }
                    if model.installed {
                        Button("삭제…") { prefs.removing = true }.disabled(model.busy)
                    }
                }
                if let message = model.warning {
                    Text(message).font(.callout).foregroundStyle(.orange)
                }
            }
            HStack {
                Text("앱을 종료해도 잠자기 설정은 유지됩니다.\n화면 꺼짐 시간은 바뀌지 않습니다.")
                    .foregroundStyle(.secondary).font(.callout).lineSpacing(3)
                Spacer()
                Button {
                    saver.refresh()
                    model.refresh(force: true)
                    Task { await model.checkConnection() }
                } label: { Label("새로 고침", systemImage: "arrow.clockwise") }
                .disabled(model.busy).controlSize(.small)
            }.listRowBackground(Color.clear)
        }
        .formStyle(.grouped)
        .frame(width: 452, height: 494)
        .task {
            saver.refresh()
            prefs.login = SMAppService.mainApp.status
            await model.checkConnection()
        }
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

    private func badge(_ symbol: String, _ color: Color) -> some View {
        Image(systemName: symbol).font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white).frame(width: 28, height: 28)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 8))
            .accessibilityHidden(true)
    }

    private func row(_ symbol: String, _ color: Color, _ title: String, _ path: String) -> some View {
        HStack(spacing: 12) {
            badge(symbol, color)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                Text(path).font(.callout).foregroundStyle(.secondary)
            }
        }.padding(.vertical, 1)
    }
}
