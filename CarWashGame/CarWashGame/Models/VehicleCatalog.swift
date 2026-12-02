import Foundation

public struct VehicleDefinition: Identifiable, Sendable, Equatable {
    public let id: String
    public let modelFileName: String
    public let minBayLevel: Int
    /// この人気に届かないうちは、店の前を素通りする
    public let minPopularity: Int
    public let isFutureIAPVehicle: Bool
    /// この店にしか現れない車（nil = どの店にも来る）
    public var exclusiveShop: Int? {
        switch id {
        case "07_garbage_truck": return 1
        case "09_pickup_4x4": return 2
        case "06_police_patrol": return 3
        case "10_vintage_car": return 4
        default: return nil
        }
    }
    public let baseRewardYen: Int
    public let cameraDistance: Float
    public let cameraTargetY: Float
    public let bayScale: Float

    public let name: String
    public let customerEmoji: String
    public let customerLine: String
    /// 来店しうる車体カラー（先頭が標準色）
    public let colors: [PaintColor]

    /// 外から届く外装の割合（testEveryVehicleCanBeFullyWashedFromOutside の実測）。奥まった面は進捗に数えない
    public var reachableShare: Double {
        switch id {
        case "07_garbage_truck": return 0.95
        case "10_vintage_car": return 0.98
        default: return 1
        }
    }

    /// 軽を1とした大きさ。大型車ほど一度に洗える幅と目標時間を広げる
    public var sizeFactor: Float { max(1, cameraDistance / 5.2) }

    public func color(for id: String) -> PaintColor {
        colors.first(where: { $0.id == id }) ?? colors[0]
    }
}

public enum BayTier: Int, CaseIterable, Identifiable, Sendable {
    case streetCorner = 1
    case coveredStall = 2
    case neonWashBay = 3
    case flagshipStudio = 4

    public var id: Int { rawValue }
    public static let maxLevel = 4

    public var nameKey: L10nKey {
        switch self {
        case .streetCorner: return .bayLevel1Name
        case .coveredStall: return .bayLevel2Name
        case .neonWashBay: return .bayLevel3Name
        case .flagshipStudio: return .bayLevel4Name
        }
    }

    public var descKey: L10nKey {
        switch self {
        case .streetCorner: return .bayLevel1Desc
        case .coveredStall: return .bayLevel2Desc
        case .neonWashBay: return .bayLevel3Desc
        case .flagshipStudio: return .bayLevel4Desc
        }
    }

    /// 次のランクへ上げるための条件（お金だけでは上がらない）
    public var upgradeRequirement: BayRequirement? {
        switch self {
        case .streetCorner: return BayRequirement(cost: 24_000, cars: 12, popularity: 18, colors: 4)
        case .coveredStall: return BayRequirement(cost: 88_000, cars: 36, popularity: 45, colors: 12)
        case .neonWashBay: return BayRequirement(cost: 260_000, cars: 80, popularity: 72, colors: 24)
        case .flagshipStudio: return nil
        }
    }

    public var rewardMultiplier: Double {
        switch self {
        case .streetCorner: return 1.0
        case .coveredStall: return 1.15
        case .neonWashBay: return 1.35
        case .flagshipStudio: return 1.60
        }
    }
}

public enum VehicleCatalog {
    /// 洗車対象となる外装ボディ・ガラス・タイヤ等の材質名（車内パーツは対象外）
    public static let washableMaterials: Set<String> = [
        "body_paint",
        "secondary_paint",
        "accent_paint",
        "trim_matte",
        "glass",
        "chrome",
        "metal_dark",
        "tire_rubber",
        "rim_alloy",
        "headlight_lens",
        "taillight_red",
        "taillight_amber",
        "siren_blue",
        "plate_yellow",
        "plate_white",
        "cargo_wood",
    ]

    public static let glassMaterialName = "glass"

