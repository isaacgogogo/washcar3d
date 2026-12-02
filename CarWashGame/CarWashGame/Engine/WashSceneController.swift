import Foundation
import SceneKit
import UIKit
import simd

@MainActor
public protocol WashSceneDelegate: AnyObject {
    /// 道具を当てている間、毎フレーム呼ばれる
    func sceneIsWashing(delta: Float, onCar: Bool, speed: Float, screenPoint: CGPoint)
    func sceneDidEndWashing()
    func sceneDidTapCustomer(_ id: UUID)
    func sceneDidTapProp(_ prop: StreetScene.Prop)
    func sceneDidTapBay(_ bay: Int)
    func sceneCustomerArrived(_ id: UUID, at spot: ParkingSpot)
    func scenePassby(heavy: Bool, pan: Float, distance: Float)
    func sceneTick(_ dt: Double)
}

@MainActor
public final class WashSceneController: NSObject {
    public enum Mode { case street, bay, showroom }
    public enum CameraPreset { case hero, front, side, otherSide, rear, top }

    public let scene = SCNScene()
    public let garage = GarageEnvironment()
    public let street = StreetScene()
    /// いま洗っている車の汚れマスク
    public var maskBuffer: WashMaskBuffer? { activeCar?.buffer }
    public weak var delegate: WashSceneDelegate?
    public weak var scnView: SCNView?
    public let cameraNode = SCNNode()

    /// 洗える状態か（入庫中・工程切り替え中は false）
    public var washEnabled = false { didSet { if !washEnabled { cancelTouch() } } }
    public var toolRadius: Float = 0.2
    public var toolPower: Float = 1
    public private(set) var mode: Mode = .street

    private let carRootNode = SCNNode()

    /// 洗車スペースにある1台
    private final class BayCar {
        let vehicle: VehicleDefinition
        let buffer: WashMaskBuffer
        let node = SCNNode()
        var headlights: [SCNMaterial] = []
        init(vehicle: VehicleDefinition, buffer: WashMaskBuffer) {
            self.vehicle = vehicle
            self.buffer = buffer
        }
    }

    public static let showroomBay = -1
    private var bayCars: [Int: BayCar] = [:]
    private var loadTickets: [Int: UUID] = [:]
    /// 洗っている（見ている）洗車スペース
    public private(set) var activeBay = 0
    private var activeCar: BayCar? { bayCars[activeBay] }
    private var vehicle: VehicleDefinition? { activeCar?.vehicle }
    private var carNode: SCNNode? { activeCar?.node }
    private var stage: WashStage = .preRinse
    private let rig = ToolRig()

    // カメラ
    private struct Pose {
        var yaw: Float
        var pitch: Float
        var dist: Float
        var target: SIMD3<Float>
    }
    private var pose = Pose(yaw: .pi - 0.34, pitch: 0.33, dist: 19, target: SIMD3(0, 0.6, -6.5))
    private var goal = Pose(yaw: .pi - 0.34, pitch: 0.33, dist: 19, target: SIMD3(0, 0.6, -6.5))
    private var cameraEase: Float = 3
    private var sway: Float = 0

    // タッチ
    private enum Gesture { case none, wash, orbit, multi }
    private var gesture: Gesture = .none
    private var touchStart: CGPoint = .zero
    private var touchPoint: CGPoint = .zero
    private var washedPoint: CGPoint = .zero
    private var lastCarPoint: SIMD3<Float>?
    private var lastTarget: SIMD3<Float>?
    private var tapCandidate = false

    private var displayLink: CADisplayLink?
    private var lastFrameTime: CFTimeInterval = 0

    public override init() {
        super.init()
        setupScene()
    }

    private func setupScene() {
        scene.fogStartDistance = 50
        scene.fogEndDistance = 170
        scene.rootNode.addChildNode(garage.rootNode)
        scene.rootNode.addChildNode(street.rootNode)
        carRootNode.name = "CarRootContainer"
        scene.rootNode.addChildNode(carRootNode)
        scene.rootNode.addChildNode(rig.rootNode)

        let cam = SCNCamera()
        cam.projectionDirection = .horizontal
        cam.fieldOfView = 48.0
        cam.zNear = 0.1
        cam.zFar = 180.0
        cam.wantsHDR = false
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)
        applyPose()

