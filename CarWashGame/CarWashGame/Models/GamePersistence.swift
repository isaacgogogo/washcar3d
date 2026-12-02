import Foundation

/// 洗車スペースにいる1台
public struct BayWash: Codable, Equatable, Sendable {
    public var customer: Customer
    public var stage: WashStage
    /// 各工程を終えた時点の仕上がり（工程rawValue → 0...1）
    public var stageFinish: [Int: Double] = [:]
    public var elapsed: Double = 0
    /// 洗い始めたか（始めるまではお客さまが待っている）
    public var started = false
    public var startPatience: Double = 1
    public var washMask: Data?
    public var polishMask: Data?

    public init(customer: Customer, stage: WashStage? = nil) {
        self.customer = customer
        self.stage = stage ?? customer.course.stages[0]
    }

    public var finishScore: Double {
        let stages = customer.course.stages
        return stages.reduce(0) { $0 + (stageFinish[$1.rawValue] ?? 1) } / Double(max(1, stages.count))
    }
}

/// 旧形式（1台ずつ洗っていた頃）の洗いかけ
struct ActiveWashSession: Codable {
    let customer: Customer
    let stageRawValue: Int
    let washMaskCompressed: Data?
    let polishMaskCompressed: Data?
    let stageFinish: [Int: Double]
    let elapsedSeconds: Double
}

/// 1店舗ぶんの状態。看板・設備・人気・順番待ちは店ごとに独立
public struct ShopState: Codable, Equatable, Sendable {
    public var items: [String: Int] = [:]
    public var reviewPoints: Double = 0
    public var queue: [Customer] = []
    public var isOpen: Bool = false
    /// 受付終了。残りの車を洗い終えたら閉店する
    public var isClosing: Bool = false
    /// 洗車スペース番号 → そこにいる車
    public var bays: [Int: BayWash] = [:]
    /// 用意したチラシ。次に開店した瞬間から効く
    public var flyerReady: Bool = false
    public var flyerRemaining: Double = 0

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = (try? c.decodeIfPresent([String: Int].self, forKey: .items)) ?? [:]
        reviewPoints = (try? c.decodeIfPresent(Double.self, forKey: .reviewPoints)) ?? 0
        queue = (try? c.decodeIfPresent([Customer].self, forKey: .queue)) ?? []
        isOpen = (try? c.decodeIfPresent(Bool.self, forKey: .isOpen)) ?? false
        isClosing = (try? c.decodeIfPresent(Bool.self, forKey: .isClosing)) ?? false
        bays = (try? c.decodeIfPresent([Int: BayWash].self, forKey: .bays)) ?? [:]
        flyerReady = (try? c.decodeIfPresent(Bool.self, forKey: .flyerReady)) ?? false
        flyerRemaining = (try? c.decodeIfPresent(Double.self, forKey: .flyerRemaining)) ?? 0
    }
}

public struct GameSaveData: Codable, Equatable, Sendable {
    public var coinsYen: Int = 500
    /// 出店済みの最高ランク
    public var bayLevel: Int = 1
    /// いま営業している店
    public var currentShop: Int = 1
    public var shops: [Int: ShopState] = [:]
    public var toolLevels: [String: Int] = [:]
    public var toolCondition: [String: Double] = [:]
    public var washedCounts: [String: Int] = [:]
    public var bestCleanliness: [String: Int] = [:]
    public var totalWashedCars: Int = 0
    public var totalEarnedYen: Int = 0
    public var soundEnabled: Bool = true
    public var hapticsEnabled: Bool = true
    /// vehicleID → 図鑑登録済みカラーID
    public var collectedColors: [String: [String]] = [:]

    public init() {}

    public static func defaultSave() -> GameSaveData { GameSaveData() }

    private enum LegacyKeys: String, CodingKey { case items, reviewPoints, queue, flyerRemaining, activeSession }

    /// 旧バージョンのセーブでも足りない項目は初期値で補う
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        coinsYen = get(.coinsYen, 500)
        bayLevel = max(1, min(BayTier.maxLevel, get(.bayLevel, 1)))
        currentShop = max(1, min(bayLevel, get(.currentShop, bayLevel)))
        shops = get(.shops, [:])
        toolLevels = get(.toolLevels, [:])
        toolCondition = get(.toolCondition, [:])
        washedCounts = get(.washedCounts, [:])
        bestCleanliness = get(.bestCleanliness, [:])
        totalWashedCars = get(.totalWashedCars, 0)
        totalEarnedYen = get(.totalEarnedYen, 0)
        soundEnabled = get(.soundEnabled, true)
        hapticsEnabled = get(.hapticsEnabled, true)
        collectedColors = get(.collectedColors, [:])

