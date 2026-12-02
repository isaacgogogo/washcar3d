import Foundation

// MARK: - 車体カラー（ランダム来店・図鑑コレクション）

public enum PaintRarity: Int, Codable, Sendable, Comparable {
    case common, rare, legend

    public static func < (a: PaintRarity, b: PaintRarity) -> Bool { a.rawValue < b.rawValue }

    public var label: String {
        switch self {
        case .common: return "ノーマル"
        case .rare: return "レア"
        case .legend: return "激レア"
        }
    }

    public var weight: Double {
        switch self {
        case .common: return 10
        case .rare: return 2.4
        case .legend: return 0.6
        }
    }

    /// 図鑑に初登録したときのボーナス（円）
    public var discoveryBonus: Int {
        switch self {
        case .common: return 100
        case .rare: return 500
        case .legend: return 2000
        }
    }
}

public struct PaintColor: Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    /// nil = モデル本来の塗装
    public let hex: String?
    /// 図鑑のチップ用
    public let chipHex: String
    public let rarity: PaintRarity

    init(_ id: String, _ name: String, _ hex: String?, _ rarity: PaintRarity = .common, chip: String? = nil) {
        self.id = id
        self.name = name
        self.hex = hex
        self.chipHex = chip ?? hex ?? "#CBD5E1"
        self.rarity = rarity
    }
}

// MARK: - 洗車コース

public enum WashCourse: String, Codable, CaseIterable, Sendable {
    case quick, shampoo, premium

    public var name: String {
        switch self {
        case .quick: return "水洗い"
        case .shampoo: return "シャンプー"
        case .premium: return "プレミアム"
        }
    }

    public var stages: [WashStage] {
        switch self {
        case .quick: return [.preRinse, .drySqueegee]
        case .shampoo: return [.preRinse, .snowFoam, .handScrub, .powerRinse, .drySqueegee]
        case .premium: return WashStage.allCases
        }
    }

    public var payMultiplier: Double {
        switch self {
        case .quick: return 0.45
        case .shampoo: return 1.0
        case .premium: return 1.6
        }
    }

    /// この秒数以内に仕上げれば「待たせない」評価
    public var targetSeconds: Double {
        switch self {
        case .quick: return 75
        case .shampoo: return 170
        case .premium: return 220
        }
    }
}

// MARK: - 汚れ具合

public enum DirtLevel: String, Codable, CaseIterable, Sendable {
    case light, normal, muddy

    public var label: String {
        switch self {
        case .light: return "うっすら汚れ"
        case .normal: return "ふつうの汚れ"
        case .muddy: return "泥んこ"
        }
    }

    public var intensity: Float {
        switch self {
        case .light: return 0.72
        case .normal: return 1.0
        case .muddy: return 1.25
        }
    }

    public var payMultiplier: Double {
        switch self {
        case .light: return 0.9
        case .normal: return 1.0
        case .muddy: return 1.25
        }
    }
}

// MARK: - お客さまの気質（待てる時間がまるで違う）

public enum Temperament: String, Codable, CaseIterable, Sendable {
    case emergency, hasty, brisk, normal, patient, dozy

    public var label: String {
        switch self {
        case .emergency: return "緊急"
        case .hasty: return "せっかち"
        case .brisk: return "いそぎ"
        case .normal: return "ふつう"
        case .patient: return "のんびり"
        case .dozy: return "お昼寝中"
        }
    }

    public var emoji: String {
        switch self {
        case .emergency: return "🚨"
        case .hasty: return "💢"
        case .brisk: return "💨"
        case .normal: return "🙂"
        case .patient: return "🍵"
        case .dozy: return "💤"
        }
    }

    public var seconds: ClosedRange<Double> {
        switch self {
        case .emergency: return 22...34
        case .hasty: return 55...85
        case .brisk: return 100...150
        case .normal: return 180...260
        case .patient: return 340...460
        case .dozy: return 600...780
        }
    }

