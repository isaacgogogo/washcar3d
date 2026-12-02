import XCTest
import SceneKit
@testable import CarWashGame

@MainActor
final class CarWashGameTests: XCTestCase {

    func testAllTenVehiclesLoadFromBundleWithWashableUVCoverage() throws {
        XCTAssertEqual(VehicleCatalog.allVehicles.count, 10)

        for vehicle in VehicleCatalog.allVehicles {
            let url = Bundle.main.url(
                forResource: vehicle.modelFileName,
                withExtension: "usdz",
                subdirectory: "Models"
            ) ?? Bundle.main.url(forResource: vehicle.modelFileName, withExtension: "usdz")

            let modelURL = try XCTUnwrap(url, "Missing USDZ for \(vehicle.modelFileName)")
            let scene = try SCNScene(url: modelURL, options: nil)
            let maskBuffer = try XCTUnwrap(WashMaskBuffer())

            maskBuffer.buildCoverage(from: scene, washableMaterials: VehicleCatalog.washableMaterials)
            XCTAssertGreaterThan(
                maskBuffer.activeIndices.count,
                400,
                "Expected > 400 washable UV texels for \(vehicle.modelFileName)"
            )
        }
    }

    func testSixStageManualWashProgressionAndMaskRestore() throws {
        let vehicle = try XCTUnwrap(VehicleCatalog.allVehicles.first)
        let url = try XCTUnwrap(
            Bundle.main.url(forResource: vehicle.modelFileName, withExtension: "usdz", subdirectory: "Models")
                ?? Bundle.main.url(forResource: vehicle.modelFileName, withExtension: "usdz")
        )
        let scene = try SCNScene(url: url, options: nil)
        let maskBuffer = try XCTUnwrap(WashMaskBuffer())
        maskBuffer.buildCoverage(from: scene, washableMaterials: VehicleCatalog.washableMaterials)
        maskBuffer.seedDirtyCar(seed: 42, dirtIntensity: 0.9)

        XCTAssertLessThan(maskBuffer.stageProgress(for: .preRinse), 0.15)

        // Snap clean across each sequential stage and verify subsequent stages reset to 0% done
        for stage in WashStage.allCases {
            maskBuffer.snapCleanStage(stage)
            XCTAssertEqual(maskBuffer.stageProgress(for: stage), 1.0, accuracy: 0.001, "Failed on stage \(stage)")
        }

        // Export & restore mid-wash session state
        maskBuffer.seedDirtyCar(seed: 777, dirtIntensity: 0.95)
        maskBuffer.snapCleanStage(.preRinse)
        let exported = maskBuffer.exportMasks()
        XCTAssertNotNil(exported.wash)
        XCTAssertNotNil(exported.polish)

        let restoredBuffer = try XCTUnwrap(WashMaskBuffer())
        restoredBuffer.buildCoverage(from: scene, washableMaterials: VehicleCatalog.washableMaterials)
        XCTAssertTrue(restoredBuffer.restoreMasks(wash: exported.wash, polish: exported.polish))
        XCTAssertEqual(restoredBuffer.stageProgress(for: .preRinse), 1.0, accuracy: 0.01)
    }

    func testBodyPaintVsGlassMaterialSeparation() throws {
        let controller = WashSceneController()
        let vehicle = try XCTUnwrap(VehicleCatalog.allVehicles.first)
        let red = PaintColor("t", "t", "#FF0000", .common)
        controller.loadCar(.init(vehicle: vehicle, color: red, seed: 99, clean: true), bay: 0)

        var foundBody = false
        var foundGlass = false
        controller.scene.rootNode.enumerateChildNodes { node, _ in
            guard let materials = node.geometry?.materials else { return }
            for mat in materials {
                if mat.name == "body_paint" {
                    foundBody = true
                    XCTAssertEqual(mat.diffuse.contents as? UIColor, UIColor(hexString: "#FF0000"))
                } else if mat.name == VehicleCatalog.glassMaterialName {
                    foundGlass = true
                    XCTAssertNotEqual(mat.diffuse.contents as? UIColor, UIColor(hexString: "#FF0000"))
                }
            }
        }
        XCTAssertTrue(foundBody, "Expected body_paint material on \(vehicle.modelFileName)")
        XCTAssertTrue(foundGlass, "Expected window_glass material on \(vehicle.modelFileName)")
    }

    private func makeStore(_ body: (inout GameSaveData) -> Void = { _ in }) throws -> (GamePersistenceStore, () -> Void) {
        let suite = "com.pikawash.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let store = GamePersistenceStore(defaults: defaults, key: "save")
        var save = GameSaveData.defaultSave()
        body(&save)
        store.save(save)
        return (store, { defaults.removePersistentDomain(forName: suite) })
    }

