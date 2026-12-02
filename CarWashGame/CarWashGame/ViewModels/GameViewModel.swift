import SwiftUI
import SceneKit
import Combine
import UIKit

public enum GameScreenState: Equatable, Sendable {
    case title
    case street
    case washing
    case stageClear
    case showroom
}

public struct FloatingPopup: Identifiable, Equatable, Sendable {
    public let id = UUID()
    public let text: String
    public let position: CGPoint
    public let colorHex: String
    public let isBig: Bool
}

public struct WashCompletionReceipt: Equatable, Sendable {
    public let vehicle: VehicleDefinition
    public let color: PaintColor
    public let course: WashCourse
    public let cleanlinessPercent: Int
    public let basePay: Int
    public let tip: Int
    public let vendingIncome: Int
    public let discoveryBonus: Int
    public let bayMultiplier: Double
    public let totalEarned: Int
    public let stars: Int
    public let comment: String
    public let popularityBefore: Int
    public let popularityAfter: Int
    public let isNewColor: Bool
}

public struct StreetNotice: Equatable, Sendable {
    public let text: String
    public let positive: Bool
}

@MainActor
public final class GameViewModel: ObservableObject {
    @Published public var screenState: GameScreenState = .title
    @Published public var saveData: GameSaveData

    // 洗車中
    /// いま見ている洗車スペース
    @Published public private(set) var activeBay: Int?
    @Published public private(set) var stageProgress: Double = 0
    @Published public private(set) var receipt: WashCompletionReceipt?
    @Published public private(set) var stageBannerText: String?
    @Published public private(set) var floatingPopups: [FloatingPopup] = []

    // 店頭
    @Published public private(set) var callInCooldown: Double = 0
    @Published public private(set) var notice: StreetNotice?
    @Published public private(set) var incomingCount = 0

    // シート・図鑑
    @Published public var showShopSheet = false
    @Published public var showAlbumSheet = false
    @Published public var showMap = false
    @Published public private(set) var insufficientCoinsBanner = false
    @Published public private(set) var showroomVehicle: VehicleDefinition?
    @Published public private(set) var showroomColor: PaintColor?

    public let sceneController = WashSceneController()
    public let soundEngine = ASMRSoundEngine()
    public private(set) lazy var studio = ThumbnailStudio(street: sceneController.street)
    private let persistence: GamePersistenceStore

    private struct Incoming {
        let customer: Customer
        let spot: ParkingSpot
    }

    /// 通りや敷地内を移動中のお客さま
    private var incoming: [UUID: Incoming] = [:]
    private var unplaced: [Customer] = []
    private var arrivalTimer: Double = 1.5
    private var secondClock: Double = 0
    private var progressClock: Double = 0
    private var elapsedClock: Double = 0
    private var lastMilestone = 0
    private var lastSaveTime: Date = .distantPast
    private var lastPassby: CFTimeInterval = 0
    private var radarTimer: Timer?
    private var isAdvancingStage = false
    private var attached = false
    private var closeConfirmUntil: Date = .distantPast
    private var arguments: [String] { ProcessInfo.processInfo.arguments }

    public init(persistence: GamePersistenceStore? = nil) {
        // 画面確認用の起動では、本番のセーブに触れない
        let args = ProcessInfo.processInfo.arguments
        let uiTest = args.contains("-uiScreen")
        self.persistence = persistence ?? GamePersistenceStore(key: uiTest ? "pikawash_uitest" : "pikawash_save_v1")
        if persistence == nil && uiTest { self.persistence.reset() }
        var loaded = self.persistence.load()
        // 動作確認用: 所持金を上限に / 4店舗すべて出店済みに
        if persistence == nil, args.contains("-maxCoins") || args.contains("-unlockShops") {
            if args.contains("-maxCoins") { loaded.coinsYen = 99_999_999 }
            if args.contains("-unlockShops") { loaded.unlockAllShops() }
            self.persistence.save(loaded)
        }
        saveData = loaded
        unplaced = loaded.queue
        soundEngine.soundEnabled = loaded.soundEnabled
        soundEngine.hapticsEnabled = loaded.hapticsEnabled
        sceneController.delegate = self
    }

    // MARK: - 参照

    public var currentBayTier: BayTier { BayTier(rawValue: saveData.currentShop) ?? .streetCorner }
    public var district: District { .of(currentBayTier) }
    /// 新しいお客さまを受け入れているか
    public var isOpen: Bool { saveData.shop.isOpen && !saveData.shop.isClosing }
    /// 受付を終え、残りの車を仕上げているところ
    public var isClosing: Bool { saveData.shop.isOpen && saveData.shop.isClosing }
    public var isClosed: Bool { !saveData.shop.isOpen }
    /// 道具の強化・買い物・移転は、完全に閉店してから
    public var canManageShop: Bool { isClosed && bays.isEmpty }
    public var popularity: Int { ShopRules.popularity(saveData) }
    public var waitingCapacity: Int { ShopRules.waitingSlots(shop: saveData.currentShop, items: saveData.items) }
    public var bayCount: Int { ShopRules.washBays(shop: saveData.currentShop, items: saveData.items) }