    /// 急いでいる人ほど、間に合えば弾んでくれる
    public var payMultiplier: Double {
        switch self {
        case .emergency: return 1.7
        case .hasty: return 1.35
        case .brisk: return 1.15
        case .normal, .patient: return 1.0
        case .dozy: return 0.9
        }
    }

    /// 緊急車両や配達はせっかち寄り、趣味の車はのんびり寄り
    public static func random(for vehicleID: String) -> Temperament {
        let weights: [Double]
        switch vehicleID {
        case "04_fire_truck", "05_ambulance", "06_police_patrol": return .emergency
        case "02_kei_van", "08_city_bus": weights = [0, 4, 4, 3, 1, 0.4]
        case "10_vintage_car", "09_pickup_4x4": weights = [0, 0.6, 1.5, 3, 4, 2]
        default: weights = [0, 1.8, 2.4, 3.2, 2, 0.9]
        }
        return allCases[ShopRules.weightedIndex(weights)]
    }
}

// MARK: - 来店客

public struct Customer: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let vehicleID: String
    public let colorID: String
    public let course: WashCourse
    public let dirt: DirtLevel
    public let mudSeed: UInt32
    public let temperament: Temperament
    public var patienceMax: Double
    public var patience: Double
    /// 運転手が休憩室にいる（車の鍵はスタッフが預かっている）
    public var resting = false

    public init(
        id: UUID = UUID(), vehicleID: String, colorID: String, course: WashCourse, dirt: DirtLevel,
        mudSeed: UInt32 = UInt32.random(in: 100...999_999), temperament: Temperament = .normal, patienceMax: Double, patience: Double? = nil
    ) {
        self.temperament = temperament
        self.id = id
        self.vehicleID = vehicleID
        self.colorID = colorID
        self.course = course
        self.dirt = dirt
        self.mudSeed = mudSeed
        self.patienceMax = patienceMax
        self.patience = patience ?? patienceMax
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        vehicleID = try c.decode(String.self, forKey: .vehicleID)
        colorID = try c.decode(String.self, forKey: .colorID)
        course = try c.decode(WashCourse.self, forKey: .course)
        dirt = try c.decode(DirtLevel.self, forKey: .dirt)
        mudSeed = try c.decode(UInt32.self, forKey: .mudSeed)
        temperament = (try? c.decodeIfPresent(Temperament.self, forKey: .temperament)) ?? .normal
        patienceMax = try c.decode(Double.self, forKey: .patienceMax)
        patience = try c.decode(Double.self, forKey: .patience)
        resting = (try? c.decodeIfPresent(Bool.self, forKey: .resting)) ?? false
    }

    public var vehicle: VehicleDefinition { VehicleCatalog.vehicle(for: vehicleID) }
    public var color: PaintColor { vehicle.color(for: colorID) }
    public var patienceRatio: Double { patienceMax > 0 ? max(0, min(1, patience / patienceMax)) : 0 }

    public var targetSeconds: Double { course.targetSeconds * Double(vehicle.sizeFactor) }

    public var estimatedPay: Int {
        Int((Double(vehicle.baseRewardYen) * course.payMultiplier * dirt.payMultiplier * temperament.payMultiplier).rounded())
    }
}

// MARK: - 店の設備・宣伝

public enum ShopItemCategory: String, CaseIterable, Sendable {
    case advert, comfort, work

    public var title: String {
        switch self {
        case .advert: return "宣伝・看板"
        case .comfort: return "お客さま設備"
        case .work: return "作業・運営"
        }
    }
}

public enum ShopItem: String, CaseIterable, Identifiable, Sendable {
    // 宣伝
    case nobori, standSign, adBalloon, ledBillboard, neonSign
    // 設備
    case washBay, parking, lounge, bench, vending
    // 運営
    case toolRack, luckyCat

    public var id: String { rawValue }

    public var category: ShopItemCategory {
        switch self {
        case .nobori, .standSign, .adBalloon, .ledBillboard, .neonSign: return .advert
        case .washBay, .parking, .lounge, .bench, .vending: return .comfort
        case .toolRack, .luckyCat: return .work
        }
    }

