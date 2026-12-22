import AppIntents
import SwiftUI
import WidgetKit

@main
struct KkaeumWidgets: WidgetBundle {
    var body: some Widget {
        DesktopWidget()
        SleepControl()
    }
}

struct SleepControl: ControlWidget {
    struct Provider: ControlValueProvider {
        var previewValue: Bool { true }

        func currentValue() async throws -> Bool {
            guard let enabled = PowerState.read() else { throw SleepError.unreadable }
            return enabled
        }
    }

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: PowerState.controlKind, provider: Provider()) { enabled in
            ControlWidgetToggle("잠자기 방지", isOn: enabled, action: SetSleepIntent()) { value in
                Label(value ? "켜짐" : "꺼짐", systemImage: value ? "cup.and.saucer.fill" : "cup.and.saucer")
            }
            .tint(.mint)
        }
        .displayName("잠자기 방지")
        .description("Mac의 자동 잠자기를 막거나 다시 허용합니다.")
    }
}