    func testVisitorsDependOnShopRankAndPopularity() {
        XCTAssertTrue(VehicleCatalog.allVehicles.allSatisfy { !$0.isFutureIAPVehicle })
        XCTAssertEqual(Set(ShopRules.eligibleVehicles(bayLevel: 1, popularity: 100).map(\.id)), ["01_kei_suv", "02_kei_van", "07_garbage_truck"])
        XCTAssertEqual(ShopRules.eligibleVehicles(bayLevel: 4, popularity: 0).count, 2, "人気が無ければ店が大きくても来ない")
        XCTAssertEqual(ShopRules.eligibleVehicles(bayLevel: 4, popularity: 100).count, 7)
        XCTAssertLessThan(
            ShopRules.arrivalInterval(popularity: 90, flyerActive: false), ShopRules.arrivalInterval(popularity: 5, flyerActive: false)
        )
        XCTAssertLessThan(
            ShopRules.arrivalInterval(popularity: 5, flyerActive: true), ShopRules.arrivalInterval(popularity: 5, flyerActive: false)
        )
        // 各ランクの条件は、その時点で買える看板と口コミ上限で必ず届く
        for tier in BayTier.allCases {
            guard let r = tier.upgradeRequirement else { continue }
            let ads = ShopItem.allCases.filter { $0.requiredBay <= tier.rawValue }.reduce(0) { $0 + $1.popularity * $1.maxLevel(shop: tier.rawValue) }
            XCTAssertGreaterThanOrEqual(Int(ShopRules.reviewCap(bayLevel: tier.rawValue)) + ads, r.popularity)
            let colors = VehicleCatalog.allVehicles.filter { $0.minBayLevel <= tier.rawValue }.reduce(0) { $0 + $1.colors.count }
            XCTAssertGreaterThan(colors, r.colors + 2)
        }
    }

    func testOneWashIsNotEnoughForAnyUpgrade() throws {
        let best = VehicleCatalog.allVehicles.filter { $0.minBayLevel == 1 }.map(\.baseRewardYen).max()!
        let pay = Double(best) * WashCourse.premium.payMultiplier * DirtLevel.muddy.payMultiplier
        let richest = 500 + Int(pay * 1.25) + PaintRarity.legend.discoveryBonus
        XCTAssertLessThan(richest, try XCTUnwrap(BayTier.streetCorner.upgradeRequirement).cost / 3)
        XCTAssertGreaterThan(try XCTUnwrap(WashToolType.upgradeCost(currentLevel: 1)), Int(pay))

        // 資金だけ足りても、台数・人気・図鑑の条件が揃うまで上がらない
        let (store, cleanup) = try makeStore { $0.coinsYen = 900_000 }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        XCTAssertFalse(vm.openNewShop())
        XCTAssertEqual(vm.saveData.coinsYen, 900_000)
        vm.saveData.totalWashedCars = 12
        vm.saveData.reviewPoints = 20
        vm.saveData.collectedColors = ["01_kei_suv": ["std", "white", "sky", "beige"]]
        XCTAssertTrue(vm.openNewShop())
        XCTAssertEqual(vm.saveData.bayLevel, 2)

        XCTAssertTrue(vm.upgradeTool(.nozzle))
        XCTAssertTrue(vm.upgradeTool(.nozzle))
        XCTAssertFalse(vm.upgradeTool(.nozzle), "Lv.4 には店舗ランク3が必要")
        XCTAssertEqual(store.load().level(for: .nozzle), 3)
    }

    func testBillboardsRaisePopularityAndAreLimited() throws {
        let (store, cleanup) = try makeStore { $0.coinsYen = 100_000 }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        let before = vm.popularity
        XCTAssertTrue(vm.buyItem(.standSign))
        XCTAssertEqual(vm.popularity, before + ShopItem.standSign.popularity)
        XCTAssertFalse(vm.buyItem(.standSign), "上限を超えて買えない")
        XCTAssertFalse(vm.buyItem(.neonSign), "店舗ランク不足")
    }

    func testReviewsFollowFinishAndSpeed() {
        XCTAssertEqual(ShopRules.reviewStars(finish: 1, washSeconds: 60, targetSeconds: 170, patienceRatio: 0.9), 5)
        XCTAssertLessThanOrEqual(ShopRules.reviewStars(finish: 0.88, washSeconds: 60, targetSeconds: 170, patienceRatio: 0.9), 3)
        XCTAssertLessThan(
            ShopRules.reviewStars(finish: 1, washSeconds: 400, targetSeconds: 170, patienceRatio: 0.9),
            ShopRules.reviewStars(finish: 1, washSeconds: 60, targetSeconds: 170, patienceRatio: 0.9)
        )
        XCTAssertGreaterThan(ShopRules.reviewDelta(stars: 5), 0)
        XCTAssertLessThan(ShopRules.reviewDelta(stars: 1), 0)
    }

    func testToolWearNeverBreaksATool() {
        XCTAssertEqual(ShopRules.efficiency(condition: 1), 1)
        XCTAssertEqual(ShopRules.efficiency(condition: 0.4), 1)
        XCTAssertEqual(ShopRules.efficiency(condition: 0), 0.65, accuracy: 0.001)
        XCTAssertEqual(ShopRules.maintenanceCost(condition: 1, level: 3), 0)
    }