    public var name: String {
        switch self {
        case .nobori: return "のぼり旗"
        case .standSign: return "立て看板"
        case .adBalloon: return "アドバルーン"
        case .ledBillboard: return "大型LEDビジョン"
        case .neonSign: return "ネオンサイン"
        case .bench: return "待合ベンチ"
        case .vending: return "自動販売機"
        case .washBay: return "洗車スペース"
        case .parking: return "待ちスペース"
        case .lounge: return "ドライバー休憩室"
        case .toolRack: return "手入れ用ツールラック"
        case .luckyCat: return "招き猫"
        }
    }

    public var icon: String {
        switch self {
        case .nobori: return "flag.fill"
        case .standSign: return "signpost.right.fill"
        case .adBalloon: return "balloon.fill"
        case .ledBillboard: return "tv.fill"
        case .neonSign: return "lightbulb.max.fill"
        case .bench: return "chair.lounge.fill"
        case .vending: return "cup.and.saucer.fill"
        case .washBay: return "car.fill"
        case .parking: return "parkingsign"
        case .lounge: return "sofa.fill"
        case .toolRack: return "wrench.adjustable.fill"
        case .luckyCat: return "cat.fill"
        }
    }

    public var effectText: String {
        switch self {
        case .bench: return "お客さまの待てる時間 +25%"
        case .vending: return "待てる時間 +15%・来店ごとに ¥120"
        case .washBay: return "同時に洗える車 +1台"
        case .parking: return "順番を待てる車 +1台"
        case .lounge: return "待ちの運転手が鍵を預けて休憩。待てる時間 Lv.1 1.6倍／Lv.2 2.2倍／Lv.3 3倍"
        case .toolRack: return "道具の傷みが半分になる"
        case .luckyCat: return "レアカラーの来店率 1.8倍"
        default: return "人気 +\(popularity)（1段階ごと）"
        }
    }

    public var costs: [Int] {
        switch self {
        case .nobori: return [2_500, 6_500, 15_000]
        case .standSign: return [4_500]
        case .adBalloon: return [32_000]
        case .ledBillboard: return [48_000, 98_000]
        case .neonSign: return [80_000]
        case .bench: return [6_000]
        case .vending: return [14_000]
        case .washBay: return [38_000, 90_000, 170_000, 280_000]
        case .parking: return [5_000, 12_000, 24_000, 42_000, 65_000, 95_000]
        case .lounge: return [45_000, 110_000, 240_000]
        case .toolRack: return [11_000]
        case .luckyCat: return [36_000]
        }
    }

    /// 店によって上限が違う（洗車スペースは最初の1台ぶんを除いた増設数）
    public func maxLevel(shop: Int) -> Int {
        let i = max(0, min(3, shop - 1))
        switch self {
        case .washBay: return [1, 2, 3, 4][i]
        case .parking: return [2, 3, 4, 6][i]
        default: return costs.count
        }
    }

    /// 一等地ほど工事費が高い
    public func cost(level: Int, shop: Int) -> Int {
        let base = costs[max(0, min(costs.count - 1, level))]
        switch self {
        case .washBay, .parking, .lounge:
            return Int((Double(base) * [1.0, 1.3, 1.7, 2.2][max(0, min(3, shop - 1))]).rounded() / 100) * 100
        default: return base
        }
    }

    /// 1段階あたりの人気加算
    public var popularity: Int {
        switch self {
        case .nobori: return 3
        case .standSign: return 5
        case .adBalloon: return 8
        case .ledBillboard: return 9
        case .neonSign: return 12
        default: return 0
        }
    }

    public var requiredBay: Int {
        switch self {
        case .adBalloon, .luckyCat: return 2
        case .ledBillboard: return 2
        case .neonSign: return 3
        default: return 1
        }
    }
}

// MARK: - 店舗グレードアップ条件

public struct BayRequirement: Equatable, Sendable {
    public let cost: Int
    public let cars: Int
    public let popularity: Int
    public let colors: Int
}

// MARK: - 経営ルール（純粋関数・テスト対象）

public enum ShopRules {
    public static let flyerCost = 1_500
    public static let flyerSeconds: Double = 150
    public static let callInCooldown: Double = 25