        street.onCustomerArrived = { [weak self] id, spot in self?.delegate?.sceneCustomerArrived(id, at: spot) }
        street.onPassby = { [weak self] heavy, pos in
            guard let self else { return }
            let local = self.cameraNode.simdConvertPosition(pos, from: nil)
            let d = simd_length(local)
            self.delegate?.scenePassby(heavy: heavy, pan: max(-1, min(1, local.x / max(1, d))), distance: d)
        }
    }

    /// 店（＝街区）を切り替える
    public func applyShop(tier: BayTier, items: [String: Int], sign: StreetScene.ShopSign) {
        lotHalf = StreetLayout.lotHalf(shop: tier.rawValue)
        let d = District.of(tier)
        let sky = Self.skyImage(d.sky)
        scene.background.contents = sky
        scene.lightingEnvironment.contents = sky
        scene.lightingEnvironment.intensity = d.environment
        scene.fogColor = UIColor(hexString: d.fog) ?? .white
        garage.applyLight(d)
        garage.applyBayTier(tier)
        street.applyShop(tier: tier, items: items, sign: sign)
    }

    private static func skyImage(_ stops: [String]) -> UIImage {
        let size = CGSize(width: 16, height: 512)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = stops.map { (UIColor(hexString: $0) ?? .white).cgColor } as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.36, 0.52, 1.0]) {
                ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            }
        }
    }

    /// 3D位置 → 画面座標（背後なら nil）
    public func screenPoint(_ p: SIMD3<Float>) -> CGPoint? {
        guard let view = scnView else { return nil }
        let q = view.projectPoint(SCNVector3(p))
        guard q.z > 0, q.z < 1 else { return nil }
        return CGPoint(x: CGFloat(q.x), y: CGFloat(q.y))
    }

    public func attach(to view: SCNView) {
        scnView = view
        view.scene = scene
        view.pointOfView = cameraNode
        view.antialiasingMode = .multisampling2X
        view.allowsCameraControl = false
        street.preloadTemplates()
        view.showsStatistics = ProcessInfo.processInfo.arguments.contains("-stats")
        displayLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(onTick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func onTick(_ link: CADisplayLink) {
        let dt = lastFrameTime == 0 ? 0.016 : min(0.05, Float(link.timestamp - lastFrameTime))
        lastFrameTime = link.timestamp
        step(dt)
    }

    /// 1フレーム分の進行（テストからも呼ぶ）
    func step(_ dt: Float) {
        if mode != .showroom { street.tick(dt, camera: cameraNode.simdPosition) }
        stepCamera(dt)
        stepWash(dt)
        delegate?.sceneTick(Double(dt))
    }

    // MARK: - モード・カメラ

    private var lotHalf: Float = 10.6

    public func setMode(_ newMode: Mode, bay: Int? = nil) {
        cancelTouch()
        mode = newMode
        if let bay { activeBay = bay }
        if newMode == .showroom { activeBay = Self.showroomBay }
        for (i, car) in bayCars { car.node.isHidden = newMode == .showroom ? i != Self.showroomBay : false }
        cameraEase = 2.6
        switch newMode {
        case .street:
            goal = Pose(yaw: .pi - 0.34, pitch: 0.33, dist: 19, target: SIMD3(0, 0.6, -6.5))
        case .bay, .showroom:
            setCameraPreset(.hero)
            cameraEase = 2.6
        }
    }

    public func setCameraPreset(_ preset: CameraPreset) {
        let base = (vehicle?.cameraDistance ?? 5.4) * 1.10
        cameraEase = 7
        goal.target = SIMD3(activeBayX, max(0.6, (vehicle?.cameraTargetY ?? 0.85) + 0.15), 0)
        switch preset {
        case .hero: goal.yaw = 0.72; goal.pitch = 0.24; goal.dist = base
        case .front: goal.yaw = 0.0; goal.pitch = 0.16; goal.dist = base * 0.94
        case .side: goal.yaw = 1.57; goal.pitch = 0.16; goal.dist = base * 1.04
        case .otherSide: goal.yaw = -1.57; goal.pitch = 0.16; goal.dist = base * 1.04
        case .rear: goal.yaw = 2.86; goal.pitch = 0.24; goal.dist = base * 0.95
        case .top: goal.yaw = 0.35; goal.pitch = 1.02; goal.dist = base * 1.08
        }
    }

    private var activeBayX: Float { activeBay < 0 ? 0 : ParkingSpot.bay(activeBay).x }

    private func stepCamera(_ dt: Float) {
        if mode == .showroom && gesture == .none { goal.yaw += dt * 0.28 }
        if mode == .street { sway += dt }
        // 近い方へ回る
        while goal.yaw - pose.yaw > .pi { goal.yaw -= 2 * .pi }
        while goal.yaw - pose.yaw < -.pi { goal.yaw += 2 * .pi }
        let k = 1 - exp(-cameraEase * dt)
        pose.yaw += (goal.yaw - pose.yaw) * k
        pose.pitch += (goal.pitch - pose.pitch) * k
        pose.dist += (goal.dist - pose.dist) * k
        pose.target += (goal.target - pose.target) * k
        applyPose()

        // 店側から見ている時は、門柱・看板・待ち車が視界を塞がないよう引っ込める
        let blocked = mode != .street && cameraNode.simdPosition.z < 1.2 && pose.dist < 12
        let target: CGFloat = blocked ? 0 : 1
        obstruction += (target - obstruction) * CGFloat(min(1, dt * 9))
        if abs(target - obstruction) < 0.01 { obstruction = target }
        garage.detailsOpacity = obstruction
        street.foregroundOpacity = obstruction
        let cam = cameraNode.simdPosition
        let washing = mode != .street && pose.dist < 12
        street.hideNear(cam, activeBay: max(0, activeBay), washing: washing)
        // 隣の洗車スペースの車も、カメラが中に入るほど近ければ隠す
        if mode != .showroom {
            for (i, car) in bayCars where i != activeBay {
                let p = car.node.simdPosition
                car.node.isHidden = washing && simd_length(SIMD2(cam.x - p.x, cam.z - p.z)) < 4.4
            }
        }
        garage.focusLight(x: mode == .street ? 0 : activeBayX)
    }

    private var obstruction: CGFloat = 1

    private func applyPose() {
        let yaw = pose.yaw + (mode == .street ? sin(sway * 0.22) * 0.035 : 0)
        let dir = SIMD3<Float>(sin(yaw) * cos(pose.pitch), sin(pose.pitch), cos(yaw) * cos(pose.pitch))
        cameraNode.simdPosition = pose.target + dir * pose.dist
        cameraNode.simdOrientation = simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: -pose.pitch, axis: SIMD3(1, 0, 0))
    }

    private func orbit(dx: CGFloat, dy: CGFloat) {
        cameraEase = 18
        goal.pitch += Float(dy) * 0.0075
        switch mode {
        case .street:
            // 店頭は横へなぞって端まで見渡す
            let reach = max(3, lotHalf - 4.5)
            goal.target.x = max(-reach, min(reach, goal.target.x + Float(dx) * 0.026))
            goal.pitch = max(0.18, min(0.7, goal.pitch))
        case .bay, .showroom:
            goal.yaw -= Float(dx) * 0.0085
            goal.pitch = max(0.04, min(1.25, goal.pitch))
        }
    }

    private func zoom(_ scale: CGFloat) {
        guard scale.isFinite, scale > 0 else { return }
        cameraEase = 18
        let range: ClosedRange<Float> = mode == .street ? 12...24 : 2.6...9.8
        goal.dist = max(range.lowerBound, min(range.upperBound, goal.dist / Float(scale)))
    }

    // MARK: - 車両

    public struct CarSpec {
        public var vehicle: VehicleDefinition
        public var color: PaintColor
        public var seed: UInt32
        public var dirt: DirtLevel = .normal
        public var withFilm = true
        public var masks: (wash: Data?, polish: Data?)?
        public var clean = false
    }

    private struct Prepared: @unchecked Sendable {
        let scene: SCNScene
        let buffer: WashMaskBuffer
    }

    nonisolated private static func prepare(_ spec: CarSpec) -> Prepared? {
        guard let url = resolveModelURL(for: spec.vehicle.modelFileName),
              let scene = try? SCNScene(url: url, options: nil), let buffer = WashMaskBuffer() else { return nil }
        buffer.buildCoverage(from: scene, washableMaterials: VehicleCatalog.washableMaterials)
        if spec.clean {
            buffer.setCleanShowroomState()
        } else if let m = spec.masks, buffer.restoreMasks(wash: m.wash, polish: m.polish) {
            // 中断した洗車の続き
        } else {
            buffer.seedDirtyCar(seed: spec.seed, dirtIntensity: spec.dirt.intensity, withFilm: spec.withFilm)
        }
        return Prepared(scene: scene, buffer: buffer)
    }

    /// その場で読み込む
    public func loadCar(_ spec: CarSpec, bay: Int) {
        loadTickets[bay] = nil
        guard let p = Self.prepare(spec) else { return }
        install(p, spec: spec, bay: bay)
    }

    /// 裏で読み込み、揃ったら置く（通りの動きを止めない）
    public func loadCarInBackground(_ spec: CarSpec, bay: Int, done: @escaping @MainActor () -> Void) {
        let ticket = UUID()
        loadTickets[bay] = ticket
        let box = UncheckedBox(spec)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let prepared = Self.prepare(box.value)
            DispatchQueue.main.async {
                guard let self, self.loadTickets[bay] == ticket, let prepared else { return }
                self.loadTickets[bay] = nil
                self.install(prepared, spec: box.value, bay: bay)
                done()
            }
        }
    }

    private struct UncheckedBox<T>: @unchecked Sendable {
        let value: T
        init(_ v: T) { value = v }
    }

    private func install(_ p: Prepared, spec: CarSpec, bay: Int) {
        removeCar(bay: bay)
        let car = BayCar(vehicle: spec.vehicle, buffer: p.buffer)
        car.node.name = "Bay_\(bay)"
        car.node.scale = SCNVector3(spec.vehicle.bayScale, spec.vehicle.bayScale, spec.vehicle.bayScale)
        for child in p.scene.rootNode.childNodes { car.node.addChildNode(child) }
        bindWashShaderModifiers(to: car)
        if let hex = spec.color.hex, let color = UIColor(hexString: hex) { setBodyColor(color, on: car.node) }
        car.node.position = SCNVector3(bay < 0 ? 0 : ParkingSpot.bay(bay).x, 0, 0)
        car.node.isHidden = mode == .showroom && bay != Self.showroomBay
        carRootNode.addChildNode(car.node)
        bayCars[bay] = car
    }

    /// まだ車が残っている（出庫待ちを含む）
    public func isBlocked(bay: Int) -> Bool {
        bayCars[bay] != nil || loadTickets[bay] != nil || street.occupiedSpots.contains(.bay(bay))
    }

    public func hasCar(bay: Int) -> Bool { bayCars[bay] != nil }

    public func removeCar(bay: Int) {
        loadTickets[bay] = nil
        bayCars.removeValue(forKey: bay)?.node.removeFromParentNode()
    }

    public func removeAllCars() {
        for bay in Array(bayCars.keys) { removeCar(bay: bay) }
        loadTickets.removeAll()
    }

    public func masks(bay: Int) -> (wash: Data?, polish: Data?)? { bayCars[bay]?.buffer.exportMasks() }

    nonisolated static func resolveModelURL(for name: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: "usdz", subdirectory: "Models")
            ?? Bundle.main.url(forResource: name, withExtension: "usdz")
    }

    private func bindWashShaderModifiers(to car: BayCar) {
        let washProp = SCNMaterialProperty(contents: car.buffer.washTexture)
        let polishProp = SCNMaterialProperty(contents: car.buffer.polishTexture)
        car.node.enumerateChildNodes { node, _ in
            guard let geom = node.geometry else { return }
            for mat in geom.materials {
                let name = mat.name ?? ""
                if name == "headlight_lens" || name == "headlight_halo" { car.headlights.append(mat) }
                guard VehicleCatalog.washableMaterials.contains(name) else { continue }
                mat.shaderModifiers = [.surface: WashShader.surfaceModifier(
                    isGlass: name == VehicleCatalog.glassMaterialName,
                    isMatteOrTire: name == "trim_matte" || name == "tire_rubber"
                )]
                mat.setValue(washProp, forKey: "washMaskTex")
                mat.setValue(polishProp, forKey: "polishMaskTex")
            }
        }
    }

    private func setBodyColor(_ color: UIColor, on root: SCNNode) {
        root.enumerateChildNodes { node, _ in
            for mat in node.geometry?.materials ?? [] where mat.name == "body_paint" { mat.diffuse.contents = color }
        }
    }

    /// バックで通りへ出て走り去る
    public func driveAway(bay: Int) {
        loadTickets[bay] = nil
        guard let car = bayCars.removeValue(forKey: bay) else { return }
        car.node.isHidden = false
        flashHeadlights(car)
        let box = car.node.boundingBox
        street.adoptLeaving(car.node, vehicle: car.vehicle, from: .bay(bay), halfLength: max(1.6, (box.max.z - box.min.z) * 0.5 * car.vehicle.bayScale))
    }

    public func flashHeadlights() { if let car = activeCar { flashHeadlights(car) } }

    private func flashHeadlights(_ car: BayCar) {
        for mat in car.headlights {
            let old = mat.emission.contents
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.12
            mat.emission.contents = UIColor(red: 1.0, green: 0.98, blue: 0.85, alpha: 1.0)
            SCNTransaction.completionBlock = {
                SCNTransaction.begin()
                SCNTransaction.animationDuration = 0.25
                mat.emission.contents = old
                SCNTransaction.commit()
            }
            SCNTransaction.commit()
        }
    }

    private func bay(hitAt point: CGPoint, in view: SCNView) -> Int? {
        let hits = view.hitTest(point, options: [.rootNode: carRootNode, .searchMode: SCNHitTestSearchMode.closest.rawValue])
        var node = hits.first?.node
        while let n = node {
            if let name = n.name, name.hasPrefix("Bay_") { return Int(name.dropFirst(4)) }
            node = n.parent
        }
        return nil
    }

    public func spawnCompletionSparkles() {
        let ps = SCNParticleSystem()
        ps.particleImage = SceneArt.softDot(.white)
        ps.birthRate = 120
        ps.emissionDuration = 0.6
        ps.loops = false
        ps.particleLifeSpan = 1.1
        ps.particleSize = 0.045
        ps.particleSizeVariation = 0.03
        ps.particleVelocity = 2.4
        ps.particleVelocityVariation = 1
        ps.spreadingAngle = 180
        ps.particleColor = UIColor(red: 1.0, green: 0.95, blue: 0.72, alpha: 1.0)
        ps.acceleration = SCNVector3(0, -1.6, 0)
        ps.blendMode = .additive
        let burst = SCNNode()
        burst.position = SCNVector3(activeBayX, goal.target.y + 0.3, 0)
        burst.addParticleSystem(ps)
        scene.rootNode.addChildNode(burst)
        burst.runAction(.sequence([.wait(duration: 2), .removeFromParentNode()]))
    }

    // MARK: - 道具

    public func setStage(_ stage: WashStage, radius: Float, power: Float) {
        cancelTouch()
        self.stage = stage
        toolRadius = radius
        toolPower = power
        rig.setStage(stage)
    }

    // MARK: - タッチ（WashTouchView から同期で届く）

    public func touchBegan(at point: CGPoint) {
        guard let view = scnView else { return }
        touchStart = point
        touchPoint = point
        washedPoint = point
        lastCarPoint = nil
        lastTarget = nil
        tapCandidate = true
        if mode == .bay && washEnabled && raycastCar(at: point, in: view) != nil {
            gesture = .wash
        } else {
            gesture = .orbit
        }
    }

    public func touchMoved(to point: CGPoint) {
        let dx = point.x - touchPoint.x, dy = point.y - touchPoint.y
        touchPoint = point
        if hypot(point.x - touchStart.x, point.y - touchStart.y) > 10 { tapCandidate = false }
        if gesture == .orbit { orbit(dx: dx, dy: dy) }
    }

    public func touchEnded(at point: CGPoint) {
        let wasTap = tapCandidate && gesture == .orbit
        endGesture()
        guard wasTap, mode == .street, let view = scnView else { return }
        if let id = street.customerID(hitAt: point, in: view) {
            delegate?.sceneDidTapCustomer(id)
        } else if let b = bay(hitAt: point, in: view) {
            delegate?.sceneDidTapBay(b)
        } else if let prop = street.prop(hitAt: point, in: view) {
            delegate?.sceneDidTapProp(prop)
        }
    }

    /// 2本指になったら洗うのをやめて視点操作に切り替える
    public func multiTouch(dx: CGFloat, dy: CGFloat, scale: CGFloat) {
        if gesture != .multi {
            endGesture()
            gesture = .multi
        }
        orbit(dx: dx, dy: dy)
        zoom(scale)
    }

    public func cancelTouch() { endGesture() }

    public var isToolRunning: Bool { gesture == .wash }

    private func endGesture() {
        let wasWashing = gesture == .wash
        gesture = .none
        tapCandidate = false
        lastCarPoint = nil
        lastTarget = nil
        if wasWashing {
            rig.update(nil, camera: cameraNode, dt: 0)
            delegate?.sceneDidEndWashing()
        }
    }

    // MARK: - 洗う

    private func stepWash(_ dt: Float) {
        guard gesture == .wash, washEnabled, let view = scnView, let car = carNode else {
            rig.update(nil, camera: cameraNode, dt: dt)
            return
        }
        let from = washedPoint, to = touchPoint
        washedPoint = to
        let dist = hypot(to.x - from.x, to.y - from.y)
        let steps = max(1, min(6, Int(ceil(dist / 16))))
        var delta: Float = 0
        var travelled: Float = 0
        var lastHit: SCNHitTestResult?

        for i in 1...steps {
            let f = CGFloat(i) / CGFloat(steps)
            let p = CGPoint(x: from.x + (to.x - from.x) * f, y: from.y + (to.y - from.y) * f)
            guard let hit = raycastCar(at: p, in: view) else { lastCarPoint = nil; continue }
            lastHit = hit
            let local = car.simdConvertPosition(hit.simdWorldCoordinates, from: nil)
            let moved = lastCarPoint.map { simd_distance($0, local) } ?? 0
            lastCarPoint = local
            travelled += min(moved, 0.6)
            delta += wash(at: local, dt: dt / Float(steps), moved: min(moved, 0.4))
        }
        maskBuffer?.flush()

        let onCar = lastHit != nil
        let target = lastHit?.simdWorldCoordinates ?? airTarget(at: to, in: view)
        let normal = lastHit?.simdWorldNormal ?? simd_normalize(cameraNode.simdPosition - target)
        let speed = travelled / max(0.001, dt)
        lastTarget = target
        rig.update(
            ToolRig.State(active: true, target: target, normal: normal, onCar: onCar, speed: speed, radius: toolRadius),
            camera: cameraNode, dt: dt
        )
        delegate?.sceneIsWashing(delta: delta, onCar: onCar, speed: speed, screenPoint: to)
    }

    /// 1点を洗う。噴射は当てている時間、こする道具は動かした距離で効く
    @discardableResult
    func wash(at local: SIMD3<Float>, dt: Float, moved: Float) -> Float {
        guard let maskBuffer else { return 0 }
        let radius = toolRadius / (vehicle?.bayScale ?? 1)
        let amount: Float
        switch stage {
        case .preRinse: amount = 13 * dt
        case .snowFoam: amount = 13 * dt
        case .powerRinse: amount = 16 * dt
        case .handScrub: amount = 2.6 * moved
        case .drySqueegee: amount = 3.4 * moved
        case .waxPolish: amount = 1.6 * dt + 2.4 * moved
        }
        let a = amount * toolPower
        guard a > 0 else { return 0 }
        var d = maskBuffer.applyBrush(at: local, stage: stage, radius: radius, amount: a).intensityDelta
        // 水は下へ流れ落ちる
        if stage == .preRinse || stage == .powerRinse {
            d += maskBuffer.applyBrush(at: local - SIMD3(0, radius * 1.1, 0), stage: stage, radius: radius * 0.75, amount: a * 0.22).intensityDelta
        }
        return d
    }

    private func raycastCar(at point: CGPoint, in view: SCNView) -> SCNHitTestResult? {
        guard let car = carNode else { return nil }
        let hits = view.hitTest(point, options: [
            .rootNode: car,
            .searchMode: SCNHitTestSearchMode.closest.rawValue,
            .ignoreHiddenNodes: true,
        ])
        guard let hit = hits.first, let mats = hit.node.geometry?.materials, !mats.isEmpty,
              VehicleCatalog.washableMaterials.contains(mats[hit.geometryIndex % mats.count].name ?? "") else { return nil }
        return hit
    }

    /// 車から外れている間も、狙った方向へ噴き続ける
    private func airTarget(at point: CGPoint, in view: SCNView) -> SIMD3<Float> {
        let a = view.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 0))
        let b = view.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 1))
        let origin = SIMD3<Float>(a.x, a.y, a.z)
        let v = SIMD3<Float>(b.x, b.y, b.z) - origin
        guard simd_length(v) > 0.001 else { return lastTarget ?? pose.target }
        let dir = simd_normalize(v)
        var t = pose.dist * 1.15
        if dir.y < -0.01 { t = min(t, -origin.y / dir.y) }
        return origin + dir * t
    }
}