    func testRareColorsAppearButCommonDominates() {
        let v = VehicleCatalog.vehicle(for: "01_kei_suv")
        var counts: [PaintRarity: Int] = [:]
        for _ in 0..<4000 { counts[ShopRules.pickColor(for: v, popularity: 10, luckyCat: false).rarity, default: 0] += 1 }
        XCTAssertGreaterThan(counts[.common] ?? 0, 3000)
        XCTAssertGreaterThan(counts[.rare] ?? 0, 100)
        XCTAssertGreaterThan(counts[.legend] ?? 0, 5)
        for v in VehicleCatalog.allVehicles { XCTAssertEqual(Set(v.colors.map(\.id)).count, v.colors.count) }
    }

    func testOldSaveKeepsProgress() throws {
        let old = """
        {"coinsYen":7777,"bayLevel":2,"toolLevels":{"nozzle":3},"washedCounts":{"01_kei_suv":4},"bestCleanliness":{},
         "totalWashedCars":4,"totalEarnedYen":9000,"soundEnabled":false,"hapticsEnabled":true,
         "items":{"standSign":1},"reviewPoints":6.5,
         "activeSession":{"vehicleID":"01_kei_suv","stageRawValue":2,"mudSeed":5,"isSpecialVIPGuest":false}}
        """
        let save = try JSONDecoder().decode(GameSaveData.self, from: Data(old.utf8))
        XCTAssertEqual(save.coinsYen, 7777)
        XCTAssertEqual(save.bayLevel, 2)
        XCTAssertEqual(save.level(for: .nozzle), 3)
        XCTAssertFalse(save.soundEnabled)
        XCTAssertEqual(save.currentShop, 2)
        XCTAssertEqual(save.itemLevel(.standSign), 1)
        XCTAssertEqual(save.reviewPoints, 6.5)
        XCTAssertTrue(save.shop.bays.isEmpty, "さらに古い形式の途中洗車は引き継がない")
        XCTAssertEqual(try JSONDecoder().decode(GameSaveData.self, from: JSONEncoder().encode(save)), save)
    }

    /// 指を離したら、噴射も洗浄も必ず止まる
    func testSprayStopsTheMomentFingerLifts() async throws {
        let controller = WashSceneController()
        let view = WashTouchView(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        let host = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: host)
        window.addSubview(view)
        window.isHidden = false
        defer { window.isHidden = true }
        controller.attach(to: view)
        let v = VehicleCatalog.allVehicles[0]
        controller.loadCar(.init(vehicle: v, color: v.colors[0], seed: 7), bay: 0)
        controller.setMode(.bay, bay: 0)
        controller.setStage(.preRinse, radius: 0.3, power: 1)
        controller.washEnabled = true
        for _ in 0..<200 { controller.step(0.033) }
        try await Task.sleep(nanoseconds: 800_000_000)
        controller.touchBegan(at: CGPoint(x: 196, y: 426))
        XCTAssertTrue(controller.isToolRunning)
        for _ in 0..<15 { controller.step(0.033) }
        XCTAssertTrue(Self.emitting(controller))
        let mid = try XCTUnwrap(controller.maskBuffer).washBytes
        controller.touchEnded(at: CGPoint(x: 196, y: 426))
        XCTAssertFalse(controller.isToolRunning)
        XCTAssertFalse(Self.emitting(controller))
        for _ in 0..<10 { controller.step(0.033) }
        XCTAssertEqual(try XCTUnwrap(controller.maskBuffer).washBytes, mid)
        XCTAssertFalse(Self.emitting(controller))

        // 2本指・割り込み・工程切り替えでも止まる
        for stop in [{ controller.multiTouch(dx: 0, dy: 0, scale: 1) }, { controller.cancelTouch() }, { controller.washEnabled = false }] {
            controller.washEnabled = true
            controller.cancelTouch()
            controller.touchBegan(at: CGPoint(x: 196, y: 426))
            controller.step(0.033)
            stop()
            XCTAssertFalse(controller.isToolRunning)
            XCTAssertFalse(Self.emitting(controller))
        }
    }

    private static func emitting(_ c: WashSceneController) -> Bool {
        var on = false
        c.scene.rootNode.childNode(withName: "ToolRig", recursively: false)?.enumerateHierarchy { n, _ in
            if n.particleSystems?.contains(where: { $0.birthRate > 0 }) == true { on = true }
        }
        return on
    }