    public var bays: [Int: BayWash] { saveData.shop.bays }
    public var current: BayWash? { activeBay.flatMap { bays[$0] } }
    public var customer: Customer? { current?.customer }
    public var currentStage: WashStage { current?.stage ?? .preRinse }
    public var washElapsed: Double { current?.elapsed ?? 0 }
    public var stages: [WashStage] { customer?.course.stages ?? WashStage.allCases }
    public var currentVehicle: VehicleDefinition { customer?.vehicle ?? VehicleCatalog.allVehicles[0] }

    /// 敷地にいる車（待ち・移動中・洗車スペース）の数
    public var carsOnLot: (waiting: Int, washing: Int) {
        let notStarted = bays.values.filter { !$0.started }.count
        return (saveData.queue.count + notStarted + incoming.count, bays.values.filter { $0.started }.count)
    }

    public var canSkipCurrentStage: Bool {
        screenState == .washing && current != nil && stageProgress >= currentStage.clearThreshold * 0.72 && !isAdvancingStage
    }

    /// いま納車したらもらえそうな★
    public var expectedStars: Int {
        guard let w = current else { return 5 }
        return ShopRules.reviewStars(finish: w.finishScore, washSeconds: w.elapsed, targetSeconds: w.customer.targetSeconds, patienceRatio: w.startPatience)
    }

    public func t(_ key: L10nKey) -> String { L10n.t(key) }

    public func isReady(_ c: Customer) -> Bool { sceneController.street.isParked(c.id) }

    public var sign: StreetScene.ShopSign { isClosed ? .closed : (isClosing ? .lastOrder : .open) }

    // MARK: - 起動

    public func attachSceneView(_ view: SCNView) {
        sceneController.attach(to: view)
        guard !attached else { return }
        attached = true
        refreshShopScene()
        sceneController.setMode(.street)
        restoreBays()
        soundEngine.setStreetLevel(0.4)
        applyLaunchArguments()
    }

    private func refreshShopScene() {
        sceneController.applyShop(tier: currentBayTier, items: saveData.items, sign: sign)
    }

    private func spec(_ w: BayWash) -> WashSceneController.CarSpec {
        WashSceneController.CarSpec(
            vehicle: w.customer.vehicle, color: w.customer.color, seed: w.customer.mudSeed, dirt: w.customer.dirt,
            withFilm: w.customer.course.stages.contains(.handScrub),
            masks: w.washMask == nil ? nil : (w.washMask, w.polishMask)
        )
    }

    private func restoreBays() {
        for (bay, w) in bays { sceneController.loadCarInBackground(spec(w), bay: bay) {} }
    }

    public func enterStreet() {
        soundEngine.playTapHaptic()
        screenState = .street
    }

    public func enterBackground() {
        sceneController.cancelTouch()
        soundEngine.suspend()
        persistActiveBay(force: true)
        persistence.save(saveData)
    }

    public func enterForeground() { soundEngine.resume() }

    // MARK: - 開店・閉店

    /// 店先の札に触れた
    public func touchSign() {
        guard screenState == .street else { return }
        if isClosed {
            openShop()
        } else if isOpen {
            closeShop()
        } else if Date() < closeConfirmUntil {
            closeImmediately()
        } else {
            let n = carsOnLot
            closeConfirmUntil = Date().addingTimeInterval(4)
            let cost = ShopRules.abruptClosePenalty(waiting: n.waiting, washing: n.washing)
            show(StreetNotice(text: "もう一度触れると今すぐ閉店（待ち\(n.waiting)台・洗車中\(n.washing)台、人気 -\(String(format: "%.1f", cost))）", positive: false))
            soundEngine.playTapHaptic()
        }
    }

    public func openShop() {
        guard isClosed else { return }
        saveData.shop.isOpen = true
        saveData.shop.isClosing = false
        // 用意しておいたチラシは、開店した瞬間から効く
        if saveData.shop.flyerReady {
            saveData.shop.flyerReady = false
            saveData.flyerRemaining = ShopRules.flyerSeconds
        }
        arrivalTimer = 1.0
        sceneController.street.setSign(.open, animated: true)
        soundEngine.play(.doorChime, volume: 0.45)
        soundEngine.thud()
        show(StreetNotice(text: "開店しました！", positive: true))
        persistence.save(saveData)
    }

    /// 受付を終える。残っている車を洗い終えたら自動で閉店する
    public func closeShop() {
        guard isOpen else { return }
        saveData.shop.isClosing = true
        for id in sceneController.street.waveOffApproaching() { incoming[id] = nil }
        incomingCount = incoming.count
        callInCooldown = 0
        soundEngine.play(.trigger, volume: 0.5)
        soundEngine.thud()
        let n = carsOnLot
        if n.waiting + n.washing == 0 {
            finishClosing()
        } else {
            sceneController.street.setSign(.lastOrder, animated: true)
            show(StreetNotice(text: "受付終了。残り\(n.waiting + n.washing)台を仕上げたら閉店します", positive: true))
            persistence.save(saveData)
        }
    }