    public static func adPopularity(_ items: [String: Int]) -> Int {
        var sum = 0
        for item in ShopItem.allCases {
            sum += item.popularity * min(item.costs.count, items[item.rawValue] ?? 0)
        }
        return sum
    }

    /// 口コミ人気の上限。店構えが小さいうちは頭打ちになる
    public static func reviewCap(bayLevel: Int) -> Double {
        [1: 22, 2: 40, 3: 55, 4: 70][bayLevel] ?? 22
    }

    /// 人気は店ごと。その店の口コミと、その店に置いた看板だけで決まる
    public static func popularity(_ save: GameSaveData, shop: Int? = nil) -> Int {
        let id = shop ?? save.currentShop
        let state = save.shops[id] ?? ShopState()
        let review = min(reviewCap(bayLevel: id), max(0, state.reviewPoints))
        return min(100, Int(review.rounded(.down)) + adPopularity(state.items))
    }

    public static func popularityStars(_ popularity: Int) -> Int {
        max(1, min(5, 1 + popularity / 20))
    }

    /// 次の来店までの平均秒数
    public static func arrivalInterval(popularity: Int, flyerActive: Bool) -> Double {
        let base = 24.0 - 15.0 * Double(min(100, max(0, popularity))) / 100.0
        return flyerActive ? base * 0.5 : base
    }

    /// 待ちスペースは買うまで無い
    public static func waitingSlots(shop: Int, items: [String: Int]) -> Int {
        max(0, min(ShopItem.parking.maxLevel(shop: shop), items[ShopItem.parking.rawValue] ?? 0))
    }

    /// 洗車スペースは最初から1台ぶん
    public static func washBays(shop: Int, items: [String: Int]) -> Int {
        1 + max(0, min(ShopItem.washBay.maxLevel(shop: shop), items[ShopItem.washBay.rawValue] ?? 0))
    }

    /// 休憩室があるとき、待ちスペースの運転手が鍵を預ける確率
    public static func restChance(_ t: Temperament) -> Double { t == .emergency ? 0.15 : 0.6 }

    /// 休憩室の格が上がるほど、くつろいで待ってくれる
    public static func restPatienceBoost(level: Int) -> Double { [1.0, 1.6, 2.2, 3.0][max(0, min(3, level))] }

    /// すぐ閉店したときの人気減
    public static func abruptClosePenalty(waiting: Int, washing: Int) -> Double {
        Double(waiting) * 0.8 + Double(washing) * 2.0
    }

    public static func patienceMultiplier(items: [String: Int]) -> Double {
        var m = 1.0
        if (items[ShopItem.bench.rawValue] ?? 0) > 0 { m += 0.25 }
        if (items[ShopItem.vending.rawValue] ?? 0) > 0 { m += 0.15 }
        return m
    }

    // MARK: 来店抽選

    public static func eligibleVehicles(bayLevel: Int, popularity: Int) -> [VehicleDefinition] {
        VehicleCatalog.allVehicles.filter {
            ($0.exclusiveShop.map { $0 == bayLevel } ?? ($0.minBayLevel <= bayLevel)) && $0.minPopularity <= popularity && !$0.isFutureIAPVehicle
        }
    }

    public static func pickVehicle(bayLevel: Int, popularity: Int, excluding: String? = nil) -> VehicleDefinition {
        var pool = eligibleVehicles(bayLevel: bayLevel, popularity: popularity)
        if pool.count > 1, let excluding { pool.removeAll { $0.id == excluding } }
        guard !pool.isEmpty else { return VehicleCatalog.allVehicles[0] }
        // 人気が条件を大きく上回るほど、格上の車が来やすい
        let weights = pool.map { v -> Double in
            let margin = Double(popularity - v.minPopularity)
            return v.minPopularity == 0 ? max(0.5, 1.6 - Double(popularity) * 0.012) : 0.35 + min(1.0, margin / 18.0)
        }
        return pool[weightedIndex(weights)]
    }