    /// どの車も、見える範囲をなぞるだけで全工程の合格ラインに届く
    func testEveryVehicleCanBeFullyWashedFromOutside() throws {
        for vehicle in VehicleCatalog.allVehicles {
            let url = try XCTUnwrap(WashSceneController.resolveModelURL(for: vehicle.modelFileName))
            let scene = try SCNScene(url: url, options: nil)
            let buffer = try XCTUnwrap(WashMaskBuffer())
            buffer.buildCoverage(from: scene, washableMaterials: VehicleCatalog.washableMaterials)
            buffer.seedDirtyCar(seed: 11, dirtIntensity: 1.25)
            let (lo, hi) = scene.rootNode.boundingBox
            let center = SIMD3<Float>((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, (lo.z + hi.z) / 2)
            // プレイヤーの視点と同じ、水平〜上方だけから見る
            for yaw in stride(from: Float(0), to: 2 * .pi, by: .pi / 6) {
                for pitch: Float in [0.08, 0.4, 0.9, 1.2] {
                    let dir = SIMD3<Float>(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
                    let right = simd_normalize(simd_cross(SIMD3(0, 1, 0), dir)), up = simd_cross(dir, right)
                    for gx in stride(from: Float(-3.6), through: 3.6, by: 0.16) {
                        for gy in stride(from: Float(-2.2), through: 2.2, by: 0.16) {
                            let o = center + right * gx + up * gy
                            let hits = scene.rootNode.hitTestWithSegment(
                                from: SCNVector3(o + dir * 8), to: SCNVector3(o - dir * 8),
                                options: [SCNHitTestOption.searchMode.rawValue: SCNHitTestSearchMode.closest.rawValue]
                            )
                            guard let h = hits.first, let mats = h.node.geometry?.materials,
                                  VehicleCatalog.washableMaterials.contains(mats[h.geometryIndex % mats.count].name ?? "") else { continue }
                            buffer.applyBrush(at: h.simdWorldCoordinates, stage: .preRinse, radius: 0.17, amount: 1)
                        }
                    }
                }
            }
            let reach = buffer.stageProgress(for: .preRinse)
            print("REACH \(vehicle.id) \(reach) score=\(buffer.scoreIndices.count) active=\(buffer.activeIndices.count)")
            XCTAssertGreaterThan(reach, 0.95, "\(vehicle.id) に手の届かない面が多すぎる")
        }
    }

    func testPowerRinseNoArithmeticOverflowAndNaNSafety() throws {
        let vehicle = try XCTUnwrap(VehicleCatalog.allVehicles.first)
        let url = try XCTUnwrap(
            Bundle.main.url(forResource: vehicle.modelFileName, withExtension: "usdz", subdirectory: "Models")
                ?? Bundle.main.url(forResource: vehicle.modelFileName, withExtension: "usdz")
        )
        let scene = try SCNScene(url: url, options: nil)
        let maskBuffer = try XCTUnwrap(WashMaskBuffer())
        maskBuffer.buildCoverage(from: scene, washableMaterials: VehicleCatalog.washableMaterials)
        maskBuffer.seedDirtyCar(seed: 123, dirtIntensity: 1.0)
        // Saturate foam on top of heavy mud, then rinse with high power (reproduces old UInt8 sum > 255 crash)
        for stage in [WashStage.snowFoam, .powerRinse] {
            for x in stride(from: Float(-1.2), through: 1.2, by: 0.2) {
                for y in stride(from: Float(0), through: 2, by: 0.2) {
                    for z in stride(from: Float(-2.2), through: 2.2, by: 0.2) {
                        let r = maskBuffer.applyBrush(at: SIMD3(x, y, z), stage: stage, radius: 0.4, amount: 1.6)
                        XCTAssertGreaterThanOrEqual(r.intensityDelta, 0)
                    }
                }
            }
        }
        XCTAssertGreaterThan(maskBuffer.stageProgress(for: .powerRinse), 0.9)

        XCTAssertFalse(maskBuffer.applyBrush(at: SIMD3(.nan, 0, 0), stage: .powerRinse, radius: 0.1, amount: 1).painted)
        XCTAssertFalse(maskBuffer.applyBrush(at: SIMD3(.infinity, 0, 0), stage: .preRinse, radius: 0, amount: 1).painted)
    }

    private func settle(_ vm: GameViewModel, frames: Int = 900, until done: () -> Bool) async throws {
        for i in 0..<frames where !done() {
            vm.sceneController.step(0.033)
            if i % 6 == 0 { try await Task.sleep(nanoseconds: 20_000_000) }
        }
    }

    /// 待ち → 案内 → 洗車 → 納車。売上と図鑑登録は洗い終えた時だけ
    func testWholeVisitFromWaitingToDelivery() async throws {
        let guest = Customer(vehicleID: "01_kei_suv", colorID: "sky", course: .quick, dirt: .normal, patienceMax: 2400)
        let (store, cleanup) = try makeStore { $0.queue = [guest]; $0.shop.isOpen = true; $0.items = ["parking": 1] }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.attachSceneView(WashTouchView(frame: CGRect(x: 0, y: 0, width: 393, height: 852)))
        vm.enterStreet()
        let coins = vm.saveData.coinsYen
        try await settle(vm) { vm.isReady(guest) }
        XCTAssertTrue(vm.isReady(guest), "セーブされた待ち客が店先に並ぶ")

        vm.guide(guest.id)
        XCTAssertTrue(vm.saveData.queue.isEmpty)
        try await settle(vm) { vm.sceneController.hasCar(bay: 0) && vm.bays[0]?.customer.id == guest.id }
        XCTAssertEqual(vm.bays[0]?.customer.id, guest.id, "洗車スペースに入る")

        vm.enterBay(0)
        XCTAssertEqual(vm.screenState, .washing)
        for (i, stage) in WashCourse.quick.stages.enumerated() {
            XCTAssertEqual(vm.currentStage, stage)
            XCTAssertEqual(vm.saveData.coinsYen, coins, "洗車中は売上が入らない")
            vm.advanceStageManually()
            if i == 0 { try await Task.sleep(nanoseconds: 700_000_000) }
        }
        XCTAssertEqual(vm.screenState, .stageClear)
        let receipt = try XCTUnwrap(vm.receipt)
        XCTAssertGreaterThan(vm.saveData.coinsYen, coins)
        XCTAssertTrue(receipt.isNewColor)
        XCTAssertLessThan(receipt.stars, 5, "洗わずに切り上げたら満点にならない")
        XCTAssertLessThan(vm.saveData.condition(for: .nozzle), 1)

        vm.deliverCar()
        XCTAssertEqual(vm.screenState, .street)
        XCTAssertTrue(vm.bays.isEmpty)
        try await settle(vm) { !vm.sceneController.isBlocked(bay: 0) }
        XCTAssertFalse(vm.sceneController.isBlocked(bay: 0), "車が通りへ出ていく")
    }

    /// 2台を行き来しても、それぞれの汚れと工程が保たれる
    func testTwoCarsWashedSideBySideKeepTheirOwnState() async throws {
        func guest(_ v: String) -> Customer { Customer(vehicleID: v, colorID: "std", course: .shampoo, dirt: .normal, patienceMax: 2400) }
        let (store, cleanup) = try makeStore {
            $0.shop.isOpen = true
            $0.items = ["washBay": 1]
            $0.shop.bays = [0: BayWash(customer: guest("01_kei_suv")), 1: BayWash(customer: guest("02_kei_van"))]
        }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.attachSceneView(WashTouchView(frame: CGRect(x: 0, y: 0, width: 393, height: 852)))
        vm.enterStreet()
        try await settle(vm) { vm.sceneController.hasCar(bay: 0) && vm.sceneController.hasCar(bay: 1) }

        vm.enterBay(0)
        let first = try XCTUnwrap(vm.sceneController.maskBuffer)
        first.snapCleanStage(.preRinse)
        vm.advanceStageManually()
        try await Task.sleep(nanoseconds: 700_000_000)
        XCTAssertEqual(vm.currentStage, .snowFoam)

        vm.enterBay(1)
        XCTAssertEqual(vm.currentStage, .preRinse)
        XCTAssertFalse(vm.sceneController.maskBuffer === first)
        XCTAssertLessThan(vm.stageProgress, 0.2)
        XCTAssertEqual(vm.currentVehicle.id, "02_kei_van")

        vm.enterBay(0)
        XCTAssertEqual(vm.currentStage, .snowFoam)
        XCTAssertTrue(vm.sceneController.maskBuffer === first)
        XCTAssertEqual(store.load().shop.bays.count, 2)
    }

    func testImpatientCustomerLeaves() async throws {
        let guest = Customer(vehicleID: "02_kei_van", colorID: "std", course: .quick, dirt: .light, patienceMax: 240, patience: 2)
        let (store, cleanup) = try makeStore { $0.queue = [guest]; $0.reviewPoints = 10; $0.shop.isOpen = true; $0.items = ["parking": 1] }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.attachSceneView(WashTouchView(frame: CGRect(x: 0, y: 0, width: 393, height: 852)))
        try await settle(vm) { vm.isReady(guest) }
        vm.enterStreet()
        for _ in 0..<5 { vm.simulate(1) }
        XCTAssertFalse(vm.saveData.queue.contains { $0.id == guest.id })
        XCTAssertLessThan(vm.saveData.reviewPoints, 10)
    }

    func testBaysAndWaitingSlotsStartSmallAndDifferByShop() throws {
        for shop in 1...4 {
            XCTAssertEqual(ShopRules.waitingSlots(shop: shop, items: [:]), 0)
            XCTAssertEqual(ShopRules.washBays(shop: shop, items: [:]), 1)
            XCTAssertLessThanOrEqual(ShopItem.washBay.maxLevel(shop: shop) + 1, StreetLayout.bayX.count)
            XCTAssertLessThanOrEqual(ShopItem.parking.maxLevel(shop: shop), StreetLayout.slotX.count)
        }
        XCTAssertEqual(Set((1...4).map { ShopItem.washBay.maxLevel(shop: $0) }).count, 4)
        XCTAssertEqual(Set((1...4).map { ShopItem.parking.maxLevel(shop: $0) }).count, 4)

        let (store, cleanup) = try makeStore { $0.coinsYen = 1_000_000 }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        XCTAssertTrue(vm.buyItem(.washBay))
        XCTAssertFalse(vm.buyItem(.washBay), "下町は2台まで")
        XCTAssertEqual(vm.bayCount, 2)
        XCTAssertTrue(vm.buyItem(.parking))
        XCTAssertTrue(vm.buyItem(.parking))
        XCTAssertFalse(vm.buyItem(.parking))
        XCTAssertEqual(vm.waitingCapacity, 2)
    }

    func testEachShopHasItsOwnExclusiveCar() {
        XCTAssertEqual(Set(VehicleCatalog.allVehicles.compactMap(\.exclusiveShop)), [1, 2, 3, 4])
        for v in VehicleCatalog.allVehicles {
            guard let home = v.exclusiveShop else { continue }
            for shop in 1...4 {
                XCTAssertEqual(ShopRules.eligibleVehicles(bayLevel: shop, popularity: 100).contains { $0.id == v.id }, shop == home)
            }
        }
    }

    /// 店から出る車も入る車も、通りの車と重ならない
    func testCarsLeavingTheShopNeverOverlapTraffic() async throws {
        let (store, cleanup) = try makeStore {
            $0.shop.isOpen = true
            $0.items = ["washBay": 1, "parking": 2]
            $0.reviewPoints = 20
        }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.attachSceneView(WashTouchView(frame: CGRect(x: 0, y: 0, width: 393, height: 852)))
        vm.enterStreet()
        var left = 0, worst: Float = 0, cooldown = 0, waiting: [ObjectIdentifier: Int] = [:], longest = 0
        for frame in 0..<14000 {
            vm.sceneController.step(0.033)
            if frame % 10 == 0 { try await Task.sleep(nanoseconds: 4_000_000) }
            cooldown -= 1
            // 洗い終えたことにして次々に送り出す
            if cooldown <= 0, let bay = vm.bays.keys.sorted().first(where: { vm.sceneController.hasCar(bay: $0) }) {
                vm.saveData.shop.bays[bay] = nil
                vm.sceneController.driveAway(bay: bay)
                left += 1
                cooldown = 60
            }
            let out = vm.sceneController.street.leavingIDs
            waiting = waiting.filter { out.contains($0.key) }
            for id in out {
                waiting[id, default: frame] = waiting[id] ?? frame
                longest = max(longest, frame - (waiting[id] ?? frame))
            }
            if let c = vm.saveData.queue.first, frame % 120 == 0 { vm.guide(c.id) }

            let boxes = vm.sceneController.street.footprints
            for a in boxes where a.inLane {
                for b in boxes where b.id != a.id && !(b.inLane && b.id < a.id) { worst = max(worst, Self.penetration(a, b)) }
            }
        }
        XCTAssertGreaterThanOrEqual(left, 4, "出庫が滞らない")
        XCTAssertLessThan(Float(longest) * 0.033, 60, "出庫待ちが長すぎる（にらみ合い）")
        XCTAssertLessThan(worst, 0.25, "車どうしが重なった（\(worst)m）")
    }

    private static func penetration(
        _ a: (id: ObjectIdentifier, center: SIMD2<Float>, yaw: Float, halfLength: Float, inLane: Bool),
        _ b: (id: ObjectIdentifier, center: SIMD2<Float>, yaw: Float, halfLength: Float, inLane: Bool)
    ) -> Float {
        func axes(_ yaw: Float) -> [SIMD2<Float>] { [SIMD2(sin(yaw), cos(yaw)), SIMD2(cos(yaw), -sin(yaw))] }
        let d = b.center - a.center
        let ax = axes(a.yaw), bx = axes(b.yaw)
        var depth: Float = .infinity
        for n in ax + bx {
            let ra = abs(simd_dot(ax[0], n)) * a.halfLength + abs(simd_dot(ax[1], n)) * 0.9
            let rb = abs(simd_dot(bx[0], n)) * b.halfLength + abs(simd_dot(bx[1], n)) * 0.9
            depth = min(depth, ra + rb - abs(simd_dot(d, n)))
        }
        return max(0, depth)
    }

    func testEmergencyVehiclesHaveVeryShortPatience() {
        for id in ["04_fire_truck", "05_ambulance", "06_police_patrol"] {
            XCTAssertEqual(Temperament.random(for: id), .emergency)
        }
        XCTAssertLessThan(Temperament.emergency.seconds.upperBound, Temperament.hasty.seconds.lowerBound)
        for _ in 0..<200 { XCTAssertNotEqual(Temperament.random(for: "01_kei_suv"), .emergency) }
        let looks = VehicleCatalog.allVehicles.map { StreetScene.driverLook(for: $0.id) }
        XCTAssertEqual(Set(looks.map { "\($0.top)\($0.hat)\($0.accent ?? "")" }).count, 10, "運転手の服装は車ごとに違う")
    }

    func testLoungeExtendsPatience() throws {
        let guest = Customer(vehicleID: "01_kei_suv", colorID: "std", course: .quick, dirt: .light, patienceMax: 100)
        let (store, cleanup) = try makeStore { $0.queue = [guest]; $0.shop.isOpen = true; $0.items = ["parking": 1, "lounge": 1] }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.rest(guest.id)
        XCTAssertTrue(vm.saveData.queue[0].resting)
        vm.settleInLounge(guest.id)
        XCTAssertEqual(vm.saveData.queue[0].patience, 160, accuracy: 0.01)
        XCTAssertEqual(ShopItem.lounge.maxLevel(shop: 1), 3)
        XCTAssertLessThan(ShopRules.restPatienceBoost(level: 1), ShopRules.restPatienceBoost(level: 2))
        XCTAssertLessThan(ShopRules.restPatienceBoost(level: 2), ShopRules.restPatienceBoost(level: 3))
    }

    /// 閉店の札: まず受付終了。残った車は待ち続け、全部終わると閉まる
    func testClosingWaitsForRemainingCarsThenCloses() async throws {
        let waiting = Customer(vehicleID: "01_kei_suv", colorID: "std", course: .quick, dirt: .light, patienceMax: 100, patience: 50)
        let inBay = Customer(vehicleID: "02_kei_van", colorID: "std", course: .quick, dirt: .light, patienceMax: 100)
        let (store, cleanup) = try makeStore {
            $0.queue = [waiting]
            $0.shop.isOpen = true
            $0.items = ["parking": 1]
            $0.shop.bays = [0: BayWash(customer: inBay)]
        }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.attachSceneView(WashTouchView(frame: CGRect(x: 0, y: 0, width: 393, height: 852)))
        vm.enterStreet()
        try await settle(vm) { vm.sceneController.hasCar(bay: 0) && vm.isReady(waiting) }
        vm.touchSign()
        XCTAssertTrue(vm.isClosing)
        XCTAssertFalse(vm.canManageShop)
        for _ in 0..<80 { vm.simulate(1) }
        XCTAssertEqual(vm.saveData.queue.map(\.id), [waiting.id], "受付終了後は待ち続け、新しい客は来ない")

        for id in [inBay.id, waiting.id] {
            if vm.bays.isEmpty {
                vm.guide(waiting.id)
                try await settle(vm) { vm.bays[0]?.customer.id == id && vm.sceneController.hasCar(bay: 0) }
            }
            XCTAssertEqual(vm.bays[0]?.customer.id, id)
            vm.enterBay(0)
            vm.advanceStageManually()
            try await Task.sleep(nanoseconds: 700_000_000)
            vm.advanceStageManually()
            XCTAssertEqual(vm.screenState, .stageClear)
            vm.deliverCar()
            try await settle(vm) { !vm.sceneController.isBlocked(bay: 0) }
        }
        XCTAssertTrue(vm.isClosed, "最後の1台を見送ったら閉店")
        XCTAssertTrue(vm.canManageShop)
    }

    func testImmediateCloseCostsPopularityByCarCount() throws {
        func guest() -> Customer { Customer(vehicleID: "01_kei_suv", colorID: "std", course: .quick, dirt: .light, patienceMax: 100) }
        let (store, cleanup) = try makeStore {
            $0.queue = [guest(), guest()]
            $0.shop.isOpen = true
            $0.reviewPoints = 15
            var w = BayWash(customer: guest())
            w.started = true
            $0.shop.bays = [0: w]
        }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.enterStreet()
        vm.touchSign()
        XCTAssertTrue(vm.isClosing)
        vm.touchSign()
        XCTAssertTrue(vm.isClosing, "即閉店は確認してから")
        vm.touchSign()
        XCTAssertTrue(vm.isClosed)
        XCTAssertTrue(vm.bays.isEmpty && vm.saveData.queue.isEmpty)
        XCTAssertEqual(vm.saveData.reviewPoints, 15 - 2 * 0.8 - 2.0, accuracy: 0.001)
    }

    /// 看板・人気は店ごとに別、道具と所持金は共通。閉店すれば前の店へ戻れる
    func testShopsAreIndependentAndSwitchable() throws {
        let (store, cleanup) = try makeStore {
            $0.coinsYen = 300_000
            $0.totalWashedCars = 20
            $0.collectedColors = ["01_kei_suv": ["std", "white", "sky", "beige"]]
            $0.reviewPoints = 22
        }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.enterStreet()
        XCTAssertTrue(vm.buyItem(.standSign))
        XCTAssertTrue(vm.upgradeTool(.nozzle))
        let firstPopularity = vm.popularity
        XCTAssertTrue(vm.openNewShop())
        XCTAssertEqual(vm.currentBayTier, .coveredStall)
        XCTAssertEqual(vm.saveData.itemLevel(.standSign), 0, "看板は前の店に置いたまま")
        XCTAssertLessThan(vm.popularity, firstPopularity)
        XCTAssertEqual(vm.saveData.level(for: .nozzle), 2, "道具は持ち運べる")

        XCTAssertEqual(vm.popularity, 0, "新しい店の人気はゼロから")
        XCTAssertEqual(ShopRules.popularity(vm.saveData, shop: 1), firstPopularity, "前の店の人気はそのまま")

        vm.openShop()
        vm.travel(to: .streetCorner)
        XCTAssertEqual(vm.currentBayTier, .coveredStall, "営業中は移動できない")
        vm.closeShop()
        XCTAssertTrue(vm.isClosed, "車がいなければすぐ閉まる")
        vm.travel(to: .streetCorner)
        XCTAssertEqual(vm.currentBayTier, .streetCorner)
        XCTAssertEqual(vm.saveData.itemLevel(.standSign), 1)
        XCTAssertEqual(vm.popularity, firstPopularity)
        vm.travel(to: .neonWashBay)
        XCTAssertEqual(vm.currentBayTier, .streetCorner, "未出店の街へは行けない")
        XCTAssertEqual(store.load().shops.count, 2)
    }

    func testShoppingOnlyWhileClosedAndFlyersStartOnOpening() throws {
        let (store, cleanup) = try makeStore { $0.coinsYen = 100_000 }
        defer { cleanup() }
        let vm = GameViewModel(persistence: store)
        vm.enterStreet()
        vm.buyFlyers()
        XCTAssertTrue(vm.saveData.shop.flyerReady)
        XCTAssertEqual(vm.saveData.flyerRemaining, 0, "閉店中は始まらない")
        for _ in 0..<5 { vm.simulate(1) }
        XCTAssertTrue(vm.saveData.shop.flyerReady)

        vm.openShop()
        XCTAssertFalse(vm.saveData.shop.flyerReady)
        XCTAssertEqual(vm.saveData.flyerRemaining, ShopRules.flyerSeconds)
        for _ in 0..<5 { vm.simulate(1) }
        let left = vm.saveData.flyerRemaining
        XCTAssertLessThan(left, ShopRules.flyerSeconds)
        XCTAssertFalse(vm.buyItem(.nobori), "営業中は買えない")
        XCTAssertFalse(vm.upgradeTool(.nozzle))

        vm.closeShop()
        XCTAssertFalse(vm.isOpen)
        for _ in 0..<5 { vm.simulate(1) }
        XCTAssertEqual(vm.saveData.flyerRemaining, left, "閉店中は減らない")
        XCTAssertTrue(vm.buyItem(.nobori))
    }

    func testPatienceVariesWidely() {
        let save = GameSaveData.defaultSave()
        let all = (0..<300).map { _ in ShopRules.makeCustomer(save: save).patienceMax }
        XCTAssertLessThan(all.min()!, 90)
        XCTAssertGreaterThan(all.max()!, 400)
        XCTAssertGreaterThan(Set(all.map { Int($0 / 60) }).count, 5)
    }

    func testAllSoundsAreBundled() {
        for e in ASMRSoundEngine.Effect.allCases {
            XCTAssertNotNil(Bundle.main.url(forResource: e.rawValue, withExtension: "wav", subdirectory: "Sounds"), e.rawValue)
        }
    }

    func testGarageBayTiersAndLaunchAssetsExist() {
        let env = GarageEnvironment()
        var childCounts: [Int] = []
        for tier in BayTier.allCases {
            env.applyBayTier(tier)
            let detailsRoot = env.rootNode.childNodes.first(where: { $0.childNodes.count > 4 })
            let count = detailsRoot?.childNodes.count ?? 0
            childCounts.append(count)
            XCTAssertGreaterThan(count, 8, "Tier \(tier) should have rich architectural props")

            // Verify central drive-through corridor (|x| < 1.35, y in [0.12, 2.65], z in [-8.5, 8.5]) is 100% obstacle-free!
            detailsRoot?.enumerateChildNodes { node, _ in
                guard node.geometry != nil else { return }
                let (bMin, bMax) = node.boundingBox
                let pos = node.position
                let minX = pos.x + bMin.x
                let maxX = pos.x + bMax.x
                let minY = pos.y + bMin.y
                let maxY = pos.y + bMax.y
                let minZ = pos.z + bMin.z
                let maxZ = pos.z + bMax.z

                let overlapsX = maxX > -1.35 && minX < 1.35
                let overlapsY = maxY > 0.12 && minY < 2.65
                let overlapsZ = maxZ > -8.5 && minZ < 8.5
                XCTAssertFalse(
                    overlapsX && overlapsY && overlapsZ,
                    "Tier \(tier) prop at \(pos) (\(minX)...\(maxX), \(minY)...\(maxY), \(minZ)...\(maxZ)) blocks drive-through corridor!"
                )
            }
        }
        XCTAssertGreaterThan(childCounts[3], childCounts[0], "Lv.4 luxury palace should have richer geometry than Lv.1 tent")
        XCTAssertNotNil(UIImage(named: "LaunchSplash"), "LaunchSplash artwork must exist in asset catalog")
        XCTAssertNotNil(Bundle.main.url(forResource: "LaunchScreen", withExtension: "storyboardc")
            ?? Bundle.main.url(forResource: "LaunchScreen", withExtension: "storyboard"))
    }
}