    /// 残っている車を帰して今すぐ閉める。台数に応じて人気が下がる
    public func closeImmediately() {
        guard isClosing else { return }
        closeConfirmUntil = .distantPast
        let n = carsOnLot
        let before = popularity
        saveData.reviewPoints = max(0, saveData.reviewPoints - ShopRules.abruptClosePenalty(waiting: n.waiting, washing: n.washing))
        for c in saveData.queue { sceneController.street.customerGivesUp(c.id) }
        for (id, _) in incoming { sceneController.street.customerGivesUp(id) }
        for (bay, _) in bays { sendOff(bay: bay) }
        saveData.queue = []
        saveData.shop.bays = [:]
        incoming = [:]
        incomingCount = 0
        unplaced = []
        soundEngine.play(.leave, volume: 0.4)
        finishClosing()
        if popularity < before { show(StreetNotice(text: "お客さまを帰して閉店しました（人気 \(before) → \(popularity)）", positive: false)) }
    }

    private func finishClosing() {
        saveData.shop.isOpen = false
        saveData.shop.isClosing = false
        sceneController.street.setSign(.closed, animated: true)
        show(StreetNotice(text: "閉店しました。事務所で店づくりができます", positive: true))
        persistence.save(saveData)
    }

    private func closeIfDone() {
        guard isClosing, saveData.queue.isEmpty, bays.isEmpty, incoming.isEmpty, unplaced.isEmpty else { return }
        finishClosing()
    }

    // MARK: - 店の移動

    /// 出店済みの店へ移る
    public func travel(to tier: BayTier) {
        guard canManageShop, tier.rawValue <= saveData.bayLevel else { return }
        showMap = false
        guard tier != currentBayTier else { return }
        saveData.currentShop = tier.rawValue
        enterCurrentShop()
    }

    /// 新しい街に出店する
    @discardableResult
    public func openNewShop() -> Bool {
        guard canManageShop, saveData.currentShop == saveData.bayLevel, let r = currentBayTier.upgradeRequirement,
              unmetBayConditions().isEmpty, pay(r.cost) else { return false }
        saveData.bayLevel = min(BayTier.maxLevel, saveData.bayLevel + 1)
        saveData.currentShop = saveData.bayLevel
        saveData.prepareShop(saveData.bayLevel)
        showMap = false
        purchased()
        enterCurrentShop()
        return true
    }

    private func enterCurrentShop() {
        saveData.prepareShop(saveData.currentShop)
        unplaced = saveData.queue
        incoming = [:]
        incomingCount = 0
        activeBay = nil
        arrivalTimer = 1.5
        sceneController.removeAllCars()
        refreshShopScene()
        restoreBays()
        sceneController.setMode(.street)
        soundEngine.play(.carLeave, volume: 0.4)
        show(StreetNotice(text: "\(district.name)の店に着きました", positive: true))
        persistence.save(saveData)
    }

    // MARK: - 店頭

    public func callIn() {
        guard isOpen, callInCooldown <= 0 else { return }
        sceneController.street.cheer()
        soundEngine.playTapHaptic()
        callInCooldown = ShopRules.callInCooldown
        arrivalTimer = min(arrivalTimer, 0.3)
        show(StreetNotice(text: "いらっしゃいませー！ 手洗い洗車いかがですか！", positive: true))
    }

    /// チラシは閉店中に用意し、次の開店から効く
    public func buyFlyers() {
        guard canManageShop, !saveData.shop.flyerReady, saveData.flyerRemaining <= 0, pay(ShopRules.flyerCost) else { return }
        saveData.shop.flyerReady = true
        purchased()
    }

    /// 空いている（予約も無い）洗車スペース
    private func freeBay() -> Int? {
        let used = sceneController.street.occupiedSpots
        return (0..<bayCount).first { bays[$0] == nil && !used.contains(.bay($0)) && !sceneController.isBlocked(bay: $0) }
    }

    private func freeSlot() -> Int? {
        let used = sceneController.street.occupiedSpots
        return (0..<waitingCapacity).first { !used.contains(.slot($0)) }
    }

    /// 待ちスペースの車を洗車スペースへ案内する
    public func guide(_ id: UUID) {
        guard screenState == .street, let i = saveData.queue.firstIndex(where: { $0.id == id }), sceneController.street.isParked(id) else { return }
        guard let bay = freeBay() else {
            show(StreetNotice(text: "洗車スペースが空いていません", positive: false))
            soundEngine.playTapHaptic()
            return
        }
        let c = saveData.queue.remove(at: i)
        incoming[id] = Incoming(customer: c, spot: .bay(bay))
        sceneController.street.moveToBay(id, bay: bay, drivenByStaff: c.resting)
        if c.resting { show(StreetNotice(text: "スタッフが\(c.vehicle.name)を移動します", positive: true)) }
        soundEngine.playTapHaptic()
        soundEngine.play(.carArrive, volume: 0.4)
        persistence.save(saveData)
    }

    /// 洗車スペースの車に取りかかる
    public func enterBay(_ bay: Int) {
        guard screenState == .street || screenState == .washing, bays[bay] != nil else { return }
        guard sceneController.hasCar(bay: bay) else { return }
        soundEngine.playTapHaptic()
        persistActiveBay(force: true)
        activeBay = bay
        isAdvancingStage = false
        stageBannerText = nil
        if saveData.shop.bays[bay]?.started == false {
            saveData.shop.bays[bay]?.started = true
            saveData.shop.bays[bay]?.startPatience = saveData.shop.bays[bay]?.customer.patienceRatio ?? 1
        }
        sceneController.setMode(.bay, bay: bay)
        applyTool()
        lastMilestone = 0
        refreshProgress()
        screenState = .washing
        soundEngine.setStreetLevel(0.16)
        updateWashEnabled()
    }