    public static func pickColor(for vehicle: VehicleDefinition, popularity: Int, luckyCat: Bool) -> PaintColor {
        let boost = (luckyCat ? 1.8 : 1.0) * (1.0 + Double(popularity) / 150.0)
        let weights = vehicle.colors.map { $0.rarity == .common ? $0.rarity.weight : $0.rarity.weight * boost }
        return vehicle.colors[weightedIndex(weights)]
    }

    public static func pickCourse(bayLevel: Int, popularity: Int) -> WashCourse {
        let premium = 0.10 + Double(popularity) * 0.004 + Double(bayLevel - 1) * 0.06
        let quick = max(0.15, 0.42 - Double(popularity) * 0.003)
        let r = Double.random(in: 0..<1)
        if r < premium { return .premium }
        return r < premium + quick ? .quick : .shampoo
    }

    public static func makeCustomer(save: GameSaveData, excludingVehicle: String? = nil) -> Customer {
        let pop = popularity(save)
        let vehicle = pickVehicle(bayLevel: save.currentShop, popularity: pop, excluding: excludingVehicle)
        let dirt: DirtLevel = [.light, .normal, .normal, .muddy].randomElement() ?? .normal
        let temperament = Temperament.random(for: vehicle.id)
        return Customer(
            vehicleID: vehicle.id,
            colorID: pickColor(for: vehicle, popularity: pop, luckyCat: (save.items[ShopItem.luckyCat.rawValue] ?? 0) > 0).id,
            course: pickCourse(bayLevel: save.currentShop, popularity: pop),
            dirt: dirt,
            temperament: temperament,
            patienceMax: Double.random(in: temperament.seconds) * patienceMultiplier(items: save.items)
        )
    }

    static func weightedIndex(_ weights: [Double]) -> Int {
        var r = Double.random(in: 0..<max(0.0001, weights.reduce(0, +)))
        for (i, w) in weights.enumerated() {
            r -= w
            if r < 0 { return i }
        }
        return max(0, weights.count - 1)
    }

    // MARK: 評価・報酬

    /// 仕上がり(0...1)・所要時間・待ち時間から ★1〜5
    public static func reviewStars(finish: Double, washSeconds: Double, targetSeconds: Double, patienceRatio: Double) -> Int {
        var score = 5.0
        score -= max(0, (0.985 - finish)) * 22.0
        let over = washSeconds / targetSeconds
        if over > 1.0 { score -= min(1.5, (over - 1.0) * 1.2) }
        if patienceRatio < 0.35 { score -= (0.35 - patienceRatio) * 2.6 }
        return max(1, min(5, Int(score.rounded())))
    }

    /// 口コミ1件で動く人気ポイント
    public static func reviewDelta(stars: Int) -> Double {
        switch stars {
        case 5: return 1.6
        case 4: return 0.9
        case 3: return 0.2
        case 2: return -0.8
        default: return -1.6
        }
    }

    public static func tip(base: Int, stars: Int, waxLevel: Int) -> Int {
        let rate: Double = stars >= 5 ? 0.25 : (stars == 4 ? 0.12 : 0)
        let wax: Double = 1.0 + 0.08 * Double(waxLevel - 1)
        return Int((Double(base) * rate * wax).rounded())
    }

    // MARK: 道具の傷み

    public static let wornThreshold = 0.35

    public static func wearPerStage(items: [String: Int]) -> Double {
        (items[ShopItem.toolRack.rawValue] ?? 0) > 0 ? 0.03 : 0.06
    }

    /// 傷んでも壊れない。35%を切ると効率が最大 35% 落ちるだけ
    public static func efficiency(condition: Double) -> Float {
        condition >= wornThreshold ? 1.0 : Float(0.65 + 0.35 * max(0, condition) / wornThreshold)
    }

    public static func maintenanceCost(condition: Double, level: Int) -> Int {
        let missing = max(0, 1 - condition)
        guard missing >= 0.01 else { return 0 }
        let full = 280.0 + 220.0 * Double(level)
        let yen = Int((missing * full / 10).rounded()) * 10
        return max(10, yen)
    }
}
