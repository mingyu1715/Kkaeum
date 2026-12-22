import Foundation
import IOKit

enum PowerState {
    static let widgetKind = "local.kkaeum.SleepSwitch.desktop"
    static let controlKind = "local.kkaeum.SleepSwitch.control"

    // The IORegistry flag also tracks changes made outside this app. Never
    // represent a missing or unreadable property as "off".
    static func read() -> Bool? {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, "SleepDisabled" as CFString,
                                              kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool
    }

    static func label(_ state: Bool?) -> String {
        switch state {
        case true: return "켜짐"
        case false: return "꺼짐"
        default: return "확인 필요"
        }
    }
}

enum SleepError: LocalizedError {
    case unreadable, busy, cancelled, install, connection, writeFailed, needsMain, missingHelper

    var errorDescription: String? {
        switch self {
        case .unreadable: return "Mac의 잠자기 설정을 읽지 못했어요. 다시 확인해 주세요."
        case .busy: return "변경 중이에요. 잠시 후 다시 시도해 주세요."
        case .cancelled: return "인증을 취소했어요."
        case .install: return "도우미 설정을 마치지 못했어요. 관리자 권한을 확인해 주세요."
        case .connection: return "도우미에 연결할 수 없어요. 메뉴 막대의 깨움에서 도우미를 다시 설치해 주세요."
        case .writeFailed: return "변경한 설정을 확인하지 못했어요. 현재 상태를 다시 확인해 주세요."
        case .needsMain: return "메뉴 막대에서 깨움을 열어 주세요."
        case .missingHelper: return "먼저 메뉴 막대의 깨움에서 전용 도우미를 설치해 주세요."
        }
    }
}