    /// 洗車スペースの車に触れた
    public func touchBay(_ bay: Int) {
        guard screenState == .street else { return }
        enterBay(bay)
    }

    public func returnToStreet() {
        soundEngine.playTapHaptic()
        persistActiveBay(force: true)
        sceneController.washEnabled = false
        activeBay = nil
        sceneController.setMode(.street)
        soundEngine.setStreetLevel(0.4)
        screenState = .street
    }

    private func show(_ n: StreetNotice) {
        notice = n
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            if self?.notice == n { self?.notice = nil }
        }
    }

    // MARK: - 来店シミュレーション

    private var simulationRunning: Bool {
        (screenState == .street || screenState == .washing || screenState == .stageClear) && !showShopSheet && !showAlbumSheet && !showMap
    }

    /// 店の時間を進める
    func simulate(_ dt: Double) {
        if !unplaced.isEmpty {
            let used = sceneController.street.occupiedSpots
            let free = (0..<StreetLayout.slotX.count).first { !used.contains(.slot($0)) }
            if let free, sceneController.street.placeParked(unplaced[0], at: .slot(free)) { unplaced.removeFirst() }
        }
        guard simulationRunning else { return }

        if isOpen {
            arrivalTimer -= dt
            if arrivalTimer <= 0 { trySendCustomer() }
        }
        // 洗い始めた車の経過時間。手を離している間はゆっくり進む
        elapsedClock += dt
        if elapsedClock >= 0.25, !isAdvancingStage {
            for (bay, w) in bays where w.started && sceneController.hasCar(bay: bay) {
                saveData.shop.bays[bay]?.elapsed += (screenState == .washing && bay == activeBay) ? elapsedClock : elapsedClock * 0.3
            }
        }
        if elapsedClock >= 0.25 { elapsedClock = 0 }
        secondClock += dt
        if secondClock >= 1 {
            secondClock -= 1
            everySecond()
        }
    }

    private func trySendCustomer() {
        let interval = ShopRules.arrivalInterval(popularity: popularity, flyerActive: saveData.flyerRemaining > 0)
        arrivalTimer = interval * Double.random(in: 0.7...1.3)
        guard unplaced.isEmpty else { return }
        let spot: ParkingSpot
        if saveData.queue.isEmpty, let bay = freeBay() {
            spot = .bay(bay)
        } else if let slot = freeSlot() {
            spot = .slot(slot)
        } else {
            return
        }
        let c = ShopRules.makeCustomer(save: saveData, excludingVehicle: saveData.queue.last?.vehicleID)
        if sceneController.street.sendCustomer(c, to: spot) {
            incoming[c.id] = Incoming(customer: c, spot: spot)
            incomingCount = incoming.count
        } else {
            arrivalTimer = 0.5
        }
    }

    private func everySecond() {
        if callInCooldown > 0 { callInCooldown = max(0, callInCooldown - 1) }
        if isOpen, saveData.flyerRemaining > 0 { saveData.flyerRemaining = max(0, saveData.flyerRemaining - 1) }
        // 受付終了後に残ったお客さまは、洗い終わるまで待ってくれる
        guard !isClosing else { return }
        let rate = screenState == .washing ? 0.7 : 1.0

        var queue = saveData.queue
        for i in queue.indices { queue[i].patience -= rate }
        let gone = queue.filter { $0.patience <= 0 }
        queue.removeAll { $0.patience <= 0 }
        if queue != saveData.queue { saveData.queue = queue }
        for c in gone {
            sceneController.street.customerGivesUp(c.id)
            gaveUp(c)
        }
        for (bay, w) in bays where !w.started {
            saveData.shop.bays[bay]?.customer.patience -= rate
            guard w.customer.patience - rate <= 0, sceneController.hasCar(bay: bay) else { continue }
            saveData.shop.bays[bay] = nil
            sendOff(bay: bay)
            gaveUp(w.customer)
        }
    }

    private func gaveUp(_ c: Customer) {
        saveData.reviewPoints = max(0, saveData.reviewPoints - 0.8)
        soundEngine.play(.leave, volume: 0.4)
        show(StreetNotice(text: "\(c.vehicle.name) は待ちきれず帰ってしまった…", positive: false))
    }

    /// 洗車スペースの車を通りへ帰す
    private func sendOff(bay: Int) {
        if !sceneController.hasCar(bay: bay), let id = bays[bay]?.customer.id {
            // 洗車モデルに差し替わる前
            sceneController.removeCar(bay: bay)
            sceneController.street.customerGivesUp(id)
        } else {
            sceneController.driveAway(bay: bay)
        }
    }

    /// 車が到着した
    private func arrived(_ c: Customer, at spot: ParkingSpot) {
        switch spot {
        case .slot:
            saveData.queue.append(c)
            soundEngine.play(.doorChime, volume: screenState == .washing ? 0.25 : 0.42)
            announceRare(c)
            // 休憩室があれば、鍵を預けて休みに行く人もいる
            if saveData.itemLevel(.lounge) > 0, Double.random(in: 0..<1) < ShopRules.restChance(c.temperament) { rest(c.id) }
        case .bay(let bay):
            saveData.shop.bays[bay] = BayWash(customer: c)
            if let w = saveData.shop.bays[bay] {
                sceneController.loadCarInBackground(spec(w), bay: bay) { [weak self] in
                    self?.sceneController.street.takeCustomer(c.id)
                }
            }
            soundEngine.play(.doorChime, volume: screenState == .washing ? 0.25 : 0.42)
            announceRare(c)
        }
        persistence.save(saveData)
    }

    private func announceRare(_ c: Customer) {
        guard c.color.rarity > .common, !saveData.hasColor(c.color.id, vehicle: c.vehicleID) else { return }
        show(StreetNotice(text: "\(c.color.rarity.label)カラー「\(c.color.name)」が来店！", positive: true))
        soundEngine.play(.rare, volume: 0.35)
    }

    /// 運転手が鍵を預けて休憩室へ。着いたら待てる時間が延びる
    func rest(_ id: UUID) {
        guard let i = saveData.queue.firstIndex(where: { $0.id == id }), !saveData.queue[i].resting else { return }
        saveData.queue[i].resting = true
        sceneController.street.driverGoesToLounge(id, vehicleID: saveData.queue[i].vehicleID) { [weak self] in self?.settleInLounge(id) }
    }

    func settleInLounge(_ id: UUID) {
        guard let i = saveData.queue.firstIndex(where: { $0.id == id }) else { return }
        let boost = ShopRules.restPatienceBoost(level: saveData.itemLevel(.lounge))
        saveData.queue[i].patience *= boost
        saveData.queue[i].patienceMax *= boost
        show(StreetNotice(text: "運転手さんが休憩室でくつろいでいます", positive: true))
    }

    // MARK: - 洗車の操作

    public func selectCameraPreset(_ preset: WashSceneController.CameraPreset) {
        soundEngine.playTapHaptic()
        sceneController.setCameraPreset(preset)
    }

    public func triggerDirtRadar() {
        soundEngine.playTapHaptic()
        guard let mask = sceneController.maskBuffer else { return }
        nonisolated(unsafe) let buffer = mask
        buffer.triggerRadarPulse(for: currentStage, strength: 255)
        radarTimer?.invalidate()
        radarTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { timer in
            Task { @MainActor in
                if !buffer.fadeRadarPulse() { timer.invalidate() }
            }
        }
    }

    /// 途中で切り上げる。残した汚れは仕上がりに響く
    public func advanceStageManually() {
        guard !isAdvancingStage, screenState == .washing else { return }
        completeCurrentStage(early: true)
    }

    private func setStage(_ stage: WashStage) {
        guard let bay = activeBay else { return }
        saveData.shop.bays[bay]?.stage = stage
        lastMilestone = 0
        applyTool()
        refreshProgress()
    }

    private func applyTool() {
        let tool = currentStage.toolType
        let level = saveData.level(for: tool)
        sceneController.setStage(
            currentStage,
            radius: tool.brushRadiusMeters(level: level) * pow(currentVehicle.sizeFactor, 1.3),
            power: WashToolType.brushPower(for: level) * ShopRules.efficiency(condition: saveData.condition(for: tool))
        )
    }

    private func updateWashEnabled() {
        sceneController.washEnabled = screenState == .washing && current != nil && !isAdvancingStage
    }

    private func refreshProgress() {
        let raw = sceneController.maskBuffer?.stageProgress(for: currentStage) ?? 0
        stageProgress = min(1, raw / currentVehicle.reachableShare)
    }

    private func completeCurrentStage(early: Bool) {
        guard !isAdvancingStage, screenState == .washing, let bay = activeBay, let w = current else { return }
        isAdvancingStage = true
        updateWashEnabled()
        soundEngine.stopTool()

        refreshProgress()
        let stage = w.stage
        saveData.shop.bays[bay]?.stageFinish[stage.rawValue] = early ? min(1, stageProgress / stage.clearThreshold) : 1
        if !early {
            sceneController.maskBuffer?.snapCleanStage(stage)
            stageProgress = 1
        }
        let tool = stage.toolType
        saveData.toolCondition[tool.rawValue] = max(0, saveData.condition(for: tool) - ShopRules.wearPerStage(items: saveData.items))

        let list = w.customer.course.stages
        guard let i = list.firstIndex(of: stage), i + 1 < list.count else {
            finishWash(bay)
            return
        }
        // 途中で別の車へ移っても工程は進んでいる
        saveData.shop.bays[bay]?.stage = list[i + 1]
        soundEngine.play(.stageDone, volume: 0.45)
        soundEngine.success()
        let banner = "\(stage.emojiBadge) \(t(.stageComplete))"
        stageBannerText = banner
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
            guard let self else { return }
            self.isAdvancingStage = false
            if self.activeBay == bay, self.screenState == .washing {
                self.setStage(list[i + 1])
                self.updateWashEnabled()
                self.persistActiveBay(force: true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
                if self?.stageBannerText == banner { self?.stageBannerText = nil }
            }
        }
    }

    private func finishWash(_ bay: Int) {
        guard let w = bays[bay] else { return }
        let vehicle = w.customer.vehicle, color = w.customer.color
        let before = popularity
        let stars = expectedStars
        let percent = Int((w.finishScore * 100).rounded())
        let base = w.customer.estimatedPay
        let tip = ShopRules.tip(base: base, stars: stars, waxLevel: w.customer.course == .premium ? saveData.level(for: .waxPolisher) : 1)
        let multiplier = currentBayTier.rewardMultiplier
        let vending = saveData.itemLevel(.vending) > 0 ? 120 : 0
        let isNew = !saveData.hasColor(color.id, vehicle: vehicle.id)
        let discovery = isNew ? color.rarity.discoveryBonus : 0
        let total = Int((Double(base + tip) * multiplier).rounded()) + vending + discovery

        saveData.coinsYen = min(99_999_999, saveData.coinsYen + total)
        saveData.totalEarnedYen += total
        saveData.totalWashedCars += 1
        saveData.washedCounts[vehicle.id, default: 0] += 1
        saveData.bestCleanliness[vehicle.id] = max(saveData.bestCleanliness[vehicle.id] ?? 0, percent)
        if isNew { saveData.collectedColors[vehicle.id, default: []].append(color.id) }
        saveData.reviewPoints = max(0, min(
            ShopRules.reviewCap(bayLevel: saveData.currentShop),
            saveData.reviewPoints + ShopRules.reviewDelta(stars: stars)
        ))
        receipt = WashCompletionReceipt(
            vehicle: vehicle, color: color, course: w.customer.course, cleanlinessPercent: percent, basePay: base, tip: tip,
            vendingIncome: vending, discoveryBonus: discovery, bayMultiplier: multiplier, totalEarned: total,
            stars: stars, comment: Self.comment(stars: stars, finish: w.finishScore, late: w.elapsed > w.customer.targetSeconds),
            popularityBefore: before, popularityAfter: popularity, isNewColor: isNew
        )
        sceneController.spawnCompletionSparkles()
        sceneController.flashHeadlights()
        soundEngine.play(.finish, volume: 0.5)
        soundEngine.success()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            self?.soundEngine.play(isNew && color.rarity > .common ? .rare : .register, volume: 0.5)
        }
        // 支払い済みの車は、アプリを閉じてもやり直しにならない
        saveData.shop.bays[bay] = nil
        finished = (bay, w.customer)
        persistence.save(saveData)
        screenState = .stageClear
        isAdvancingStage = false
        updateWashEnabled()
    }

    private var finished: (bay: Int, customer: Customer)?

    private static func comment(stars: Int, finish: Double, late: Bool) -> String {
        switch stars {
        case 5: return ["新車みたい！友だちにも教えるよ！", "この仕上がりなら毎週来たい！", "ピッカピカ！大満足です！"].randomElement()!
        case 4: return late ? "きれいだけど、もう少し早いとうれしいな" : "きれいになった！また来るね"
        case 3: return finish < 0.95 ? "ちょっと洗い残しがあるかな…" : "うーん、ふつうかな"
        case 2: return finish < 0.9 ? "まだ汚れてるんだけど…？" : "だいぶ待たされたなぁ"
        default: return "これじゃ洗ってないのと同じだよ…"
        }
    }

    /// 納車して店頭へ戻る
    public func deliverCar() {
        guard screenState == .stageClear, let done = finished else { return }
        finished = nil
        receipt = nil
        stageBannerText = nil
        activeBay = nil
        soundEngine.playTapHaptic()
        let leave = { [weak self] in
            guard let self else { return }
            self.soundEngine.play(.carLeave, volume: 0.5)
            self.sceneController.driveAway(bay: done.bay)
        }
        if done.customer.resting {
            sceneController.street.driverReturns(vehicleID: done.customer.vehicleID, toBay: done.bay) { leave() }
        } else {
            leave()
        }
        sceneController.setMode(.street)
        soundEngine.setStreetLevel(0.4)
        screenState = .street
        closeIfDone()
    }

    // MARK: - 買い物

    private func pay(_ cost: Int) -> Bool {
        guard saveData.coinsYen >= cost else {
            soundEngine.playTapHaptic()
            insufficientCoinsBanner = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in self?.insufficientCoinsBanner = false }
            return false
        }
        saveData.coinsYen -= cost
        return true
    }

    public func toolUpgradeBlockedBy(_ tool: WashToolType) -> BayTier? {
        let need = WashToolType.requiredBay(forLevel: saveData.level(for: tool) + 1)
        return need > saveData.bayLevel ? BayTier(rawValue: need) : nil
    }

    @discardableResult
    public func upgradeTool(_ tool: WashToolType) -> Bool {
        let level = saveData.level(for: tool)
        guard canManageShop, let cost = WashToolType.upgradeCost(currentLevel: level), toolUpgradeBlockedBy(tool) == nil, pay(cost) else { return false }
        saveData.toolLevels[tool.rawValue] = level + 1
        saveData.toolCondition[tool.rawValue] = 1
        purchased()
        return true
    }

    @discardableResult
    public func buyItem(_ item: ShopItem) -> Bool {
        let level = saveData.itemLevel(item), shop = saveData.currentShop
        guard canManageShop, level < item.maxLevel(shop: shop), item.requiredBay <= shop, pay(item.cost(level: level, shop: shop)) else { return false }
        saveData.items[item.rawValue] = level + 1
        refreshShopScene()
        purchased()
        return true
    }

    public func maintenanceCost(_ tool: WashToolType) -> Int {
        ShopRules.maintenanceCost(condition: saveData.condition(for: tool), level: saveData.level(for: tool))
    }

    public var totalMaintenanceCost: Int { WashToolType.allCases.reduce(0) { $0 + maintenanceCost($1) } }

    public func maintainAllTools() {
        let cost = totalMaintenanceCost
        guard canManageShop, cost > 0, pay(cost) else { return }
        for tool in WashToolType.allCases { saveData.toolCondition[tool.rawValue] = 1 }
        purchased()
    }

    private func purchased() {
        persistence.save(saveData)
        soundEngine.play(.upgrade, volume: 0.5)
        soundEngine.thud()
    }

    public func unmetBayConditions() -> [String] {
        guard let r = currentBayTier.upgradeRequirement else { return [] }
        var out: [String] = []
        if saveData.totalWashedCars < r.cars { out.append("洗車台数") }
        if popularity < r.popularity { out.append("人気") }
        if saveData.collectedColorCount < r.colors { out.append("カラー図鑑") }
        return out
    }

    public func toggleSound() {
        saveData.soundEnabled.toggle()
        soundEngine.soundEnabled = saveData.soundEnabled
        soundEngine.playTapHaptic()
        persistence.save(saveData)
    }

    // MARK: - 図鑑

    public func openAlbumShowroom(_ vehicle: VehicleDefinition, color: PaintColor) {
        guard screenState == .street || screenState == .title else { return }
        soundEngine.playTapHaptic()
        showAlbumSheet = false
        showroomVehicle = vehicle
        showroomColor = color
        sceneController.loadCar(.init(vehicle: vehicle, color: color, seed: 1, clean: true), bay: WashSceneController.showroomBay)
        sceneController.setMode(.showroom)
        screenState = .showroom
    }

    public func closeShowroom() {
        soundEngine.playTapHaptic()
        showroomVehicle = nil
        showroomColor = nil
        sceneController.removeCar(bay: WashSceneController.showroomBay)
        sceneController.setMode(.street, bay: 0)
        screenState = .street
    }

    // MARK: - 保存

    private func persistActiveBay(force: Bool) {
        let now = Date()
        if !force && now.timeIntervalSince(lastSaveTime) < 4 { return }
        lastSaveTime = now
        guard screenState == .washing, let bay = activeBay, bays[bay] != nil, let m = sceneController.masks(bay: bay) else { return }
        saveData.shop.bays[bay]?.washMask = m.wash
        saveData.shop.bays[bay]?.polishMask = m.polish
        persistence.save(saveData)
    }

    private func popup(_ text: String, at point: CGPoint) {
        let p = FloatingPopup(text: text, position: CGPoint(x: point.x, y: point.y - 70), colorHex: "#FFD60A", isBig: false)
        floatingPopups.append(p)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.95) { [weak self] in self?.floatingPopups.removeAll { $0.id == p.id } }
    }

    // MARK: - 画面確認用の起動引数

    private func applyLaunchArguments() {
        let args = arguments
        guard let i = args.firstIndex(of: "-uiScreen"), i + 1 < args.count else { return }
        func value(_ key: String) -> String? {
            guard let k = args.firstIndex(of: key), k + 1 < args.count else { return nil }
            return args[k + 1]
        }
        if args.contains("-richCoins") { saveData.coinsYen = 3_328_500 }
        if let b = value("-bayLevel").flatMap({ Int($0) }) {
            saveData.bayLevel = max(1, min(BayTier.maxLevel, b))
            saveData.currentShop = saveData.bayLevel
        }
        saveData.shop.isOpen = args.contains("-open")
        if let p = value("-review").flatMap({ Double($0) }) { saveData.reviewPoints = p }
        if args.contains("-allItems") {
            for item in ShopItem.allCases { saveData.items[item.rawValue] = item.maxLevel(shop: saveData.currentShop) }
        }
        if args.contains("-someColors") {
            for v in VehicleCatalog.allVehicles.prefix(4) { saveData.collectedColors[v.id] = v.colors.prefix(3).map(\.id) }
            saveData.toolCondition = ["nozzle": 0.28, "scrubMitt": 0.6]
            saveData.totalWashedCars = 9
        }
        // ストア用スクリーンショット: 中盤まで遊んだ状態
        if args.contains("-storeDemo") {
            saveData.coinsYen = 128_450
            saveData.totalWashedCars = 87
            saveData.bayLevel = 4
            for (n, r) in [(1, 20.0), (2, 33), (3, 41), (4, 46)] {
                saveData.prepareShop(n)
                saveData.shops[n]?.reviewPoints = r
            }
            for (i, v) in VehicleCatalog.allVehicles.enumerated() {
                saveData.collectedColors[v.id] = v.colors.enumerated().filter { ($0.offset * 5 + i * 3) % 7 < 5 }.map(\.element.id)
                saveData.washedCounts[v.id] = 4 + i
            }
            for t in WashToolType.allCases { saveData.toolLevels[t.rawValue] = 3 }
        }
        refreshShopScene()

        let target = args[i + 1]
        if target == "title" { return }
        screenState = .street
        let course = value("-course").flatMap { WashCourse(rawValue: $0) } ?? .premium
        let v = VehicleCatalog.vehicle(for: value("-vehicle") ?? "01_kei_suv")
        let color = value("-color").map { v.color(for: $0) } ?? v.colors[0]
        switch target {
        case "shop": showShopSheet = true
        case "album": showAlbumSheet = true
        case "map": showMap = true
        case "washing", "clear":
            saveData.shop.isOpen = true
            refreshShopScene()
            let bay = min(bayCount - 1, value("-bay").flatMap { Int($0) } ?? 0)
            for b in 0..<bayCount where b == bay || args.contains("-fillBays") {
                let c = b == bay
                    ? Customer(vehicleID: v.id, colorID: color.id, course: course, dirt: .normal, mudSeed: 4242, patienceMax: 240)
                    : ShopRules.makeCustomer(save: saveData)
                saveData.shop.bays[b] = BayWash(customer: c)
                if let w = saveData.shop.bays[b] { sceneController.loadCar(spec(w), bay: b) }
            }
            enterBay(bay)
            if let s = value("-stage").flatMap({ Int($0) }), let st = WashStage(rawValue: s) {
                for prev in course.stages where prev.rawValue < st.rawValue { sceneController.maskBuffer?.snapCleanStage(prev) }
                setStage(st)
            }
            if target == "clear" {
                for st in course.stages { sceneController.maskBuffer?.snapCleanStage(st) }
                setStage(course.stages.last ?? .waxPolish)
                finishWash(bay)
            }
        default: break
        }
    }
}