// MARK: - タッチを同期で受けるビュー

/// ジェスチャ認識器を介さず、指が触れた瞬間に始まり離れた瞬間に終わる
public final class WashTouchView: SCNView {
    weak var controller: WashSceneController?
    private var active: [UITouch] = []
    private var multi = false
    private var lastCentroid: CGPoint = .zero
    private var lastSpread: CGFloat = 0

    private func measure() -> (CGPoint, CGFloat) {
        let pts = active.prefix(2).map { $0.location(in: self) }
        guard pts.count == 2 else { return (pts.first ?? .zero, 1) }
        return (CGPoint(x: (pts[0].x + pts[1].x) / 2, y: (pts[0].y + pts[1].y) / 2), max(1, hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y)))
    }

    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        active.append(contentsOf: touches)
        if active.count == 1 {
            controller?.touchBegan(at: active[0].location(in: self))
        } else {
            multi = true
            (lastCentroid, lastSpread) = measure()
            controller?.multiTouch(dx: 0, dy: 0, scale: 1)
        }
    }

    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if multi {
            guard active.count >= 2 else { return }
            let (c, s) = measure()
            controller?.multiTouch(dx: c.x - lastCentroid.x, dy: c.y - lastCentroid.y, scale: s / lastSpread)
            (lastCentroid, lastSpread) = (c, s)
        } else if let t = active.first, touches.contains(t) {
            controller?.touchMoved(to: t.location(in: self))
        }
    }

    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
    public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }

    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
        let point = touches.first?.location(in: self) ?? .zero
        active.removeAll { touches.contains($0) }
        guard active.isEmpty else {
            (lastCentroid, lastSpread) = measure()
            return
        }
        if multi || cancelled { controller?.cancelTouch() } else { controller?.touchEnded(at: point) }
        multi = false
    }
}
