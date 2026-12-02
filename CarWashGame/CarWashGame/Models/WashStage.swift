import Foundation
import SwiftUI

public enum WashStage: Int, CaseIterable, Codable, Identifiable, Sendable {
    case preRinse = 0
    case snowFoam = 1
    case handScrub = 2
    case powerRinse = 3
    case drySqueegee = 4
    case waxPolish = 5

    public var id: Int { rawValue }

    public var icon: String {
        switch self {
        case .preRinse: return "drop.fill"
        case .snowFoam: return "cloud.snow.fill"
        case .handScrub: return "hands.sparkles.fill"
        case .powerRinse: return "humidity.fill"
        case .drySqueegee: return "windshield.front.and.wiper"
        case .waxPolish: return "sparkles"
        }
    }

    public var emojiBadge: String {
        switch self {
        case .preRinse: return "💧"
        case .snowFoam: return "🫧"
        case .handScrub: return "🧽"
        case .powerRinse: return "🚿"
        case .drySqueegee: return "🪟"
        case .waxPolish: return "✨"
        }
    }

    public var accentColor: Color {
        switch self {
        case .preRinse: return Color(red: 0.22, green: 0.72, blue: 0.98)
        case .snowFoam: return Color(red: 0.45, green: 0.90, blue: 0.95)
        case .handScrub: return Color(red: 1.00, green: 0.74, blue: 0.22)
        case .powerRinse: return Color(red: 0.14, green: 0.84, blue: 0.76)
        case .drySqueegee: return Color(red: 0.56, green: 0.80, blue: 1.00)
        case .waxPolish: return Color(red: 0.98, green: 0.82, blue: 0.24)
        }
    }

    public var titleKey: L10nKey {
        switch self {
        case .preRinse: return .stagePreRinse
        case .snowFoam: return .stageSnowFoam
        case .handScrub: return .stageHandScrub
        case .powerRinse: return .stagePowerRinse
        case .drySqueegee: return .stageDrySqueegee
        case .waxPolish: return .stageWaxPolish
        }
    }

    public var goalKey: L10nKey {
        switch self {
        case .preRinse: return .goalPreRinse
        case .snowFoam: return .goalSnowFoam
        case .handScrub: return .goalHandScrub
        case .powerRinse: return .goalPowerRinse
        case .drySqueegee: return .goalDrySqueegee
        case .waxPolish: return .goalWaxPolish
        }
    }

    public var toolType: WashToolType {
        switch self {
        case .preRinse, .powerRinse: return .nozzle
        case .snowFoam: return .foamCannon
        case .handScrub: return .scrubMitt
        case .drySqueegee: return .dryingTowel
        case .waxPolish: return .waxPolisher
        }
    }

    /// 握っている間ずっと噴射する道具か（false は表面をこすって動かす道具）
    public var isSpray: Bool {
        switch self {
        case .preRinse, .snowFoam, .powerRinse: return true
        case .handScrub, .drySqueegee, .waxPolish: return false
        }
    }

    /// Cleanliness threshold (0...1) at which this manual stage triggers CLEAR & advances smoothly.
    public var clearThreshold: Double {
        switch self {
        case .preRinse: return 0.93
        case .snowFoam: return 0.91
        case .handScrub: return 0.92
        case .powerRinse: return 0.93
        case .drySqueegee: return 0.92
        case .waxPolish: return 0.92
        }
    }
}

public enum WashToolType: String, CaseIterable, Codable, Identifiable, Sendable {
    case nozzle
    case foamCannon
    case scrubMitt
    case dryingTowel
    case waxPolisher

    public var id: String { rawValue }
    public static let maxLevel = 5

    public var icon: String {
        switch self {
        case .nozzle: return "humidity.fill"
        case .foamCannon: return "cloud.snow.fill"
        case .scrubMitt: return "hands.sparkles.fill"
        case .dryingTowel: return "windshield.front.and.wiper"
        case .waxPolisher: return "sparkles"
        }
    }

    public var nameKey: L10nKey {
        switch self {
        case .nozzle: return .toolNozzle
        case .foamCannon: return .toolFoam
        case .scrubMitt: return .toolMitt
        case .dryingTowel: return .toolTowel
        case .waxPolisher: return .toolWax
        }
    }

    public var descKey: L10nKey {
        switch self {
        case .nozzle: return .toolNozzleDesc
        case .foamCannon: return .toolFoamDesc
        case .scrubMitt: return .toolMittDesc
        case .dryingTowel: return .toolTowelDesc
        case .waxPolisher: return .toolWaxDesc
        }
    }

    public var accentColor: Color {
        switch self {
        case .nozzle: return Color(red: 0.20, green: 0.78, blue: 0.98)
        case .foamCannon: return Color(red: 0.50, green: 0.92, blue: 0.96)
        case .scrubMitt: return Color(red: 1.00, green: 0.72, blue: 0.22)
        case .dryingTowel: return Color(red: 0.55, green: 0.80, blue: 1.00)
        case .waxPolisher: return Color(red: 0.98, green: 0.82, blue: 0.24)
        }
    }

    public static func upgradeCost(currentLevel: Int) -> Int? {
        switch currentLevel {
        case 1: return 6_000
        case 2: return 14_000
        case 3: return 38_000
        case 4: return 95_000
        default: return nil
        }
    }

    /// Lv.n へ上げるのに必要な店舗ランク（Lv.2 は最初から可、以降は店の格が要る）
    public static func requiredBay(forLevel level: Int) -> Int {
        max(1, min(BayTier.maxLevel, level - 1))
    }

    /// 車体表面での洗浄半径（メートル）
    public func brushRadiusMeters(level: Int) -> Float {
        let t = Float(max(1, min(Self.maxLevel, level)) - 1)
        switch self {
        case .nozzle: return 0.30 + t * 0.040
        case .foamCannon: return 0.40 + t * 0.050
        case .scrubMitt: return 0.28 + t * 0.036
        case .dryingTowel: return 0.32 + t * 0.040
        case .waxPolisher: return 0.30 + t * 0.036
        }
    }

    /// 洗浄の強さ（1 = 1秒あたりの落ち具合の基準）
    public static func brushPower(for level: Int) -> Float {
        let clamped = max(1, min(maxLevel, level))
        return 0.85 + Float(clamped - 1) * 0.18
    }
}