    public static let allVehicles: [VehicleDefinition] = [
        VehicleDefinition(
            id: "01_kei_suv", modelFileName: "01_kei_suv",
            minBayLevel: 1, minPopularity: 0, isFutureIAPVehicle: false, baseRewardYen: 1200,
            cameraDistance: 5.2, cameraTargetY: 0.78, bayScale: 1.0,
            name: "軽クロスオーバー SUV",
            customerEmoji: "🧢",
            customerLine: "キャンプ帰りで泥だらけ！外装だけサクッとお願い！",
            colors: [
                PaintColor("std", "ターコイズ", nil, .common, chip: "#33B8AB"),
                PaintColor("white", "パールホワイト", "#F4F6FA", .common),
                PaintColor("beige", "ミルクベージュ", "#E3D3B4", .common),
                PaintColor("sky", "スカイブルー", "#4FB4F0", .common),
                PaintColor("matcha", "抹茶グリーン", "#6E9B4B", .common),
                PaintColor("yellow", "レモンイエロー", "#F6C915", .rare),
                PaintColor("pink", "サクラピンク", "#FF7FAA", .rare),
                PaintColor("gold", "シャンパンゴールド", "#C9A24B", .legend),
            ]
        ),
        VehicleDefinition(
            id: "02_kei_van", modelFileName: "02_kei_van",
            minBayLevel: 1, minPopularity: 0, isFutureIAPVehicle: false, baseRewardYen: 1450,
            cameraDistance: 5.3, cameraTargetY: 0.90, bayScale: 1.0,
            name: "宅配軽バン",
            customerEmoji: "📦",
            customerLine: "午後の配達前にボディをピカピカにしたいんだ！",
            colors: [
                PaintColor("std", "配達グリーン", nil, .common, chip: "#1A755C"),
                PaintColor("white", "パールホワイト", "#F4F6FA", .common),
                PaintColor("silver", "シルバー", "#A9B2BC", .common),
                PaintColor("sky", "スカイブルー", "#4FB4F0", .common),
                PaintColor("black", "ソリッドブラック", "#15171C", .common),
                PaintColor("orange", "サンセットオレンジ", "#F2661B", .rare),
                PaintColor("gold", "シャンパンゴールド", "#C9A24B", .legend),
            ]
        ),
        VehicleDefinition(
            id: "09_pickup_4x4", modelFileName: "09_pickup_4x4",
            minBayLevel: 2, minPopularity: 14, isFutureIAPVehicle: false, baseRewardYen: 2300,
            cameraDistance: 6.4, cameraTargetY: 0.92, bayScale: 0.92,
            name: "オフロード 4WD ピックアップ",
            customerEmoji: "🤠",
            customerLine: "林道でタイヤも荷台も泥まみれだぜ！頼んだ！",
            colors: [
                PaintColor("std", "スチールブルー", nil, .common, chip: "#2E618F"),
                PaintColor("white", "パールホワイト", "#F4F6FA", .common),
                PaintColor("black", "ソリッドブラック", "#15171C", .common),
                PaintColor("sand", "デザートサンド", "#B99A6B", .common),
                PaintColor("olive", "オリーブドラブ", "#59603A", .rare),
                PaintColor("orange", "サンセットオレンジ", "#F2661B", .rare),
                PaintColor("gold", "シャンパンゴールド", "#C9A24B", .legend),
            ]
        ),
        VehicleDefinition(
            id: "03_sports_coupe", modelFileName: "03_sports_coupe",
            minBayLevel: 2, minPopularity: 30, isFutureIAPVehicle: false, baseRewardYen: 2600,
            cameraDistance: 5.6, cameraTargetY: 0.72, bayScale: 0.96,
            name: "スポーツクーペ",
            customerEmoji: "😎",
            customerLine: "今夜のドライブに向けて鏡面ワックスで仕上げて！",
            colors: [
                PaintColor("std", "レッド", nil, .common, chip: "#D62430"),
                PaintColor("white", "パールホワイト", "#F4F6FA", .common),
                PaintColor("black", "ソリッドブラック", "#15171C", .common),
                PaintColor("silver", "シルバー", "#A9B2BC", .common),
                PaintColor("navy", "ミッドナイト紺", "#1C2E5A", .common),
                PaintColor("yellow", "レモンイエロー", "#F6C915", .rare),
                PaintColor("purple", "ディープパープル", "#5B2A8C", .rare),
                PaintColor("rose", "ローズゴールド", "#D98C86", .legend),
            ]
        ),
        VehicleDefinition(
            id: "06_police_patrol", modelFileName: "06_police_patrol",
            minBayLevel: 3, minPopularity: 24, isFutureIAPVehicle: false, baseRewardYen: 3400,
            cameraDistance: 5.9, cameraTargetY: 0.80, bayScale: 0.94,
            name: "パトカー（警視庁風）",
            customerEmoji: "👮",
            customerLine: "街のパトロール前に白黒ボディを清潔に保ちたい！",
            colors: [
                PaintColor("std", "白黒ツートン", nil, .common, chip: "#12151A"),
            ]
        ),
        VehicleDefinition(
            id: "05_ambulance", modelFileName: "05_ambulance",
            minBayLevel: 3, minPopularity: 54, isFutureIAPVehicle: false, baseRewardYen: 3800,
            cameraDistance: 6.4, cameraTargetY: 1.05, bayScale: 0.90,
            name: "高規格救急車",
            customerEmoji: "🩺",
            customerLine: "白い車体は清潔さが命！丁寧な手洗いをお願いします！",
            colors: [
                PaintColor("std", "救急ホワイト", nil, .common, chip: "#F2F5F7"),
            ]
        ),
        VehicleDefinition(
            id: "07_garbage_truck", modelFileName: "07_garbage_truck",
            minBayLevel: 1, minPopularity: 12, isFutureIAPVehicle: false, baseRewardYen: 2100,
            cameraDistance: 6.3, cameraTargetY: 1.05, bayScale: 0.90,
            name: "塵芥収集車（パッカー車）",
            customerEmoji: "♻️",
            customerLine: "今日の回収が終わったよ！ホッパー周りもさっぱりさせて！",
            colors: [
                PaintColor("std", "清掃ブルー", nil, .common, chip: "#24A8D6"),
                PaintColor("white", "パールホワイト", "#F4F6FA", .common),
                PaintColor("matcha", "抹茶グリーン", "#6E9B4B", .common),
                PaintColor("sakura", "さくら号", "#F6A9C0", .rare),
            ]
        ),
        VehicleDefinition(
            id: "04_fire_truck", modelFileName: "04_fire_truck",
            minBayLevel: 4, minPopularity: 72, isFutureIAPVehicle: false, baseRewardYen: 5200,
            cameraDistance: 6.8, cameraTargetY: 1.18, bayScale: 0.85,
            name: "消防ポンプはしご車",
            customerEmoji: "🧑‍🚒",
            customerLine: "真っ赤なボディとはしごをピッカピカに磨いてくれ！",
            colors: [
                PaintColor("std", "消防レッド", nil, .common, chip: "#DB1A1A"),
                PaintColor("goldfire", "記念ゴールド", "#D8A928", .legend),
            ]
        ),
        VehicleDefinition(
            id: "08_city_bus", modelFileName: "08_city_bus",
            minBayLevel: 4, minPopularity: 66, isFutureIAPVehicle: false, baseRewardYen: 6000,
            cameraDistance: 7.8, cameraTargetY: 1.25, bayScale: 0.78,
            name: "都市路線バス",
            customerEmoji: "🚌",
            customerLine: "明日の始発までに大きな窓と外装をよろしく頼むよ！",
            colors: [
                PaintColor("std", "都営グリーン", nil, .common, chip: "#1F8A61"),
                PaintColor("sky", "スカイブルー", "#4FB4F0", .common),
                PaintColor("busred", "レトロ赤バス", "#B8352C", .common),
                PaintColor("yellow", "レモンイエロー", "#F6C915", .rare),
                PaintColor("galaxy", "星空ラッピング", "#272052", .legend),
            ]
        ),
        VehicleDefinition(
            id: "10_vintage_car", modelFileName: "10_vintage_car",
            minBayLevel: 4, minPopularity: 40, isFutureIAPVehicle: false, baseRewardYen: 8800,
            cameraDistance: 6.2, cameraTargetY: 0.85, bayScale: 0.90,
            name: "クラシック・ビンテージ",
            customerEmoji: "🎩",
            customerLine: "ガレージで眠っていた名車だよ！ホワイトリボンまでピカピカにしてくれ！",
            colors: [
                PaintColor("std", "バーガンディ", nil, .common, chip: "#75121C"),
                PaintColor("black", "ソリッドブラック", "#15171C", .common),
                PaintColor("ivory", "アイボリー", "#E9DEC2", .common),
                PaintColor("brg", "ブリティッシュグリーン", "#12402B", .rare),
                PaintColor("gold", "シャンパンゴールド", "#C9A24B", .legend),
            ]
        ),
    ]

    public static func vehicle(for id: String) -> VehicleDefinition {
        allVehicles.first(where: { $0.id == id }) ?? allVehicles[0]
    }

    public static var totalColorCount: Int {
        allVehicles.reduce(0) { $0 + $1.colors.count }
    }
}