// MARK: - WashSceneDelegate

extension GameViewModel: WashSceneDelegate {
    public func sceneTick(_ dt: Double) {
        soundEngine.tick(dt)
        simulate(dt)
    }

    public func sceneIsWashing(delta: Float, onCar: Bool, speed: Float, screenPoint: CGPoint) {
        guard screenState == .washing, !isAdvancingStage else { return }
        let working = delta > 0.02
        soundEngine.updateTool(stage: currentStage, onCar: onCar, speed: speed, working: working)

        // 進捗の集計は重いので間引く
        progressClock += 1
        guard working, progressClock.truncatingRemainder(dividingBy: 4) == 0 else { return }
        refreshProgress()
        let pct = Int(stageProgress / currentStage.clearThreshold * 100)
        if pct >= lastMilestone + 25, pct < 97 {
            lastMilestone = pct / 25 * 25
            popup(["キレイ！", "いい感じ！", "あと少し！"][min(2, max(0, lastMilestone / 25 - 1))], at: screenPoint)
        }
        if stageProgress >= currentStage.clearThreshold {
            completeCurrentStage(early: false)
        } else {
            persistActiveBay(force: false)
        }
    }

    public func sceneDidEndWashing() {
        soundEngine.stopTool()
        guard screenState == .washing, !isAdvancingStage, current != nil else { return }
        refreshProgress()
        if stageProgress >= currentStage.clearThreshold { completeCurrentStage(early: false) }
    }

