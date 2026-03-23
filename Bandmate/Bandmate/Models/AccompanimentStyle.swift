import Foundation

enum AccompanimentStyle: String, CaseIterable, Identifiable {
    case ambient
    case rock
    case funk
    case jazz
    case reggae
    case pop

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .ambient:
            "Ambient"
        case .rock:
            "Rock"
        case .funk:
            "Funk"
        case .jazz:
            "Jazz"
        case .reggae:
            "Reggae"
        case .pop:
            "Pop"
        }
    }

    var bassRootBias: Int {
        switch self {
        case .ambient:
            0
        case .rock:
            0
        case .funk:
            7
        case .jazz:
            5
        case .reggae:
            0
        case .pop:
            0
        }
    }
}