        // 店が1つだった頃のセーブは、その時点の店の持ち物として引き継ぐ
        let old = try? decoder.container(keyedBy: LegacyKeys.self)
        let session = old.flatMap { try? $0.decodeIfPresent(ActiveWashSession.self, forKey: .activeSession) } ?? nil
        if shops.isEmpty, let old = try? decoder.container(keyedBy: LegacyKeys.self) {
            var shop = ShopState()
            shop.items = (try? old.decodeIfPresent([String: Int].self, forKey: .items)) ?? [:]
            shop.reviewPoints = (try? old.decodeIfPresent(Double.self, forKey: .reviewPoints)) ?? 0
            shop.queue = (try? old.decodeIfPresent([Customer].self, forKey: .queue)) ?? []
            let flyer = (try? old.decodeIfPresent(Double.self, forKey: .flyerRemaining)) ?? 0
            shop.flyerReady = flyer > 0
            shop.isOpen = !shop.queue.isEmpty || session != nil
            shops[currentShop] = shop
        }
        // 1台しか洗えなかった頃の「洗いかけ」は最初の洗車スペースへ
        if let session, shop.bays.isEmpty {
            var bay = BayWash(customer: session.customer, stage: WashStage(rawValue: session.stageRawValue) ?? .preRinse)
            bay.started = true
            bay.stageFinish = session.stageFinish
            bay.elapsed = session.elapsedSeconds
            bay.startPatience = session.customer.patienceRatio
            bay.washMask = session.washMaskCompressed
            bay.polishMask = session.polishMaskCompressed
            shop.bays[0] = bay
            shop.isOpen = true
        }
    }

    // MARK: いまの店

    public var shop: ShopState {
        get { shops[currentShop] ?? ShopState() }
        set { shops[currentShop] = newValue }
    }

    /// まだ状態のない店を開業時の状態で用意する
    public mutating func prepareShop(_ id: Int) {
        if shops[id] == nil { shops[id] = ShopState() }
    }

    public mutating func unlockAllShops() {
        bayLevel = BayTier.maxLevel
        for id in 1...BayTier.maxLevel { prepareShop(id) }
    }

    public var items: [String: Int] { get { shop.items } set { shop.items = newValue } }
    public var reviewPoints: Double { get { shop.reviewPoints } set { shop.reviewPoints = newValue } }
    public var queue: [Customer] { get { shop.queue } set { shop.queue = newValue } }
    public var flyerRemaining: Double { get { shop.flyerRemaining } set { shop.flyerRemaining = newValue } }

    public func itemLevel(_ item: ShopItem) -> Int {
        max(0, min(item.maxLevel(shop: currentShop), items[item.rawValue] ?? 0))
    }

    public func condition(for tool: WashToolType) -> Double {
        max(0, min(1, toolCondition[tool.rawValue] ?? 1))
    }

    public var collectedColorCount: Int {
        collectedColors.values.reduce(0) { $0 + $1.count }
    }

    public func hasColor(_ colorID: String, vehicle: String) -> Bool {
        collectedColors[vehicle]?.contains(colorID) ?? false
    }

    public func level(for tool: WashToolType) -> Int {
        max(1, min(WashToolType.maxLevel, toolLevels[tool.rawValue] ?? 1))
    }

}

public final class GamePersistenceStore {
    private let defaults: UserDefaults
    private let key: String

    public init(defaults: UserDefaults = .standard, key: String = "pikawash_save_v1") {
        self.defaults = defaults
        self.key = key
    }

    public func load() -> GameSaveData {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(GameSaveData.self, from: data) else {
            return .defaultSave()
        }
        return decoded
    }

    public func save(_ data: GameSaveData) {
        if let encoded = try? JSONEncoder().encode(data) {
            defaults.set(encoded, forKey: key)
        }
    }

    public func reset() {
        defaults.removeObject(forKey: key)
    }
}
