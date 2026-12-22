import AppIntents

struct SetSleepIntent: SetValueIntent {
    static var title: LocalizedStringResource { "잠자기 방지 설정" }
    static var allowedExecutionTargets: IntentExecutionTargets { .main }
    static var supportedModes: IntentModes { .background }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "잠자기 방지") var value: Bool
    init() {}
    init(_ enabled: Bool) { value = enabled }

    @MainActor
    func perform() async throws -> some IntentResult {
        try await apply()
        return .result()
    }

    @MainActor private func apply() async throws {
        #if WIDGET_EXTENSION
        throw SleepError.needsMain
        #else
        try await PowerController.shared.change(to: value)
        #endif
    }
}