    public func sceneDidTapProp(_ prop: StreetScene.Prop) { touch(prop) }

    public func sceneDidTapBay(_ bay: Int) { touchBay(bay) }

    /// 店先の物に触れた
    public func touch(_ prop: StreetScene.Prop) {
        guard screenState == .street else { return }
        switch prop {
        case .openSign: touchSign()
        case .staff: callIn()
        case .album:
            soundEngine.playTapHaptic()
            showAlbumSheet = true
        case .office:
            soundEngine.playTapHaptic()
            if canManageShop { showShopSheet = true } else {
                show(StreetNotice(text: "店づくりは閉店してから。入口の札に触れよう", positive: false))
            }
        }
    }

    public func openMap() {
        soundEngine.playTapHaptic()
        showMap = true
    }

    public func sceneDidTapCustomer(_ id: UUID) { guide(id) }

    public func sceneCustomerArrived(_ id: UUID, at spot: ParkingSpot) {
        guard let entry = incoming.removeValue(forKey: id) else { return }
        incomingCount = incoming.count
        arrived(entry.customer, at: spot)
    }

    public func scenePassby(heavy: Bool, pan: Float, distance: Float) {
        let now = CACurrentMediaTime()
        guard now - lastPassby > 1.1, screenState != .showroom else { return }
        lastPassby = now
        let base: Float = screenState == .washing || screenState == .stageClear ? 0.12 : 0.36
        let v = base * min(1, 9 / max(4, distance)) * Float.random(in: 0.75...1)
        let effect: ASMRSoundEngine.Effect = heavy ? .passbyTruck : (Bool.random() ? .passbyA : .passbyB)
        soundEngine.play(effect, volume: v, pan: pan * 0.8)
        if screenState == .street, Int.random(in: 0..<22) == 0 { soundEngine.play(.horn, volume: 0.10, pan: pan) }
    }
}

extension UIColor {
    convenience init?(hexString: String) {
        var cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else { return nil }
        self.init(
            red: CGFloat((value >> 16) & 0xFF) / 255.0, green: CGFloat((value >> 8) & 0xFF) / 255.0,
            blue: CGFloat(value & 0xFF) / 255.0, alpha: 1.0
        )
    }
}
