import Foundation
@preconcurrency import SceneKit
import UIKit

/// 店の前の通り。車の流れ・順番待ちの車・歩行者・街並み・買った設備を受け持つ。
@MainActor
public final class StreetScene {
    public let rootNode = SCNNode()
    /// 道の向かい側。店頭カメラの位置と重なるので、カメラが近い間は隠す
    public let farSideNode = SCNNode()
    private let itemsNode = SCNNode()
    private let slotNode = SCNNode()
    private let signNode = SCNNode()
    private let trafficNode = SCNNode()
    private let queueNode = SCNNode()
    private let nearCity = SCNNode()
    private let farCity = SCNNode()
    private let propNode = SCNNode()
    private let peopleNode = SCNNode()
    private let bayNode = SCNNode()
    private let barrierNode = SCNNode()
    private let officeNode = SCNNode()
    private var loungeNode: SCNNode?
    private let openSign = SCNNode()
    private let closedProps = SCNNode()
    private let staffArm = SCNNode()
    private let staffNode = SCNNode()
    private var district: District = .of(.streetCorner)
    private var builtTier: BayTier?

    /// 店頭で触れるもの
    public enum Prop: String, CaseIterable {
        case openSign, staff, office, album
    }

    public var foregroundOpacity: CGFloat = 1 {
        didSet {
            guard foregroundOpacity != oldValue else { return }
            for n in [itemsNode, signNode, queueNode, propNode, peopleNode] {
                n.opacity = foregroundOpacity
                n.isHidden = foregroundOpacity <= 0.01
            }
        }
    }

    public var onCustomerArrived: ((UUID, ParkingSpot) -> Void)?
    /// (大型車か, カメラから見た左右 -1...1)
    public var onPassby: ((Bool, SIMD3<Float>) -> Void)?

    nonisolated static let cityMask = 2

    private enum Phase {
        case lane(dir: Float)
        case entering
        case parked
        /// 鍵を預かったスタッフが車へ向かっている
        case awaitingStaff
        case moving
        case leaving
    }

    private final class StreetCar {
        let node: SCNNode
        let vehicle: VehicleDefinition
        var phase: Phase
        var speed: Float
        let cruise: Float
        var customerID: UUID?
        var spot: ParkingSpot?
        var travelled: Float = 0
        var motion: PathMotion?
        var passed = false
        /// 停まったらすぐ帰る（即閉店など）
        var departAfter = false
        var originSpot: ParkingSpot?
        let halfLength: Float

        init(node: SCNNode, vehicle: VehicleDefinition, phase: Phase, cruise: Float, halfLength: Float? = nil) {
            self.node = node
            self.vehicle = vehicle
            self.phase = phase
            self.cruise = cruise
            self.speed = cruise
            let box = node.boundingBox
            self.halfLength = halfLength ?? max(1.6, (box.max.z - box.min.z) * 0.5)
        }
    }

    private var cars: [StreetCar] = []
    private var templates: [String: SCNNode] = [:]
    private var loadingStarted = false
    private var nextNear: Float = 0.2
    private var nextFar: Float = 0.6
    private var materials: [String: SCNMaterial] = [:]
    private var prefilled = false

    public init() {
        rootNode.name = "StreetRoot"
        for n in [nearCity, farSideNode, itemsNode, slotNode, signNode, trafficNode, queueNode, propNode, peopleNode, bayNode] { rootNode.addChildNode(n) }
        farSideNode.addChildNode(farCity)
        buildPedestrians()
        buildProps()
    }

    // MARK: - 車モデル（材質ごとに統合した軽量版を複製して使う）

    public func preloadTemplates() {
        guard !loadingStarted else { return }
        loadingStarted = true
        let order = VehicleCatalog.allVehicles
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            for v in order {
                guard let url = WashSceneController.resolveModelURL(for: v.modelFileName),
                      let scene = try? SCNScene(url: url, options: nil) else { continue }
                let node = Self.mergedNode(from: scene, scale: v.bayScale)
                DispatchQueue.main.async {
                    self?.templates[v.id] = node
                }
            }
        }
    }

    nonisolated private static func mergedNode(from scene: SCNScene, scale: Float) -> SCNNode {
        let root = SCNNode()
        scene.rootNode.enumerateChildNodes { node, _ in
            guard let geom = node.geometry else { return }
            var order: [String] = []
            var indices: [String: [UInt32]] = [:]
            var mats: [String: SCNMaterial] = [:]
            for (i, element) in geom.elements.enumerated() where element.primitiveType == .triangles {
                guard !geom.materials.isEmpty else { continue }
                let mat = geom.materials[i % geom.materials.count]
                let key = mat.name ?? "m\(i)"
                if mats[key] == nil { mats[key] = mat; order.append(key) }
                let count = element.primitiveCount * 3, size = element.bytesPerIndex
                element.data.withUnsafeBytes { raw in
                    for k in 0..<count where (k + 1) * size <= raw.count {
                        let v = size == 4
                            ? raw.loadUnaligned(fromByteOffset: k * 4, as: UInt32.self)
                            : UInt32(raw.loadUnaligned(fromByteOffset: k * 2, as: UInt16.self))
                        indices[key, default: []].append(v)
                    }
                }
            }
            let merged = SCNGeometry(sources: geom.sources, elements: order.map {
                SCNGeometryElement(indices: indices[$0] ?? [], primitiveType: .triangles)
            })
            merged.materials = order.compactMap { mats[$0] }
            let n = SCNNode(geometry: merged)
            n.simdTransform = node.simdWorldTransform
            n.castsShadow = false
            n.categoryBitMask = cityMask
            root.addChildNode(n)
        }
        root.scale = SCNVector3(scale, scale, scale)
        let wrapper = SCNNode()
        wrapper.addChildNode(root)
        return wrapper
    }

    func makeCar(_ vehicle: VehicleDefinition, color: PaintColor, dirty: Bool) -> SCNNode? {
        guard let template = templates[vehicle.id] else { return nil }
        let car = template.clone()
        car.enumerateChildNodes { node, _ in
            guard let geom = node.geometry else { return }
            let copy = geom.copy() as! SCNGeometry
            copy.materials = geom.materials.map { mat in
                let isBody = mat.name == "body_paint" && color.hex != nil
                guard isBody || (dirty && VehicleCatalog.washableMaterials.contains(mat.name ?? "")) else { return mat }
                let m = mat.copy() as! SCNMaterial
                if isBody, let hex = color.hex { m.diffuse.contents = UIColor(hexString: hex) }
                if dirty {
                    m.multiply.contents = UIColor(red: 0.74, green: 0.66, blue: 0.54, alpha: 1)
                    m.roughness.contents = 0.85
                }
                return m
            }
            node.geometry = copy
        }
        let box = car.boundingBox
        let shadow = SCNPlane(width: CGFloat(box.max.x - box.min.x) * 1.35, height: CGFloat(box.max.z - box.min.z) * 1.15)
        shadow.materials = [cached("blob") {
            let m = SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents = SceneArt.softDot(UIColor(white: 0, alpha: 0.55))
            m.writesToDepthBuffer = false
            return m
        }]
        let s = SCNNode(geometry: shadow)
        s.eulerAngles.x = -.pi / 2
        s.position.y = 0.045
        s.castsShadow = false
        s.categoryBitMask = Self.cityMask
        car.addChildNode(s)
        return car
    }

    private func addBlinkers(to car: SCNNode, halfLength: Float) {
        let mat = cached("blinker") {
            let m = SCNMaterial()
            m.lightingModel = .constant
            m.diffuse.contents = UIColor(red: 1, green: 0.62, blue: 0.1, alpha: 1)
            return m
        }
        let group = SCNNode()
        group.name = "blinker"
        for z in [-halfLength, halfLength] {
            let g = SCNSphere(radius: 0.075)
            g.segmentCount = 10
            g.materials = [mat]
            let n = SCNNode(geometry: g)
            // 左折なので車体左側だけ
            n.position = SCNVector3(0.72, 0.72, z * 0.98)
            n.categoryBitMask = Self.cityMask
            group.addChildNode(n)
        }
        group.runAction(.repeatForever(.sequence([.unhide(), .wait(duration: 0.35), .hide(), .wait(duration: 0.35)])))
        car.addChildNode(group)
    }

    // MARK: - 出入口の譲り合い（歩道前で動ける車は1台ずつ）

    private var apronOwner: ObjectIdentifier?

    func takeApron(_ owner: AnyObject) -> Bool {
        if apronOwner == nil { apronOwner = ObjectIdentifier(owner) }
        return apronOwner == ObjectIdentifier(owner)
    }

    func releaseApron(_ owner: AnyObject) {
        if apronOwner == ObjectIdentifier(owner) { apronOwner = nil }
    }

    // MARK: - 来店・順番待ち

    private func makeCustomerCar(_ customer: Customer, phase: Phase, spot: ParkingSpot) -> StreetCar? {
        guard let node = makeCar(customer.vehicle, color: customer.color, dirty: true) else { return nil }
        let car = StreetCar(node: node, vehicle: customer.vehicle, phase: phase, cruise: 8.5)
        car.customerID = customer.id
        car.spot = spot
        node.name = "Customer_\(customer.id.uuidString)"
        queueNode.addChildNode(node)
        cars.append(car)
        return car
    }

    /// 通りの右奥から客の車を流し、空きスペースへ左折させる。モデル未読込なら false
    public func sendCustomer(_ customer: Customer, to spot: ParkingSpot) -> Bool {
        let tail = cars.filter { if case .lane(let d) = $0.phase { return d < 0 } else { return false } }.map { $0.node.position.x }.max() ?? 30
        guard let car = makeCustomerCar(customer, phase: .lane(dir: -1), spot: spot) else { return false }
        car.node.position = SCNVector3(max(40, tail + 9), 0, StreetLayout.nearLaneZ)
        car.node.eulerAngles.y = -.pi / 2
        addBlinkers(to: car.node, halfLength: car.halfLength)
        return true
    }

    /// セーブ復元用: 最初から停めておく
    public func placeParked(_ customer: Customer, at spot: ParkingSpot) -> Bool {
        guard let car = makeCustomerCar(customer, phase: .parked, spot: spot) else { return false }
        car.node.position = SCNVector3(spot.x, 0, spot.z)
        return true
    }

    /// 待ちスペースから洗車スペースへ。運転手が休憩中ならスタッフが乗り込んで動かす
    public func moveToBay(_ id: UUID, bay: Int, drivenByStaff: Bool) {
        guard let car = cars.first(where: { $0.customerID == id }), case .parked = car.phase, let from = car.spot else { return }
        car.motion = PathMotion(legs: StreetLayout.move(from: from, to: .bay(bay)), speed: 5.2)
        car.originSpot = from
        car.spot = .bay(bay)
        guard drivenByStaff else {
            car.phase = .moving
            return
        }
        car.phase = .awaitingStaff
        let door = SIMD2<Float>(from.x + 1.35, from.z + 0.4)
        walk(makePerson(Self.staffLook), [staffHome, SIMD2(door.x, staffHome.y), door], speed: 2.6) { [weak car] in
            if let car, case .awaitingStaff = car.phase { car.phase = .moving }
        }
    }

    public func spot(of id: UUID) -> ParkingSpot? { cars.first { $0.customerID == id }?.spot }

    public func isParked(_ id: UUID) -> Bool {
        guard let c = cars.first(where: { $0.customerID == id }) else { return false }
        if case .parked = c.phase { return true }
        return false
    }

    /// 使用中・予約済みの場所（出庫の順番待ちで、まだどいていない車も含む）
    public var occupiedSpots: Set<ParkingSpot> {
        var set = Set(cars.compactMap { car -> ParkingSpot? in
            // 案内されたが、まだ元の場所から動いていない
            if case .leaving = car.phase, car.node.position.z < -7.2 { return nil }
            if case .lane = car.phase, car.customerID == nil { return nil }
            return car.spot
        })
        for car in cars {
            guard let origin = car.originSpot, car.node.position.z > -7.2, car.node.position.z < -3 else { continue }
            switch car.phase {
            case .awaitingStaff, .moving: if abs(car.node.position.x - origin.x) < 0.5 { set.insert(origin) }
            default: break
            }
        }
        return set
    }

    /// 洗い終えた車を引き取り、車の流れを見ながら通りへ合流させる
    func adoptLeaving(_ node: SCNNode, vehicle: VehicleDefinition, from spot: ParkingSpot, halfLength: Float) {
        node.name = nil
        node.removeFromParentNode()
        trafficNode.addChildNode(node)
        let car = StreetCar(node: node, vehicle: vehicle, phase: .leaving, cruise: 8, halfLength: halfLength)
        car.spot = spot
        car.motion = PathMotion(legs: StreetLayout.leave(spot), speed: 5.2)
        cars.append(car)
    }

    /// いま通り・敷地にある車の外形（テスト用）
    var footprints: [(id: ObjectIdentifier, center: SIMD2<Float>, yaw: Float, halfLength: Float, inLane: Bool)] {
        cars.map { car in
            var lane = false
            if case .lane(let d) = car.phase { lane = d < 0 }
            return (ObjectIdentifier(car), SIMD2(car.node.position.x, car.node.position.z), car.node.eulerAngles.y, car.halfLength, lane)
        }
    }

    /// 出庫中（まだ合流していない）の車（テスト用）
    var leavingIDs: Set<ObjectIdentifier> {
        Set(cars.compactMap { car in
            if case .leaving = car.phase { return ObjectIdentifier(car) }
            return nil
        })
    }

    // MARK: - 車線の一時停止（出入りする車の前では、通りの車が止まって待つ）

    private var holdOwner: ObjectIdentifier?
    private var holdRange: ClosedRange<Float> = 0...0

    /// 通りの車を手前で止め、区間が空いたら true
    private func holdLane(_ car: StreetCar) -> Bool {
        let id = ObjectIdentifier(car)
        if holdOwner == nil {
            holdOwner = id
        }
        guard holdOwner == id else { return false }
        holdRange = laneRange(for: car)
        for other in cars {
            guard case .lane(let d) = other.phase, d < 0 else { continue }
            let x = other.node.position.x, front = x - other.halfLength, rear = x + other.halfLength
            if rear > holdRange.lowerBound && front < holdRange.upperBound { return false }
            // もう止まりきれない車は先に通す
            if front >= holdRange.upperBound, front - holdRange.upperBound < other.speed * other.speed / 16 { return false }
        }
        return true
    }

    /// 出入口の順番を取ったまま、止まった車の後ろで動けずにいる客がいれば、先に出す（お互い待ちの解消）
    private func takeApronBeforeWaiting(_ car: StreetCar) -> Bool {
        if let owner = cars.first(where: { ObjectIdentifier($0) == apronOwner }), owner !== car,
           case .lane = owner.phase, owner.node.position.x - owner.halfLength > holdRange.upperBound {
            apronOwner = nil
        }
        return takeApron(car)
    }

    private func laneRange(for car: StreetCar) -> ClosedRange<Float> {
        let here = car.node.position.x
        let target = car.spot?.x ?? here
        let right = max(here, target) + StreetLayout.turn + car.halfLength + 1.2
        if case .leaving = car.phase { return (here + StreetLayout.turn - 6 - car.halfLength - 2.5)...right }
        return (min(here, target) - car.halfLength)...right
    }

    private func releaseLane(_ car: AnyObject) {
        if holdOwner == ObjectIdentifier(car) { holdOwner = nil }
    }

    /// 車線にはみ出しているか（斜めの車は角で判定）
    private func extents(_ car: StreetCar) -> (dx: Float, dz: Float) {
        let yaw = car.node.eulerAngles.y
        let s = abs(sin(yaw)), c = abs(cos(yaw))
        return (s * car.halfLength + c * 1.05, c * car.halfLength + s * 1.05)
    }

    /// 洗える車（本番モデル）に差し替えるため取り除く
    public func takeCustomer(_ id: UUID) {
        guard let i = cars.firstIndex(where: { $0.customerID == id }) else { return }
        releaseApron(cars[i])
        releaseLane(cars[i])
        cars.remove(at: i).node.removeFromParentNode()
    }

    public func customerGivesUp(_ id: UUID) {
        guard let car = cars.first(where: { $0.customerID == id }), let spot = car.spot else { return }
        switch car.phase {
        case .parked, .awaitingStaff, .entering, .moving:
            // 動いている最中の車は、いったん停めてから出る
            if case .entering = car.phase { car.departAfter = true; return }
            if case .moving = car.phase, car.motion?.started == true { car.departAfter = true; return }
            if case .moving = car.phase { car.spot = car.originSpot ?? spot }
            if case .awaitingStaff = car.phase { car.spot = car.originSpot ?? spot }
            car.phase = .leaving
            car.motion = PathMotion(legs: StreetLayout.leave(car.spot ?? spot), speed: 5.6)
        case .lane:
            car.spot = nil
            car.node.childNode(withName: "blinker", recursively: false)?.removeFromParentNode()
        case .leaving: break
        }
    }

    /// まだ通りを走っている客は素通りさせる
    public func waveOffApproaching() -> [UUID] {
        var out: [UUID] = []
        for car in cars {
            guard let id = car.customerID, car.spot != nil, case .lane = car.phase else { continue }
            customerGivesUp(id)
            out.append(id)
        }
        return out
    }

    /// 吹き出しを出す位置
    public func anchor(of id: UUID) -> SIMD3<Float>? {
        guard let car = cars.first(where: { $0.customerID == id }) else { return nil }
        return car.node.simdPosition + SIMD3(0, car.node.boundingBox.max.y + 0.5, 0)
    }

    public func anchor(of prop: Prop) -> SIMD3<Float> {
        switch prop {
        case .openSign: return openSign.simdWorldPosition + SIMD3(0, 0.85, 0)
        case .staff: return staffNode.simdWorldPosition + SIMD3(0, 2.2, 0)
        case .office: return SIMD3(-9.0, 3.1, 6.0)
        case .album: return SIMD3(-4.5, 2.3, 4.6)
        }
    }

    public func prop(hitAt point: CGPoint, in view: SCNView) -> Prop? {
        let hits = view.hitTest(point, options: [.rootNode: propNode, .searchMode: SCNHitTestSearchMode.closest.rawValue])
        var node = hits.first?.node
        while let n = node {
            if let name = n.name, let p = Prop(rawValue: name) { return p }
            node = n.parent
        }
        return nil
    }

    /// 呼び込みの身ぶり
    public func cheer() {
        staffArm.removeAllActions()
        staffArm.runAction(.sequence([
            .rotateTo(x: 0, y: 0, z: 2.7, duration: 0.15),
            .repeat(.sequence([.rotateTo(x: 0, y: 0, z: 2.1, duration: 0.18), .rotateTo(x: 0, y: 0, z: 2.8, duration: 0.18)]), count: 6),
            .rotateTo(x: 0, y: 0, z: 0.35, duration: 0.3),
        ]))
        staffNode.runAction(.sequence([
            .moveBy(x: 0, y: 0.3, z: 0, duration: 0.14), .moveBy(x: 0, y: -0.3, z: 0, duration: 0.14),
            .moveBy(x: 0, y: 0.3, z: 0, duration: 0.14), .moveBy(x: 0, y: -0.3, z: 0, duration: 0.14),
        ]))
    }

    /// 店先の札
    public enum ShopSign: Sendable { case open, lastOrder, closed }

    /// 札を掛け替える（営業中 / 受付終了 / 準備中）
    public func setSign(_ sign: ShopSign, animated: Bool) {
        let open = sign != .closed
        closedProps.isHidden = open
        barrierNode.isHidden = open
        if let board = openSign.childNode(withName: "board", recursively: true) {
            let flip = { (b: SCNNode) in
                b.geometry?.materials[2].diffuse.contents = Self.signFaces[sign == .lastOrder ? 1 : 0]
            }
            let angle: CGFloat = open ? 0 : .pi
            if animated {
                board.runAction(.sequence([
                    .rotateTo(x: 0, y: .pi / 2, z: 0, duration: 0.22),
                    .run { n in flip(n) },
                    .rotateTo(x: 0, y: angle, z: 0, duration: 0.28),
                ]))
            } else {
                flip(board)
                board.eulerAngles.y = Float(angle)
            }
        }
        staffNode.isHidden = !open
        signNode.enumerateHierarchy { n, _ in
            n.geometry?.materials.forEach { if $0.name == "lit" { $0.emission.intensity = open ? 0.8 : 0 } }
        }
        itemsNode.enumerateHierarchy { n, _ in
            n.geometry?.materials.forEach { if $0.name == "led" { $0.multiply.contents = open ? UIColor.white : UIColor(white: 0.12, alpha: 1) } }
        }
    }

    private static let signFaces: [UIImage] = [
        SceneArt.sign("営業中", bg: "#C62B30", fg: "#FFF4D6", size: CGSize(width: 480, height: 344)),
        SceneArt.sign("受付終了", bg: "#D9822B", fg: "#FFF8E6", size: CGSize(width: 480, height: 344)),
    ]

    // MARK: - 人（運転手・鍵を預かるスタッフ）

    enum Hat { case none, cap, police, helmet, cowboy, topHat, chauffeur, bandana }

    struct PersonLook {
        var top: String
        var pants = "#2C3340"
        var skin = "#F0C8A0"
        var hair = "#2B2420"
        var hat = Hat.none
        var hatColor = "#2B2420"
        /// 胸の帯・エプロン・ネクタイなどの差し色
        var accent: String?
        var sunglasses = false
    }

    static let staffLook = PersonLook(top: "#E8483A", pants: "#27406B", hair: "#3A2A20", hat: .cap, hatColor: "#E8483A", accent: "#FFFFFF")

    /// 車の持ち主らしい服装
    static func driverLook(for vehicleID: String) -> PersonLook {
        switch vehicleID {
        case "01_kei_suv": return PersonLook(top: "#5E8C61", pants: "#8A7550", hair: "#5A3A22", hat: .cap, hatColor: "#3F6E9A")
        case "02_kei_van": return PersonLook(top: "#2E7D4F", pants: "#3A3F47", hat: .cap, hatColor: "#2E7D4F", accent: "#F2C230")
        case "03_sports_coupe": return PersonLook(top: "#1B1B1F", pants: "#23262B", skin: "#E8BE96", hair: "#C9A24B", accent: "#C62B30", sunglasses: true)
        case "04_fire_truck": return PersonLook(top: "#E06A1B", pants: "#E06A1B", hat: .helmet, hatColor: "#D9DDE2", accent: "#F4E04D")
        case "05_ambulance": return PersonLook(top: "#F4F6F8", pants: "#2F5FA8", hat: .helmet, hatColor: "#F4F6F8", accent: "#2F5FA8")
        case "06_police_patrol": return PersonLook(top: "#1D3157", pants: "#16243F", hat: .police, hatColor: "#16243F", accent: "#E0C36A")
        case "07_garbage_truck": return PersonLook(top: "#4F9BC4", pants: "#4F9BC4", skin: "#E8BE96", hat: .bandana, hatColor: "#F4F4F0", accent: "#F2E24B")
        case "08_city_bus": return PersonLook(top: "#33415C", pants: "#2A3349", hat: .chauffeur, hatColor: "#2A3349", accent: "#FFFFFF")
        case "09_pickup_4x4": return PersonLook(top: "#B0413A", pants: "#34568B", skin: "#D9A878", hat: .cowboy, hatColor: "#8A5A34", accent: "#F2E6D0")
        case "10_vintage_car": return PersonLook(top: "#3A3A42", pants: "#4A4A54", hair: "#D8D8D8", hat: .topHat, hatColor: "#17171B", accent: "#7A1020")
        default: return PersonLook(top: "#2F4B7C")
        }
    }

    private var staffHome: SIMD2<Float> { SIMD2(1.55, -6.4) }
    static let loungeDoor = SIMD2<Float>(8.2, 5.7)

    func makePerson(_ look: PersonLook) -> SCNNode {
        let p = SCNNode()
        func add(_ g: SCNGeometry, _ hex: String, _ x: Float, _ y: Float, _ z: Float, rx: Float = 0) {
            g.materials = [solid(hex)]
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(x, y, z)
            n.eulerAngles.x = rx
            p.addChildNode(n)
        }
        for s: Float in [-1, 1] {
            let leg = SCNNode(geometry: capsule(0.075, 0.72, look.pants))
            leg.pivot = SCNMatrix4MakeTranslation(0, 0.3, 0)
            leg.position = SCNVector3(s * 0.09, 0.7, 0)
            leg.runAction(.repeatForever(.sequence([
                .rotateTo(x: CGFloat(s) * 0.55, y: 0, z: 0, duration: 0.26), .rotateTo(x: CGFloat(-s) * 0.55, y: 0, z: 0, duration: 0.26),
            ])))
            p.addChildNode(leg)
            let arm = SCNNode(geometry: capsule(0.06, 0.56, look.top))
            arm.pivot = SCNMatrix4MakeTranslation(0, 0.22, 0)
            arm.position = SCNVector3(s * 0.235, 1.3, 0)
            arm.eulerAngles.z = s * 0.14
            arm.runAction(.repeatForever(.sequence([
                .rotateTo(x: CGFloat(-s) * 0.5, y: 0, z: CGFloat(s) * 0.14, duration: 0.26), .rotateTo(x: CGFloat(s) * 0.5, y: 0, z: CGFloat(s) * 0.14, duration: 0.26),
            ])))
            p.addChildNode(arm)
        }
        add(SCNCapsule(capRadius: 0.19, height: 0.72), look.top, 0, 1.02, 0)
        if let accent = look.accent {
            add(SCNCylinder(radius: 0.196, height: 0.07), accent, 0, 1.06, 0)
            add(SCNBox(width: 0.07, height: 0.3, length: 0.03, chamferRadius: 0.01), accent, 0, 1.17, 0.175)
        }
        let head = SCNSphere(radius: 0.155)
        head.segmentCount = 18
        add(head, look.skin, 0, 1.54, 0)
        let hair = SCNSphere(radius: 0.16)
        hair.segmentCount = 18
        add(hair, look.hair, 0, 1.575, -0.035)
        if look.sunglasses { add(SCNBox(width: 0.24, height: 0.055, length: 0.05, chamferRadius: 0.02), "#111114", 0, 1.57, 0.135) }
        switch look.hat {
        case .none: break
        case .cap:
            add(SCNCylinder(radius: 0.165, height: 0.11), look.hatColor, 0, 1.69, -0.01)
            add(SCNBox(width: 0.22, height: 0.02, length: 0.16, chamferRadius: 0.01), look.hatColor, 0, 1.65, 0.19)
        case .police, .chauffeur:
            add(SCNCylinder(radius: 0.15, height: 0.08), look.hatColor, 0, 1.68, 0)
            add(SCNCylinder(radius: 0.215, height: 0.05), look.hatColor, 0, 1.745, 0)
            add(SCNCylinder(radius: 0.155, height: 0.025), look.hat == .police ? "#E0C36A" : "#FFFFFF", 0, 1.655, 0)
            add(SCNBox(width: 0.2, height: 0.015, length: 0.1, chamferRadius: 0.005), "#101014", 0, 1.645, 0.17)
            if look.hat == .police { add(SCNSphere(radius: 0.035), "#F2D06A", 0, 1.715, 0.19) }
        case .helmet:
            add(SCNSphere(radius: 0.19), look.hatColor, 0, 1.63, -0.01)
            add(SCNCylinder(radius: 0.235, height: 0.03), look.hatColor, 0, 1.6, -0.02)
            add(SCNBox(width: 0.09, height: 0.07, length: 0.03, chamferRadius: 0.01), look.accent ?? "#C62B30", 0, 1.68, 0.175)
        case .cowboy:
            add(SCNCylinder(radius: 0.31, height: 0.025), look.hatColor, 0, 1.66, 0)
            add(SCNCone(topRadius: 0.12, bottomRadius: 0.17, height: 0.2), look.hatColor, 0, 1.76, 0)
            add(SCNCylinder(radius: 0.172, height: 0.035), "#3A2414", 0, 1.69, 0)
        case .topHat:
            add(SCNCylinder(radius: 0.24, height: 0.02), look.hatColor, 0, 1.67, 0)
            add(SCNCylinder(radius: 0.15, height: 0.28), look.hatColor, 0, 1.81, 0)
            add(SCNCylinder(radius: 0.153, height: 0.04), look.accent ?? "#7A1020", 0, 1.71, 0)
        case .bandana:
            add(SCNCylinder(radius: 0.166, height: 0.07), look.hatColor, 0, 1.64, 0)
        }
        p.enumerateChildNodes { n, _ in n.categoryBitMask = Self.cityMask; n.castsShadow = false }
        return p
    }

    /// 点を順に歩き、着いたら消える
    private func walk(_ person: SCNNode, _ points: [SIMD2<Float>], speed: Float, done: @escaping @MainActor () -> Void) {
        guard let first = points.first else { done(); return }
        person.position = SCNVector3(first.x, 0, first.y)
        peopleNode.addChildNode(person)
        var actions: [SCNAction] = []
        for (a, b) in zip(points, points.dropFirst()) {
            let d = b - a, len = simd_length(d)
            guard len > 0.02 else { continue }
            actions.append(.rotateTo(x: 0, y: CGFloat(atan2(d.x, d.y)), z: 0, duration: 0.12, usesShortestUnitArc: true))
            actions.append(.move(to: SCNVector3(b.x, 0, b.y), duration: Double(len / speed)))
        }
        person.runAction(.sequence(actions)) { [weak person] in
            DispatchQueue.main.async {
                guard let person, person.parent != nil else { return }
                person.removeFromParentNode()
                done()
            }
        }
    }

    /// 歩く人の通り道: 車の間の通路を抜けて店の奥へ
    private func aisle(_ x: Float) -> Float { x >= 0 ? 3 : -3 }

    private func loungeRoute(from p: SIMD2<Float>) -> [SIMD2<Float>] {
        let a = aisle(p.x)
        return [p, SIMD2(p.x, -3.1), SIMD2(a, -3.1), SIMD2(a, 4.9), SIMD2(Self.loungeDoor.x, 4.9), Self.loungeDoor]
    }

    /// 運転手が降り、スタッフに鍵を渡して休憩室へ
    public func driverGoesToLounge(_ id: UUID, vehicleID: String, done: @escaping @MainActor () -> Void) {
        guard let car = cars.first(where: { $0.customerID == id }), let spot = car.spot else { return }
        let door = SIMD2<Float>(spot.x + 1.35, spot.z + 0.4), meet = SIMD2<Float>(spot.x + 1.35, spot.z + 2.3)
        let staffSpot = SIMD2<Float>(meet.x + 0.6, meet.y)
        // スタッフが受け取りに来て、戻る
        walk(makePerson(Self.staffLook), [staffHome, SIMD2(staffHome.x, -3.2), SIMD2(staffSpot.x, -3.2), staffSpot], speed: 3.2) { [weak self] in
            guard let self else { return }
            self.keyPop(at: SIMD3(meet.x + 0.3, 1.9, meet.y))
            self.walk(self.makePerson(Self.staffLook), [staffSpot, SIMD2(staffSpot.x, -3.2), SIMD2(self.staffHome.x, -3.2), self.staffHome], speed: 2.6) {}
            self.walk(self.makePerson(Self.driverLook(for: vehicleID)), self.loungeRoute(from: meet), speed: 2.2, done: done)
        }
        let waiting = makePerson(Self.driverLook(for: vehicleID))
        waiting.position = SCNVector3(door.x, 0, door.y)
        walk(waiting, [door, meet, SIMD2(meet.x + 0.01, meet.y + 0.03)], speed: 1.1) {}
    }

    /// 休憩室から車へ戻る
    public func driverReturns(vehicleID: String, toBay bay: Int, done: @escaping @MainActor () -> Void) {
        let x = ParkingSpot.bay(bay).x
        let a = aisle(x)
        walk(makePerson(Self.driverLook(for: vehicleID)),
             [Self.loungeDoor, SIMD2(Self.loungeDoor.x, 4.9), SIMD2(a, 4.9), SIMD2(x + 1.4, 3.6), SIMD2(x + 1.4, 0.4)], speed: 4.2, done: done)
    }

    private func keyPop(at p: SIMD3<Float>) {
        let plane = SCNPlane(width: 0.7, height: 0.7)
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = SceneArt.emoji("🔑")
        m.isDoubleSided = true
        plane.materials = [m]
        let n = SCNNode(geometry: plane)
        n.simdPosition = p
        n.constraints = [SCNBillboardConstraint()]
        peopleNode.addChildNode(n)
        n.runAction(.sequence([.moveBy(x: 0, y: 0.7, z: 0, duration: 0.9), .fadeOut(duration: 0.3), .removeFromParentNode()]))
    }

    public func customerID(hitAt point: CGPoint, in view: SCNView) -> UUID? {
        let hits = view.hitTest(point, options: [.rootNode: queueNode, .searchMode: SCNHitTestSearchMode.closest.rawValue])
        var node = hits.first?.node
        while let n = node {
            if let name = n.name, name.hasPrefix("Customer_") { return UUID(uuidString: String(name.dropFirst(9))) }
            node = n.parent
        }
        return nil
    }

    /// 街区が変わったら、前の通りの車をすべて消して流し直す
    private func resetTraffic() {
        for c in cars { c.node.removeFromParentNode() }
        cars.removeAll()
        peopleNode.childNodes.forEach { $0.removeFromParentNode() }
        apronOwner = nil
        holdOwner = nil
        prefilled = false
    }

    // MARK: - 毎フレーム

    public func tick(_ dt: Float, camera: SIMD3<Float>) {
        farSideNode.isHidden = camera.z < -12.5
        guard !templates.isEmpty else { return }
        if !prefilled {
            prefilled = true
            for x in [Float(-32), -19, -6, 9, 22, 35] { spawnTraffic(dir: -1, x: x) }
            for x in [Float(-34), -20, -7, 6, 19, 32] { spawnTraffic(dir: 1, x: x) }
        }
        nextNear -= dt
        nextFar -= dt
        if nextNear <= 0 { spawnTraffic(dir: -1, x: 46); nextNear = Float.random(in: 1.7...3.4) }
        if nextFar <= 0 { spawnTraffic(dir: 1, x: -46); nextFar = Float.random(in: 1.5...3.2) }

        for car in cars { step(car, dt) }
        for car in cars {
            guard !car.passed, case .lane(let dir) = car.phase, car.customerID == nil else { continue }
            let ahead = (car.node.position.x - camera.x) * dir
            if ahead > -6 {
                car.passed = true
                if abs(car.node.position.x - camera.x) < 12 {
                    onPassby?(car.halfLength > 2.4, car.node.simdPosition)
                }
            }
        }
        cars.removeAll { car in
            let gone = abs(car.node.position.x) > 60 || (car.node.position.x < -45 && car.customerID != nil)
            if gone {
                releaseApron(car)
                releaseLane(car)
                car.node.removeFromParentNode()
            }
            return gone
        }
        farSideNode.isHidden = camera.z < -12.5
    }

    private func spawnTraffic(dir: Float, x: Float) {
        // 入口が詰まっていたら流さない
        for c in cars {
            if case .lane(let d) = c.phase, d == dir, abs(c.node.position.x - x) < 10 { return }
        }
        let weights = district.traffic
        let shop = builtTier?.rawValue ?? 1
        let pool = VehicleCatalog.allVehicles.filter { templates[$0.id] != nil && ($0.exclusiveShop ?? shop) == shop }
        var r = Int.random(in: 0..<max(1, pool.reduce(0) { $0 + (weights[$1.id] ?? 1) }))
        var chosen = pool.first
        for v in pool {
            r -= weights[v.id] ?? 1
            if r < 0 { chosen = v; break }
        }
        guard let v = chosen, let color = v.colors.filter({ $0.rarity != .legend }).randomElement(),
              let node = makeCar(v, color: color, dirty: false) else { return }
        node.position = SCNVector3(x, 0, dir < 0 ? StreetLayout.nearLaneZ : StreetLayout.farLaneZ)
        node.eulerAngles.y = dir < 0 ? -.pi / 2 : .pi / 2
        trafficNode.addChildNode(node)
        cars.append(StreetCar(node: node, vehicle: v, phase: .lane(dir: dir), cruise: Float.random(in: 7.5...10.5)))
    }

    private func step(_ car: StreetCar, _ dt: Float) {
        switch car.phase {
        case .lane(let dir):
            let x = car.node.position.x
            var target = car.cruise
            // 前走車・進路上の車との車間
            for other in cars where other !== car {
                let sameLane: Bool
                var reach = other.halfLength
                if case .lane(let d) = other.phase { sameLane = d == dir } else {
                    let e = extents(other)
                    reach = e.dx
                    sameLane = dir < 0 && other.node.position.z - e.dz < -10.1
                }
                guard sameLane else { continue }
                let gap = (other.node.position.x - x) * dir - reach - car.halfLength
                guard gap > -car.halfLength, gap < 10 else { continue }
                target = min(target, max(0, (gap - 1.8) * 1.1))
            }
            // 出入りする車のために停止線で待つ
            if dir < 0, holdOwner != nil, apronOwner != ObjectIdentifier(car) {
                let toLine = x - car.halfLength - holdRange.upperBound
                // 線の1m手前を狙って止まる。少しでも越えた車は、止まらず通り抜ける
                if toLine > 0 { target = min(target, max(0, (toLine - 1.0) * 1.1)) }
            }
            if let spot = car.spot, car.customerID != nil {
                let dist = x - (spot.x + 5)
                target = min(target, 3.4 + max(0, dist) * 0.45)
                // 出庫待ちがあれば先に譲る。すでに停止線を越えた車は入りきる
                let mayEnter = holdOwner == nil || apronOwner == ObjectIdentifier(car) || x - car.halfLength < holdRange.upperBound
                // 順番は前にいる車から。後ろの車が先に取っていたら譲り受ける
                if dist < 9, mayEnter, let owner = cars.first(where: { ObjectIdentifier($0) == apronOwner }), owner !== car,
                   case .lane = owner.phase, owner.node.position.x > x {
                    apronOwner = nil
                }
                if dist < 9, !(mayEnter && takeApron(car)) {
                    // 出入口が空くまで車線で待つ
                    target = min(target, max(0, dist - 3) * 0.8)
                }
                if dist <= 0 {
                    car.phase = .entering
                    car.travelled = -dist
                    return
                }
            }
            approach(car, target, dt)
            car.node.position.x += dir * car.speed * dt

        case .entering:
            guard let spot = car.spot else { return }
            let leg = StreetLayout.entry(spot)
            let rest = leg.length - car.travelled
            approach(car, min(3.4, max(0.35, rest * 1.5)), dt)
            car.travelled += car.speed * dt
            let s = leg.sample(car.travelled)
            car.node.simdPosition = SIMD3(s.position.x, 0, s.position.y)
            car.node.eulerAngles.y = s.yaw
            if s.position.y > -7 { releaseApron(car) }
            if rest < 0.06 {
                releaseApron(car)
                car.phase = .parked
                car.node.childNode(withName: "blinker", recursively: false)?.removeFromParentNode()
                settled(car, at: spot)
            }

        case .parked, .awaitingStaff:
            break

        case .moving, .leaving:
            // 通りが空き、出入口も空いてから動きだす
            guard var motion = car.motion, motion.started || (holdLane(car) && takeApronBeforeWaiting(car)) else { return }
            let s = motion.advance(dt)
            car.motion = motion
            car.node.simdPosition = SIMD3(s.position.x, 0, s.position.y)
            car.node.eulerAngles.y = s.yaw
            if case .leaving = car.phase {
                if s.finished {
                    // 車線に合流。ここからは普通の車として流れに乗る
                    releaseApron(car)
                    releaseLane(car)
                    car.motion = nil
                    car.spot = nil
                    car.speed = 2.5
                    car.node.position.z = StreetLayout.nearLaneZ
                    car.node.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
                    car.phase = .lane(dir: -1)
                }
            } else if s.finished {
                releaseApron(car)
                releaseLane(car)
                car.motion = nil
                car.phase = .parked
                if let spot = car.spot { settled(car, at: spot) }
            }
        }
    }

    private func settled(_ car: StreetCar, at spot: ParkingSpot) {
        guard let id = car.customerID else { return }
        if car.departAfter {
            car.phase = .leaving
            car.motion = PathMotion(legs: StreetLayout.leave(spot), speed: 5.6)
        } else {
            onCustomerArrived?(id, spot)
        }
    }

    private func approach(_ car: StreetCar, _ target: Float, _ dt: Float) {
        let rate: Float = target < car.speed ? 9 : 3.2
        car.speed += max(-rate * dt, min(rate * dt, target - car.speed))
    }

    // MARK: - 店の看板・設備・白線

    public func applyShop(tier: BayTier, items: [String: Int], sign: ShopSign) {
        if builtTier != tier {
            builtTier = tier
            district = .of(tier)
            buildCity(tier)
            resetTraffic()
        }
        rebuildSign(tier: tier, neon: (items[ShopItem.neonSign.rawValue] ?? 0) > 0)
        rebuildSlots(capacity: ShopRules.waitingSlots(shop: tier.rawValue, items: items))
        rebuildBays(count: ShopRules.washBays(shop: tier.rawValue, items: items), tier: tier)
        rebuildItems(items)
        setSign(sign, animated: false)
    }

    private func rebuildSign(tier: BayTier, neon: Bool) {
        signNode.childNodes.forEach { $0.removeFromParentNode() }
        let style: (bg: String, fg: String) = [
            .streetCorner: ("#1F8F5F", "#FFF7E0"), .coveredStall: ("#0F6E8C", "#FFFFFF"),
            .neonWashBay: ("#161B33", "#48F2FF"), .flagshipStudio: ("#7A1020", "#FFE08A"),
        ][tier] ?? ("#1F8F5F", "#FFFFFF")
        let y: Float = tier == .flagshipStudio ? 5.15 : 4.6
        let board = SCNBox(width: 5.0, height: 1.05, length: 0.16, chamferRadius: 0.04)
        let face = SCNMaterial()
        face.diffuse.contents = SceneArt.sign("ピカピカ洗車", bg: style.bg, fg: style.fg, size: CGSize(width: 1000, height: 210))
        if neon || tier == .neonWashBay {
            face.name = "lit"
            face.emission.contents = face.diffuse.contents
            face.emission.intensity = 0.8
        }
        let edge = solid(style.bg)
        board.materials = [face, edge, face, edge, edge, edge]
        let n = SCNNode(geometry: board)
        n.position = SCNVector3(0, y, -3.5)
        n.categoryBitMask = Self.cityMask
        signNode.addChildNode(n)
        for x: Float in [-2.1, 2.1] { box(signNode, 0.1, y - 3.1, 0.1, x, (y + 2.9) / 2 - 0.2, -3.5, solid("#50545C")) }

        if neon {
            for (i, hex) in ["#FF3D9A", "#33E6FF"].enumerated() {
                let d = Float(i) * 0.09
                for s: Float in [-1, 1] {
                    box(signNode, 5.3 + d * 2, 0.06, 0.06, 0, y + s * (0.62 + d), -3.62, glow(hex, name: "lit"))
                    box(signNode, 0.06, 1.3 + d * 2, 0.06, s * (2.65 + d), y, -3.62, glow(hex, name: "lit"))
                }
            }
        }
    }

    private func rebuildSlots(capacity: Int) {
        slotNode.childNodes.forEach { $0.removeFromParentNode() }
        let line = solid("#F4F4F0")
        for i in 0..<capacity {
            let x = ParkingSpot.slot(i).x
            for s: Float in [-1.2, 1.2] { box(slotNode, 0.09, 0.012, 4.6, x + s, 0.012, -5.9, line) }
            box(slotNode, 2.49, 0.012, 0.09, x, 0.012, -3.6, line)
            let mark = SCNPlane(width: 1.5, height: 0.75)
            mark.materials = [cached("waitmark") {
                let m = SCNMaterial()
                m.diffuse.contents = SceneArt.sign("待", bg: "#3D434B", fg: "#F4F4F0", size: CGSize(width: 240, height: 120))
                return m
            }]
            let n = SCNNode(geometry: mark)
            n.eulerAngles = SCNVector3(-Float.pi / 2, .pi, 0)
            n.position = SCNVector3(x, 0.02, -7.4)
            n.categoryBitMask = Self.cityMask
            slotNode.addChildNode(n)
        }
    }

    /// 増設した洗車スペース（1台目は店舗本体）
    private func rebuildBays(count: Int, tier: BayTier) {
        bayNode.childNodes.forEach { $0.removeFromParentNode() }
        barrierNode.childNodes.forEach { $0.removeFromParentNode() }
        closedProps.addChildNode(barrierNode)
        let style: (post: String, roof: String, line: String) = [
            .streetCorner: ("#8A5A34", "#F26A3D", "#F4C21E"), .coveredStall: ("#1A8CAB", "#C7D3DD", "#F4C21E"),
            .neonWashBay: ("#1C2136", "#22E6FF", "#22E6FF"), .flagshipStudio: ("#E0B545", "#F5F0E6", "#E0B545"),
        ][tier] ?? ("#8A5A34", "#F26A3D", "#F4C21E")
        for i in 1..<max(2, count) where i < count {
            let x = ParkingSpot.bay(i).x
            let g = SCNNode()
            g.name = "canopy"
            let line = solid(style.line)
            for s: Float in [-1.45, 1.45] { box(g, 0.08, 0.014, 5.4, x + s, 0.012, 0, line) }
            for s: Float in [-2.7, 2.7] { box(g, 2.98, 0.014, 0.08, x, 0.012, s, line) }
            for px: Float in [-1.75, 1.75] {
                for pz: Float in [-2.6, 2.6] { box(g, 0.16, 3.2, 0.16, x + px, 1.6, pz, solid(style.post)) }
                box(g, 0.12, 0.16, 5.4, x + px, 3.2, 0, solid(style.post))
            }
            for k in 0..<5 {
                let mat = tier == .neonWashBay ? glow(style.roof, intensity: 0.5) : solid(k % 2 == 0 ? style.roof : "#FBF7EC")
                box(g, 3.9, 0.08, tier == .neonWashBay ? 0.18 : 1.1, x, 3.32, -2.2 + Float(k) * 1.1, mat)
            }
            signBoard(g, "\(i + 1)番", x: x, y: 3.75, z: -2.7, w: 1.5, h: 0.75, bg: style.post, fg: "#FFFFFF", facing: -1)
            g.enumerateChildNodes { n, _ in n.categoryBitMask = Self.cityMask; n.castsShadow = false }
            bayNode.addChildNode(g)
        }
        for i in 1..<max(2, count) where i < count {
            let x = ParkingSpot.bay(i).x
            for s: Float in [-1.2, 1.2] {
                let c = SCNCone(topRadius: 0.04, bottomRadius: 0.2, height: 0.62)
                c.materials = [solid("#E8483A")]
                let n = SCNNode(geometry: c)
                n.position = SCNVector3(x + s, 0.31, -6.0)
                n.categoryBitMask = Self.cityMask
                barrierNode.addChildNode(n)
            }
            for k in 0..<8 { box(barrierNode, 0.3, 0.09, 0.09, x - 1.05 + Float(k) * 0.3, 0.62, -6.0, solid(k % 2 == 0 ? "#F4C21E" : "#23262B")) }
        }
    }

    /// 洗車中のカメラの邪魔になる物を引っ込める
    public func hideNear(_ camera: SIMD3<Float>, activeBay: Int, washing: Bool) {
        let near: (Float, Float, Float) -> Bool = { x, z, r in
            simd_length(SIMD2(camera.x - x, camera.z - z)) < r
        }
        for (i, n) in bayNode.childNodes.enumerated() {
            let x = ParkingSpot.bay(i + 1).x
            n.isHidden = washing && (i + 1 == activeBay || near(x, 0, 4.6))
        }
        officeNode.isHidden = washing && near(-8.2, 7.6, 4.2)
        loungeNode?.isHidden = washing && near(8.2, 7.6, 4.2)
        propNode.childNode(withName: Prop.album.rawValue, recursively: false)?.isHidden = washing && near(-4.5, 4.6, 3.6)
        itemsNode.isHidden = washing && (activeBay != 0 || foregroundOpacity <= 0.01)
    }

    private func rebuildItems(_ items: [String: Int]) {
        itemsNode.childNodes.forEach { $0.removeFromParentNode() }
        loungeNode = nil
        for item in ShopItem.allCases { buildItem(item, level: items[item.rawValue] ?? 0, into: itemsNode) }
    }

    /// 設備1つぶんの見た目。カタログの写真にも使う
    func buildItem(_ item: ShopItem, level: Int, into target: SCNNode) {
        guard level > 0 else { return }
        let itemsNode = target
        func lv(_ i: ShopItem) -> Int { i == item ? level : 0 }

        // のぼり旗
        let flagSpots: [[(Float, Float)]] = [[(-4.5, -7.2), (4.5, -7.2)], [(-7.55, -7.2), (7.55, -7.2)], [(-10.4, -7.2), (10.4, -4.0)]]
        let flagHex = ["#E8344E", "#1E9BE0", "#F2A20C"]
        for l in 0..<min(3, lv(.nobori)) {
            for (x, z) in flagSpots[l] {
                cyl(itemsNode, 0.03, 2.9, x, 1.45, z, solid("#F2F2F2"))
                let cloth = SCNPlane(width: 0.6, height: 1.9)
                let m = SCNMaterial()
                m.diffuse.contents = SceneArt.verticalSign("手洗い洗車", bg: flagHex[l], fg: "#FFFFFF")
                m.isDoubleSided = true
                cloth.materials = [m]
                let pivot = SCNNode()
                pivot.position = SCNVector3(x, 1.85, z)
                pivot.eulerAngles.y = .pi
                let c = SCNNode(geometry: cloth)
                c.position.x = 0.31
                c.categoryBitMask = Self.cityMask
                pivot.addChildNode(c)
                itemsNode.addChildNode(pivot)
                let sway = Double.random(in: 0.9...1.4)
                pivot.runAction(.repeatForever(.sequence([
                    .rotateTo(x: 0, y: .pi + 0.35, z: 0.02, duration: sway),
                    .rotateTo(x: 0, y: .pi - 0.2, z: -0.02, duration: sway),
                ])))
            }
        }
        // 立て看板
        if lv(.standSign) > 0 {
            let b = SCNBox(width: 0.6, height: 0.9, length: 0.08, chamferRadius: 0.03)
            let m = SCNMaterial()
            m.diffuse.contents = SceneArt.sign("本日\n営業中", bg: "#2B2F36", fg: "#FFE9A8", size: CGSize(width: 380, height: 540))
            b.materials = [m, solid("#8A5A34"), m, solid("#8A5A34"), solid("#8A5A34"), solid("#8A5A34")]
            let n = SCNNode(geometry: b)
            n.position = SCNVector3(1.55, 0.48, -7.9)
            n.eulerAngles.x = 0.12
            n.categoryBitMask = Self.cityMask
            itemsNode.addChildNode(n)
        }
        // アドバルーン
        if lv(.adBalloon) > 0 {
            let float = SCNNode()
            float.position = SCNVector3(5.6, 10.4, 10)
            let ball = SCNSphere(radius: 1.35)
            ball.materials = [solid("#E3262E", roughness: 0.35)]
            float.addChildNode(SCNNode(geometry: ball))
            let banner = SCNPlane(width: 1.15, height: 4.0)
            let m = SCNMaterial()
            m.diffuse.contents = SceneArt.verticalSign("新装開店ピカピカ", bg: "#FFFFFF", fg: "#D81F2C")
            m.isDoubleSided = true
            m.lightingModel = .constant
            banner.materials = [m]
            let bn = SCNNode(geometry: banner)
            bn.position.y = -3.6
            bn.eulerAngles.y = .pi
            float.addChildNode(bn)
            float.enumerateChildNodes { n, _ in n.categoryBitMask = Self.cityMask; n.castsShadow = false }
            float.runAction(.repeatForever(.sequence([.moveBy(x: 0.5, y: 0.35, z: 0, duration: 3), .moveBy(x: -0.5, y: -0.35, z: 0, duration: 3.2)])))
            itemsNode.addChildNode(float)
            cyl(itemsNode, 0.02, 6.2, 5.8, 3.1, 10, solid("#DDDDDD"))
        }
        // LEDビジョン
        for l in 0..<min(2, lv(.ledBillboard)) {
            let x: Float = l == 0 ? -10.45 : 10.45
            cyl(itemsNode, 0.16, 5.0, x, 2.5, -6.2, solid("#4A4F58"))
            let b = SCNBox(width: 3.4, height: 2.0, length: 0.22, chamferRadius: 0.04)
            let m = SCNMaterial()
            m.name = "led"
            m.lightingModel = .constant
            let frames = [
                SceneArt.sign("ピッカピカ\nに洗います", bg: "#0B2A66", fg: "#7CF3FF", size: CGSize(width: 680, height: 400)),
                SceneArt.sign("手洗い洗車\nこの先すぐ", bg: "#B3122E", fg: "#FFF4C2", size: CGSize(width: 680, height: 400)),
            ]
            m.diffuse.contents = frames[0]
            let dark = solid("#22262D")
            b.materials = [m, dark, m, dark, dark, dark]
            let n = SCNNode(geometry: b)
            n.position = SCNVector3(x, 5.6, -6.2)
            n.eulerAngles.y = l == 0 ? 0.3 : -0.3
            n.categoryBitMask = Self.cityMask
            n.runAction(.repeatForever(.sequence([
                .wait(duration: 2.4), .run { _ in m.diffuse.contents = frames[1] },
                .wait(duration: 2.4), .run { _ in m.diffuse.contents = frames[0] },
            ])))
            itemsNode.addChildNode(n)
        }
        // ドライバー休憩室（Lv.1 小屋 → Lv.2 テラスカフェ → Lv.3 ラウンジ）
        if lv(.lounge) > 0 {
            let g = SCNNode()
            let level = lv(.lounge)
            if level == 1 {
                box(g, 4.0, 2.7, 3.0, 8.2, 1.35, 7.6, solid("#E9D9BE"))
                box(g, 4.4, 0.2, 3.4, 8.2, 2.8, 7.6, solid("#8C4A3C"))
                box(g, 1.7, 1.2, 0.06, 7.2, 1.4, 6.08, glow("#FFE7B0", intensity: 0.8))
                box(g, 0.9, 2.0, 0.06, 9.2, 1.0, 6.08, solid("#6B4A30"))
                box(g, 1.5, 0.08, 0.45, 7.2, 0.45, 5.7, solid("#B86B4B"))
                signBoard(g, "休憩室", x: 8.2, y: 3.3, z: 6.0, w: 2.0, h: 0.7, bg: "#6B4A30", fg: "#FFF1CF", facing: -1)
            } else if level == 2 {
                // 2階建てのカフェ。しま模様の日よけとテラス席
                box(g, 4.6, 3.0, 3.2, 8.2, 1.5, 7.7, solid("#F4E4C8"))
                box(g, 4.0, 2.2, 2.8, 8.2, 4.1, 7.8, solid("#8FB8A8"))
                box(g, 4.5, 0.2, 3.3, 8.2, 5.3, 7.8, solid("#3E5F54"))
                for k in 0..<3 {
                    box(g, 0.9, 1.2, 0.06, 7.0 + Float(k) * 1.2, 4.2, 6.38, glow("#FFE7B0", intensity: 0.8))
                }
                box(g, 2.4, 1.6, 0.06, 7.2, 1.4, 6.08, glow("#FFE7B0", intensity: 0.9))
                box(g, 0.95, 2.1, 0.06, 9.4, 1.05, 6.08, solid("#5B3B26"))
                for k in 0..<8 {
                    let a = SCNBox(width: 0.6, height: 0.05, length: 1.2, chamferRadius: 0)
                    a.materials = [solid(k % 2 == 0 ? "#2F7F6B" : "#FBF7EC")]
                    let an = SCNNode(geometry: a)
                    an.position = SCNVector3(6.1 + Float(k) * 0.6, 2.75, 5.6)
                    an.eulerAngles.x = -0.28
                    g.addChildNode(an)
                }
                box(g, 4.8, 0.1, 1.6, 8.2, 0.05, 5.2, solid("#B98A5A"))
                for x: Float in [6.6, 7.9] {
                    cyl(g, 0.4, 0.06, x, 0.75, 5.0, solid("#FBF7EC"))
                    cyl(g, 0.05, 0.75, x, 0.37, 5.0, solid("#4A4F57"))
                    for d: Float in [-0.55, 0.55] { cyl(g, 0.18, 0.45, x + d, 0.22, 5.0, solid("#C97B4A")) }
                }
                for x: Float in [5.9, 10.5] { cyl(g, 0.28, 0.5, x, 0.25, 5.3, solid("#A65B3A")); tree(g, x, 5.3, 0.45) }
                signBoard(g, "休憩カフェ", x: 8.2, y: 5.85, z: 6.3, w: 3.0, h: 0.8, bg: "#3E5F54", fg: "#FFF1CF", facing: -1)
            } else {
                // ガラス張りのラウンジ。金の縁・屋上庭園・噴水
                let glass = cached("loungeglass") {
                    let m = SCNMaterial()
                    m.diffuse.contents = SceneArt.glassFacade("#8CC6DA", columns: 8, rows: 5)
                    m.emission.contents = UIColor(red: 0.28, green: 0.22, blue: 0.12, alpha: 1)
                    m.roughness.contents = 0.15
                    m.metalness.contents = 0.3
                    return m
                }
                let gold = solid("#D8A93A", roughness: 0.25), marble = solid("#F5F0E6", roughness: 0.3)
                let body = SCNBox(width: 5.2, height: 4.6, length: 3.4, chamferRadius: 0.15)
                body.materials = [glass]
                let bn = SCNNode(geometry: body)
                bn.position = SCNVector3(8.2, 2.3, 7.8)
                g.addChildNode(bn)
                for y: Float in [0.1, 2.35, 4.6] { box(g, 5.5, 0.16, 3.7, 8.2, y, 7.8, gold) }
                for x: Float in [5.7, 7.4, 9.0, 10.7] { cyl(g, 0.16, 4.6, x, 2.3, 5.9, marble) }
                box(g, 5.6, 0.2, 1.4, 8.2, 2.5, 5.5, marble)
                box(g, 1.3, 2.2, 0.08, 8.2, 1.1, 5.98, glow("#FFE7B0", intensity: 0.9))
                box(g, 1.4, 0.03, 2.2, 8.2, 0.03, 4.7, solid("#A11B2B"))
                for (x, k): (Float, Float) in [(6.4, 0.5), (7.6, 0.38), (9.2, 0.45), (10.2, 0.5)] { tree(g, x, 7.8, k); g.childNodes.suffix(5).forEach { $0.position.y += 4.6 } }
                cyl(g, 0.8, 0.3, 5.6, 0.15, 4.2, marble)
                cyl(g, 0.65, 0.32, 5.6, 0.16, 4.2, solid("#6EC3E8", roughness: 0.1))
                cyl(g, 0.1, 0.9, 5.6, 0.45, 4.2, marble)
                cyl(g, 0.3, 0.06, 5.6, 0.9, 4.2, marble)
                signBoard(g, "VIPラウンジ", x: 8.2, y: 5.3, z: 5.9, w: 3.6, h: 0.9, bg: "#2A1B12", fg: "#F3D58C", facing: -1)
            }
            g.enumerateChildNodes { n, _ in n.categoryBitMask = Self.cityMask; n.castsShadow = false }
            itemsNode.addChildNode(g)
            if itemsNode === self.itemsNode { loungeNode = g }
        }
        // 洗車スペースの模型（カタログ用）
        if lv(.washBay) > 0, itemsNode !== self.itemsNode {
            for px: Float in [-1.75, 1.75] {
                for pz: Float in [-2.6, 2.6] { box(itemsNode, 0.16, 3.2, 0.16, px, 1.6, pz, solid("#8A5A34")) }
            }
            for k in 0..<5 { box(itemsNode, 3.9, 0.1, 1.1, 0, 3.3, -2.2 + Float(k) * 1.1, solid(k % 2 == 0 ? "#F26A3D" : "#FBF7EC")) }
            box(itemsNode, 3.2, 0.06, 5.6, 0, 0, 0, solid("#555B63"))
        }
        // 待合ベンチ
        if lv(.bench) > 0 {
            for x: Float in [-5.4, -3.8] {
                box(itemsNode, 1.3, 0.09, 0.45, x, 0.45, 8.4, solid("#A9713E"))
                box(itemsNode, 1.3, 0.4, 0.07, x, 0.75, 8.6, solid("#A9713E"))
                for s: Float in [-0.5, 0.5] { box(itemsNode, 0.08, 0.45, 0.4, x + s, 0.22, 8.4, solid("#3B4048")) }
            }
            cyl(itemsNode, 0.04, 2.5, -4.6, 1.25, 8.7, solid("#DADDE2"))
            let top = SCNCone(topRadius: 0.05, bottomRadius: 1.5, height: 0.5)
            top.materials = [solid("#F26A3D")]
            let t = SCNNode(geometry: top)
            t.position = SCNVector3(-4.6, 2.55, 8.7)
            t.categoryBitMask = Self.cityMask
            itemsNode.addChildNode(t)
        }
        // 自動販売機
        if lv(.vending) > 0 {
            box(itemsNode, 1.0, 1.85, 0.75, 4.4, 0.925, 8.4, solid("#D9232E", roughness: 0.3))
            box(itemsNode, 0.8, 0.85, 0.04, 4.4, 1.3, 8.01, glow("#EAF6FF"))
            for c in 0..<4 {
                for r in 0..<2 {
                    cyl(itemsNode, 0.06, 0.2, 4.12 + Float(c) * 0.19, 1.13 + Float(r) * 0.34, 7.97,
                        solid(["#1E9BE0", "#2FB36B", "#F2A20C", "#7A4BD1"][(c + r) % 4]))
                }
            }
        }
        // 招き猫
        if lv(.luckyCat) > 0 {
            let cat = SCNNode()
            func ball(_ r: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ hex: String, _ sy: Float = 1) -> SCNNode {
                let g = SCNSphere(radius: r)
                g.materials = [solid(hex, roughness: 0.25)]
                let n = SCNNode(geometry: g)
                n.position = SCNVector3(x, y, z)
                n.scale.y = sy
                n.categoryBitMask = Self.cityMask
                cat.addChildNode(n)
                return n
            }
            _ = ball(0.42, 0, 0.42, 0, "#FAF8F2", 1.1)
            _ = ball(0.33, 0, 1.06, 0, "#FAF8F2")
            for s: Float in [-1, 1] {
                _ = ball(0.1, s * 0.22, 1.34, 0, "#E8344E", 1.4)
                _ = ball(0.045, s * 0.12, 1.12, -0.3, "#1B1B1B")
                _ = ball(0.13, s * 0.22, 0.12, -0.28, "#FAF8F2")
            }
            _ = ball(0.1, 0, 0.82, -0.3, "#F2C230")
            _ = ball(0.17, -0.12, 0.5, -0.34, "#F2C230", 1.35)
            let paw = ball(0.12, 0.4, 1.1, -0.12, "#FAF8F2", 1.8)
            paw.runAction(.repeatForever(.sequence([.rotateTo(x: -0.7, y: 0, z: 0, duration: 0.5), .rotateTo(x: 0.1, y: 0, z: 0, duration: 0.5)])))
            cat.position = SCNVector3(-4.5, 0, -3.4)
            cat.scale = SCNVector3(0.8, 0.8, 0.8)
            itemsNode.addChildNode(cat)
        }
        // ツールラック
        if lv(.toolRack) > 0 {
            for y: Float in [0.3, 0.85, 1.4] { box(itemsNode, 0.5, 0.05, 1.5, -9.4, y, 2.0, solid("#8D949E")) }
            for z: Float in [1.3, 2.7] { box(itemsNode, 0.06, 1.6, 0.06, -9.4, 0.8, z, solid("#5A606A")) }
            for (i, hex) in ["#E8344E", "#1E9BE0", "#F2A20C", "#2FB36B"].enumerated() {
                cyl(itemsNode, 0.11, 0.3, -9.4, 0.5 + Float(i / 2) * 0.55, 1.6 + Float(i % 2) * 0.7, solid(hex))
            }
        }
    }

    func buildParkingPreview(into g: SCNNode) {
        box(g, 2.8, 0.1, 5.2, 0, 0, 0, solid("#4A4E55"))
        for s: Float in [-1.2, 1.2] { box(g, 0.12, 0.02, 4.8, s, 0.07, 0, solid("#F4F4F0")) }
        box(g, 2.5, 0.02, 0.12, 0, 0.07, 2.3, solid("#F4F4F0"))
        box(g, 1.7, 0.16, 0.22, 0, 0.14, 1.8, solid("#C9CCD2"))
        cyl(g, 0.07, 2.6, 1.6, 1.3, 1.6, solid("#DDE1E6"))
        box(g, 0.95, 0.95, 0.08, 1.6, 2.6, 1.6, solid("#1E63C8"))
        signBoard(g, "P", x: 1.6, y: 2.6, z: 1.55, w: 0.9, h: 0.9, bg: "#1E63C8", fg: "#FFFFFF", facing: -1)
    }

    // MARK: - 街並み

    private func buildCity(_ tier: BayTier) {
        for n in [nearCity, farCity] { n.childNodes.forEach { $0.removeFromParentNode() } }
        let near = SCNNode(), far = SCNNode()
        buildRoad(near)
        // 敷地の塀と事務所はどの街でも同じ位置
        let half = StreetLayout.lotHalf(shop: tier.rawValue)
        for x: Float in [-half, half] {
            box(near, 0.2, tier == .coveredStall ? 0.8 : 1.5, 16, x, tier == .coveredStall ? 0.4 : 0.75, 0.5,
                solid(tier == .neonWashBay ? "#2C2F42" : "#C8C3B8", roughness: 0.95))
        }
        switch tier {
        case .streetCorner: buildDowntown(near, far)
        case .coveredStall: buildSuburb(near, far)
        case .neonWashBay: buildNeonTown(near, far)
        case .flagshipStudio: buildBayside(near, far)
        }
        // 敷地が広い店では、隣の建物を外へずらす
        let push = half - 10.6
        if push > 0 {
            for n in near.childNodes where n.position.z > -8 && n.position.z < 12 && abs(n.position.x) > 10.7 {
                n.position.x += n.position.x > 0 ? push : -push
            }
        }
        nearCity.addChildNode(flatten(near))
        farCity.addChildNode(flatten(far))
    }

    private func buildRoad(_ g: SCNNode) {
        box(g, 130, 0.02, 6.8, 0, 0.004, -13, solid(district.road, roughness: district.isNight ? 0.35 : 0.95))
        box(g, 130, 0.03, 1.5, 0, 0.004, -8.85, solid(district.sidewalk, roughness: 0.95))
        box(g, 130, 0.03, 1.8, 0, 0.004, -17.3, solid(district.sidewalk, roughness: 0.95))
        let line = solid(district.line)
        for x in stride(from: Float(-63), through: 63, by: 4.2) { box(g, 2.1, 0.012, 0.13, x, 0.016, -13, line) }
        for z: Float in [-9.85, -16.15] { box(g, 130, 0.012, 0.12, 0, 0.016, z, line) }
        for i in 0..<7 { box(g, 0.5, 0.012, 5.6, -16.5 + Float(i) * 0.95, 0.018, -13, line) }
        for x in stride(from: Float(-60), through: 60, by: 1.6) where abs(x) > 10 {
            box(g, 1.1, 0.14, 0.12, x, 0.07, -9.55, solid(district.sidewalk))
        }
    }

    // 1. 下町商店街: 低い店並み・しま模様の日よけ・電柱
    private func buildDowntown(_ near: SCNNode, _ far: SCNNode) {
        let side: [(Float, Float, Float, String, String)] = [
            (-15.5, 8, 7.5, "#D8B48A", "珈琲"), (-24.5, 8, 11, "#A7B7C4", "歯科"), (-34, 9, 8.5, "#C98F7A", "本屋"), (-45, 10, 13, "#9FA6AE", "銀行"),
            (15.5, 8, 8.5, "#B9C7A5", "花屋"), (24.5, 8, 6.5, "#D9C7A0", "酒店"), (34, 9, 12, "#8FA3B8", "薬局"), (45, 10, 9, "#C7A6A0", "食堂"),
        ]
        for (x, w, h, hex, text) in side { building(near, x: x, z: -2.6, w: w, h: h, l: 9, hex: hex, sign: text, facing: -1) }
        for (i, x) in stride(from: Float(-44), through: 44, by: 8.8).enumerated() {
            building(near, x: x, z: 20, w: 8.2, h: [10, 14, 8, 17, 11, 9, 15][i % 7], l: 8,
                     hex: ["#B8C0C9", "#D2C3B0", "#9DB0BF", "#C4B3B8"][i % 4], sign: nil, facing: -1)
        }
        poles(near, z: -8.25, xs: [-20, 20, -38, 38])
        let row: [(Float, Float, Float, String, String)] = [
            (-40, 9, 9, "#C2A58C", "寿司"), (-30.5, 9, 13, "#AEB8C2", "書道"), (-21, 9, 8, "#D8A48C", "ラーメン"), (-12, 8, 10.5, "#B7C9B0", "美容室"),
            (-3.6, 8, 7.5, "#E0C9A6", "パン"), (5, 8, 12, "#A3B4C6", "学習塾"), (14, 9, 8.5, "#CDA9A0", "うどん"), (23.5, 9, 14, "#B4B0BC", "不動産"),
            (33, 9, 9.5, "#D4C29A", "喫茶"), (42.5, 9, 11, "#9DAFB8", "電器"),
        ]
        for (x, w, h, hex, text) in row { building(far, x: x, z: -22.8, w: w, h: h, l: 8, hex: hex, sign: text, facing: 1) }
        poles(far, z: -17.9, xs: [-28, -9, 10, 29])
        for x: Float in [-23, -4, 15, 34] { tree(far, x, -17.9, 1) }
        for x: Float in [-15, 25] { tree(near, x, -8.3, 1) }
    }

    // 2. 郊外ロードサイド: 広い空・山なみ・大型店と背の高い看板
    private func buildSuburb(_ near: SCNNode, _ far: SCNNode) {
        box(near, 130, 0.02, 60, 0, -0.002, 42, solid("#8FAE62", roughness: 1))
        box(near, 45, 0.02, 18, -33.5, 0.0, 0.8, solid("#8FAE62", roughness: 1))
        box(near, 45, 0.02, 18, 33.5, 0.0, 0.8, solid("#8FAE62", roughness: 1))
        box(far, 130, 0.02, 40, 0, -0.002, -38, solid("#9DB96E", roughness: 1))
        for (x, z, r, h, hex): (Float, Float, CGFloat, CGFloat, String) in [
            (-40, 76, 34, 17, "#5F8C74"), (-8, 92, 40, 25, "#6C8FB0"), (28, 80, 36, 18, "#5B8A6E"), (62, 74, 30, 13, "#6E9A78"), (-74, 74, 30, 13, "#6E9A78"),
        ] {
            let m = SCNCone(topRadius: 0.6, bottomRadius: r, height: h)
            m.radialSegmentCount = 24
            m.materials = [solid(hex, roughness: 1)]
            let n = SCNNode(geometry: m)
            n.position = SCNVector3(x, Float(h) / 2 - 0.5, z)
            near.addChildNode(n)
            if h > 23 {
                let cap = SCNCone(topRadius: 0.5, bottomRadius: r * 0.24, height: h * 0.24)
                cap.radialSegmentCount = 24
                cap.materials = [solid("#F3F6F8", roughness: 1)]
                let c = SCNNode(geometry: cap)
                c.position = SCNVector3(x, Float(h) * 0.885 - 0.45, z)
                near.addChildNode(c)
            }
        }
        // 背後の家並み（切妻屋根）
        for (i, x) in stride(from: Float(-36), through: 36, by: 9).enumerated() {
            house(near, x, 19 + Float(i % 3) * 3, ["#EFE3CF", "#D9E2E6", "#F3EFE6"][i % 3], ["#8C4A3C", "#4D6274", "#6B5A44"][i % 3])
        }
        for (i, x) in stride(from: Float(-40), through: 40, by: 5.5).enumerated() { tree(near, x, 14 + Float(i % 2) * 2.5, 0.8 + Float(i % 3) * 0.2) }
        let stores: [(Float, Float, String, String, String)] = [
            (-19, 14, "#E9E4DA", "#2E7D32", "ホームセンター"), (-38, 16, "#F2E7D5", "#C62828", "回転寿司"),
            (19, 13, "#EDEDED", "#1565C0", "家電館"), (37, 15, "#F3EBDD", "#EF6C00", "温泉"),
        ]
        for (x, w, wall, band, text) in stores { bigStore(near, x: x, z: -1, w: w, wall: wall, band: band, text: text, facing: -1) }
        let across: [(Float, Float, String, String, String)] = [
            (-30, 15, "#F2E7D5", "#AD1457", "ファミレス"), (-11, 14, "#EDE9E0", "#00838F", "書店"), (8, 15, "#F4EFE4", "#D84315", "牛丼"), (28, 16, "#E9EEF0", "#283593", "釣具"),
        ]
        for (x, w, wall, band, text) in across { bigStore(far, x: x, z: -27, w: w, wall: wall, band: band, text: text, facing: 1) }
        for (x, text, hex): (Float, String, String) in [(-20.5, "ドライブスルー", "#D84315"), (18.5, "P無料", "#1565C0")] {
            poleSign(far, x: x, z: -18.4, text: text, hex: hex, facing: 1)
        }
        poleSign(near, x: 12.6, z: -7.4, text: "道の駅", hex: "#2E7D32", facing: -1)
        for (i, x) in stride(from: Float(-44), through: 44, by: 8).enumerated() { tree(far, x, -19.2, 0.75 + Float(i % 2) * 0.2) }
    }

    // 3. ネオン繁華街: 夜・高いビル・縦看板・街灯
    private func buildNeonTown(_ near: SCNNode, _ far: SCNNode) {
        let names = ["居酒屋", "カラオケ", "酒場", "ゲーム", "焼肉", "映画館", "喫茶", "麻雀", "ホテル", "薬局"]
        let neon = ["#FF2E88", "#22E6FF", "#FFD21F", "#8CFF4A", "#B06BFF", "#FF7A1F"]
        func tower(_ g: SCNNode, _ x: Float, _ z: Float, _ w: Float, _ h: Float, _ l: Float, _ i: Int, _ facing: Float) {
            let hex = ["#23263C", "#2B2440", "#1E2A3D", "#302536"][i % 4]
            let mat = cached("night_\(hex)_\(Int(w))_\(Int(h))") {
                let m = SCNMaterial()
                let cols = max(3, Int(w / 1.7)), rows = max(3, Int(h / 2.2))
                m.diffuse.contents = SceneArt.nightFacade(hex, columns: cols, rows: rows, glowOnly: false)
                m.emission.contents = SceneArt.nightFacade(hex, columns: cols, rows: rows, glowOnly: true)
                return m
            }
            let b = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(l), chamferRadius: 0)
            b.materials = [mat, mat, mat, mat, solid("#15182A"), solid("#15182A")]
            let n = SCNNode(geometry: b)
            n.position = SCNVector3(x, h / 2, z)
            g.addChildNode(n)
            guard facing != 0 else { return }
            let front = z + facing * l / 2
            box(g, w * 0.86, 2.2, 0.08, x, 1.25, front + facing * 0.05, glow(["#FFE3B0", "#CFF6FF", "#FFD0E8"][i % 3], intensity: 0.85))
            box(g, w * 0.9, 0.14, 0.2, x, 2.6, front + facing * 0.1, glow(neon[i % neon.count]))
            // 縦看板
            let text = names[i % names.count], color = neon[(i * 2 + 1) % neon.count]
            let sh = Float(text.count) * 1.15
            let sign = SCNBox(width: 1.15, height: CGFloat(sh), length: 0.25, chamferRadius: 0.05)
            let m = cached("vs_\(text)_\(color)") {
                let m = SCNMaterial()
                m.lightingModel = .constant
                m.diffuse.contents = SceneArt.verticalSign(text, bg: "#12132A", fg: color)
                return m
            }
            let edge = glow(color)
            sign.materials = [m, edge, m, edge, edge, edge]
            let sn = SCNNode(geometry: sign)
            sn.position = SCNVector3(x + w * 0.36 * (i % 2 == 0 ? 1 : -1), 3.4 + sh / 2, front + facing * 0.35)
            g.addChildNode(sn)
        }
        for (i, x) in stride(from: Float(-46), through: 46, by: 9).enumerated() where abs(x) > 14 {
            tower(near, x, -2.6, 8.6, 13 + Float((i * 5) % 12), 9, i, -1)
        }
        for (i, x) in stride(from: Float(-46), through: 46, by: 9.2).enumerated() { tower(near, x, 21, 8.8, 18 + Float((i * 7) % 14), 9, i + 3, -1) }
        for (i, x) in stride(from: Float(-44), through: 44, by: 8.8).enumerated() { tower(far, x, -23, 8.4, 14 + Float((i * 5) % 13), 8, i + 1, 1) }
        for x: Float in [-30, -14, 14, 30] { lamp(near, x, -8.3, "#FFE7B8") }
        for x: Float in [-38, -22, -6, 10, 26, 42] { lamp(far, x, -17.8, "#BFE9FF") }
        // 路面に映るネオン
        for (i, x) in stride(from: Float(-40), through: 40, by: 10).enumerated() {
            let p = SCNPlane(width: 5, height: 3)
            let m = cached("puddle\(i % 3)") {
                let m = SCNMaterial()
                m.lightingModel = .constant
                m.diffuse.contents = SceneArt.softDot((UIColor(hexString: neon[i % 3]) ?? .cyan).withAlphaComponent(0.13))
                m.writesToDepthBuffer = false
                return m
            }
            p.materials = [m]
            let n = SCNNode(geometry: p)
            n.eulerAngles.x = -.pi / 2
            n.position = SCNVector3(x, 0.03, -13.5 + Float(i % 2) * 2)
            near.addChildNode(n)
        }
    }

    // 4. 湾岸プレミアム: 夕映えの海・大橋・ガラスの塔・ヤシ並木
    private func buildBayside(_ near: SCNNode, _ far: SCNNode) {
        box(near, 160, 0.02, 60, 0, 0.0, 44, solid("#5F8FB0", roughness: 0.15))
        box(near, 130, 0.7, 0.3, 0, 0.35, 13.4, solid("#F2EADB"))
        for x in stride(from: Float(-42), through: 42, by: 2.4) { cyl(near, 0.07, 0.9, x, 0.5, 13.0, solid("#F7F1E4")) }
        // 吊り橋
        let white = solid("#F5F1EA")
        box(near, 150, 0.5, 2.0, 0, 6.2, 50, white)
        for x: Float in [-20, 20] {
            for z: Float in [49.2, 50.8] { box(near, 1.2, 20, 0.6, x, 10, z, white) }
            box(near, 1.2, 0.8, 2.4, x, 17.5, 50, white)
        }
        for i in 0..<40 {
            let x = -60 + Float(i) * 3.08
            let u = abs(x) <= 20 ? (x / 20) * (x / 20) : (1 - min(1, (abs(x) - 20) / 38)) * (1 - min(1, (abs(x) - 20) / 38))
            let top = 7.2 + 12 * u
            box(near, 0.1, top - 6.2, 0.1, x, (top + 6.2) / 2, 50, white)
            box(near, 3.1, 0.22, 0.22, x, top, 50, white)
        }
        for (i, x) in stride(from: Float(-56), through: 56, by: 7).enumerated() {
            box(near, 4.4, 5 + Float((i * 5) % 11), 4, x, (5 + Float((i * 5) % 11)) / 2, 74, solid(["#8E93AE", "#A29BB0", "#7F8AA6"][i % 3], roughness: 1))
        }
        func glassTower(_ g: SCNNode, _ x: Float, _ z: Float, _ w: Float, _ h: Float, _ l: Float, _ i: Int) {
            let tint = ["#7FB4CF", "#9CC3CC", "#B7B9D6"][i % 3]
            let mat = cached("glass_\(tint)_\(Int(w))_\(Int(h))") {
                let m = SCNMaterial()
                m.diffuse.contents = SceneArt.glassFacade(tint, columns: max(4, Int(w)), rows: max(6, Int(h / 1.6)))
                m.roughness.contents = 0.18
                m.metalness.contents = 0.35
                return m
            }
            let b = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(l), chamferRadius: 0.2)
            b.materials = [mat]
            let n = SCNNode(geometry: b)
            n.position = SCNVector3(x, h / 2, z)
            g.addChildNode(n)
        }
        func boutique(_ g: SCNNode, _ x: Float, _ z: Float, _ text: String, _ i: Int, _ facing: Float) {
            let w: Float = 8.4, h: Float = 5.2, l: Float = 7
            let front = z + facing * l / 2
            box(g, w, h, l, x, h / 2, z, solid(["#F3ECDF", "#E7E1D8", "#EFE3D6"][i % 3], roughness: 0.4))
            box(g, w + 0.3, 0.3, l + 0.3, x, h, z, solid("#C9A24B", roughness: 0.3))
            for k in 0..<3 {
                let wx = x - 2.6 + Float(k) * 2.6
                box(g, 2.1, 3.0, 0.08, wx, 1.75, front + facing * 0.05, glow("#FFE9C6", intensity: 0.55))
                box(g, 2.25, 0.12, 0.2, wx, 3.35, front + facing * 0.1, solid("#C9A24B", roughness: 0.3))
            }
            signBoard(g, text, x: x, y: 4.25, z: front + facing * 0.12, w: 4.4, h: 0.8, bg: "#2A2230", fg: "#F3D58C", facing: facing)
        }
        for (i, x) in [Float(-16), -26, -36, 16, 26, 36].enumerated() {
            boutique(near, x, -2.6, ["宝石", "紳士服", "時計", "香水", "画廊", "ワイン"][i], i, -1)
            glassTower(near, x, 8, 8, 20 + Float((i * 7) % 13), 7, i)
        }
        for (i, x) in stride(from: Float(-36), through: 36, by: 9).enumerated() {
            boutique(far, x, -22.6, ["宝飾", "靴", "革製品", "洋菓子", "花束", "眼鏡", "茶房", "画廊", "仕立"][i % 9], i, 1)
            glassTower(far, x, -31, 8, 18 + Float((i * 5) % 14), 7, i + 1)
        }
        for x: Float in [-31, -21, -12.6, 12.6, 21, 31] { palm(near, x, -8.4) }
        for x: Float in [-32, -23, -14, -4.5, 4.5, 14, 23, 32] { palm(far, x, -17.9) }
        for x: Float in [-8.6, 8.6] { palm(near, x, 11.6) }
    }

    // MARK: 街の部品

    private func poles(_ g: SCNNode, z: Float, xs: [Float]) {
        let pole = solid("#8B8A86")
        for x in xs {
            cyl(g, 0.13, 8, x, 4, z, pole)
            box(g, 1.7, 0.1, 0.1, x, 7.5, z, pole)
            cyl(g, 0.22, 0.6, x + 0.35, 6.6, z, solid("#A9ADB2"))
        }
        for w: Float in [-0.6, 0.6] { box(g, 110, 0.025, 0.025, 0, 7.55, z + w * 0.2, solid("#2B2D30")) }
    }

    private func tree(_ g: SCNNode, _ x: Float, _ z: Float, _ k: Float) {
        cyl(g, 0.13, CGFloat(1.7 * k), x, 0.85 * k, z, solid("#6B4A30"))
        for (dx, y, r): (Float, Float, Float) in [(0, 2.5, 1.0), (0.55, 2.2, 0.7), (-0.5, 2.25, 0.75), (0.1, 3.2, 0.7)] {
            let s = SCNSphere(radius: CGFloat(r * k))
            s.segmentCount = 10
            s.materials = [solid("#4C9A57", roughness: 0.95)]
            let n = SCNNode(geometry: s)
            n.position = SCNVector3(x + dx * k, y * k, z)
            g.addChildNode(n)
        }
    }

    private func palm(_ g: SCNNode, _ x: Float, _ z: Float) {
        for i in 0..<5 { cyl(g, CGFloat(0.17 - Float(i) * 0.015), 1.0, x + Float(i * i) * 0.018, 0.5 + Float(i) * 0.95, z, solid("#9A7B54", roughness: 1)) }
        for i in 0..<8 {
            let a = Float(i) * .pi / 4
            let leaf = SCNBox(width: 0.42, height: 0.05, length: 1.9, chamferRadius: 0.02)
            leaf.materials = [solid(i % 2 == 0 ? "#3F8F52" : "#52A35F", roughness: 0.9)]
            let n = SCNNode(geometry: leaf)
            n.pivot = SCNMatrix4MakeTranslation(0, 0, -0.9)
            n.position = SCNVector3(x + 0.29, 4.75, z)
            n.eulerAngles = SCNVector3(0.5, a, 0)
            g.addChildNode(n)
        }
    }

    private func lamp(_ g: SCNNode, _ x: Float, _ z: Float, _ hex: String) {
        cyl(g, 0.07, 4.4, x, 2.2, z, solid("#1C1F2C"))
        box(g, 0.9, 0.08, 0.08, x, 4.4, z, solid("#1C1F2C"))
        for s: Float in [-0.4, 0.4] {
            let b = SCNSphere(radius: 0.2)
            b.segmentCount = 12
            b.materials = [glow(hex)]
            let n = SCNNode(geometry: b)
            n.position = SCNVector3(x + s, 4.2, z)
            g.addChildNode(n)
        }
    }

    private func house(_ g: SCNNode, _ x: Float, _ z: Float, _ wall: String, _ roof: String) {
        box(g, 6, 3.4, 5, x, 1.7, z, solid(wall))
        let r = SCNPyramid(width: 7, height: 2.2, length: 6)
        r.materials = [solid(roof, roughness: 0.9)]
        let n = SCNNode(geometry: r)
        n.position = SCNVector3(x, 3.4, z)
        g.addChildNode(n)
        for dx: Float in [-1.6, 1.6] { box(g, 1.2, 1.1, 0.06, x + dx, 1.9, z - 2.53, solid("#8FB4C6")) }
    }

    private func bigStore(_ g: SCNNode, x: Float, z: Float, w: Float, wall: String, band: String, text: String, facing: Float) {
        let l: Float = 10, h: Float = 4.6, front = z + facing * l / 2
        box(g, w, h, l, x, h / 2, z, solid(wall))
        box(g, w + 0.3, 1.5, 0.3, x, h - 0.2, front, solid(band))
        signBoard(g, text, x: x, y: h - 0.2, z: front + facing * 0.17, w: min(w * 0.7, Float(text.count) * 1.35), h: 1.2, bg: band, fg: "#FFFFFF", facing: facing)
        box(g, w * 0.8, 2.2, 0.08, x, 1.3, front + facing * 0.05, glow("#DDEFF5", intensity: 0.25))
        for k in 0..<Int(w / 2) { box(g, 0.1, 2.3, 0.14, x - w * 0.4 + Float(k) * 2 * 0.8 + 0.4, 1.25, front + facing * 0.08, solid("#5C6670")) }
    }

    private func poleSign(_ g: SCNNode, x: Float, z: Float, text: String, hex: String, facing: Float) {
        for s: Float in [-0.9, 0.9] { cyl(g, 0.12, 6.6, x + s, 3.3, z, solid("#9AA0A6")) }
        box(g, 3.4, 1.9, 0.3, x, 6.8, z, solid(hex))
        signBoard(g, text, x: x, y: 6.8, z: z + facing * 0.17, w: 3.2, h: 1.7, bg: hex, fg: "#FFFFFF", facing: facing)
    }

    private func signBoard(_ g: SCNNode, _ text: String, x: Float, y: Float, z: Float, w: Float, h: Float, bg: String, fg: String, facing: Float) {
        let board = SCNPlane(width: CGFloat(w), height: CGFloat(h))
        board.materials = [cached("sb_\(text)_\(bg)_\(w)") {
            let m = SCNMaterial()
            m.diffuse.contents = SceneArt.sign(text, bg: bg, fg: fg, size: CGSize(width: CGFloat(w) * 110, height: CGFloat(h) * 110))
            return m
        }]
        let n = SCNNode(geometry: board)
        n.position = SCNVector3(x, y, z)
        n.eulerAngles.y = facing > 0 ? 0 : .pi
        g.addChildNode(n)
    }

    private func building(_ g: SCNNode, x: Float, z: Float, w: Float, h: Float, l: Float, hex: String, sign: String?, facing: Float) {
        let facade = cached("facade_\(hex)_\(Int(w))_\(Int(h))") {
            let m = SCNMaterial()
            m.diffuse.contents = SceneArt.facade(hex, columns: max(2, Int(w / 2)), rows: max(1, Int((h - 3) / 2.6)))
            m.roughness.contents = 0.9
            return m
        }
        let plain = solid(hex, roughness: 0.95)
        let b = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(l), chamferRadius: 0)
        b.materials = [facade, facade, facade, facade, solid("#7C828A"), plain]
        let n = SCNNode(geometry: b)
        n.position = SCNVector3(x, h / 2, z)
        g.addChildNode(n)
        guard let sign else { return }
        let front = z + facing * l / 2
        box(g, w * 0.82, 1.9, 0.08, x, 1.15, front + facing * 0.04, glow("#FFF1CF", intensity: 0.35))
        box(g, 0.12, 2.0, 0.12, x, 1.1, front + facing * 0.07, solid("#4A3A2E"))
        for i in 0..<8 {
            let sw = w * 0.9 / 8
            let a = SCNBox(width: CGFloat(sw), height: 0.06, length: 1.1, chamferRadius: 0)
            a.materials = [i % 2 == 0 ? solid(["#D9434F", "#2F7FC1", "#2E9A67", "#E0912A"][abs(Int(x)) % 4]) : solid("#FBF7EC")]
            let an = SCNNode(geometry: a)
            an.position = SCNVector3(x - w * 0.45 + sw * (Float(i) + 0.5), 2.35, front + facing * 0.5)
            an.eulerAngles.x = facing * 0.28
            g.addChildNode(an)
        }
        signBoard(g, sign, x: x, y: 2.95, z: front + facing * 0.1, w: w * 0.6, h: 0.75, bg: "#2A2E36", fg: "#FFF3D0", facing: facing)
    }

    // MARK: - 店先の小道具（触って操作するもの）

    private func tagged(_ prop: Prop, _ node: SCNNode, into parent: SCNNode) {
        node.name = prop.rawValue
        parent.addChildNode(node)
    }

    private func buildProps() {
        // 営業札: 支柱に吊るした板。裏返すと準備中
        openSign.position = SCNVector3(-1.55, 0, -7.2)
        cyl(openSign, 0.055, 2.8, 0, 1.4, 0, solid("#5B4331"))
        box(openSign, 1.0, 0.08, 0.08, 0, 2.72, 0, solid("#5B4331"))
        cyl(openSign, 0.3, 0.08, 0, 0.04, 0, solid("#3A3F47"))
        let board = SCNBox(width: 0.92, height: 0.68, length: 0.07, chamferRadius: 0.03)
        func face(_ text: String, _ bg: String, _ fg: String) -> SCNMaterial {
            let m = SCNMaterial()
            m.diffuse.contents = SceneArt.sign(text, bg: bg, fg: fg, size: CGSize(width: 480, height: 344))
            return m
        }
        let wood = solid("#8A5A34")
        // 道路側は -z 面
        board.materials = [face("準備中", "#4A4F57", "#F2EBDD"), wood, face("営業中", "#C62B30", "#FFF4D6"), wood, wood, wood]
        let bn = SCNNode(geometry: board)
        bn.name = "board"
        bn.position = SCNVector3(0, 2.28, -0.02)
        openSign.addChildNode(bn)
        tagged(.openSign, openSign, into: propNode)

        // 閉店中: 入口をふさぐバー
        for (x, hex) in [(Float(-1.5), "#E8483A"), (1.5, "#E8483A")] {
            let c = SCNCone(topRadius: 0.04, bottomRadius: 0.2, height: 0.62)
            c.materials = [solid(hex)]
            let n = SCNNode(geometry: c)
            n.position = SCNVector3(x, 0.31, -6.0)
            closedProps.addChildNode(n)
        }
        for i in 0..<10 { box(closedProps, 0.3, 0.09, 0.09, -1.35 + Float(i) * 0.3, 0.62, -6.0, solid(i % 2 == 0 ? "#F4C21E" : "#23262B")) }
        let notice = SCNBox(width: 2.5, height: 1.05, length: 0.05, chamferRadius: 0.02)
        let nm = SCNMaterial()
        nm.diffuse.contents = SceneArt.sign("本日は\n閉店しました", bg: "#FFFBEF", fg: "#B3262B", size: CGSize(width: 800, height: 336))
        notice.materials = [solid("#E8DFC8"), solid("#E8DFC8"), nm, solid("#E8DFC8"), solid("#E8DFC8"), solid("#E8DFC8")]
        let nn = SCNNode(geometry: notice)
        nn.position = SCNVector3(0, 1.2, -6.05)
        closedProps.addChildNode(nn)
        propNode.addChildNode(closedProps)

        // 呼び込みのスタッフ
        staffNode.position = SCNVector3(1.55, 0, -6.4)
        staffNode.eulerAngles.y = .pi
        for s: Float in [-1, 1] {
            let leg = SCNNode(geometry: capsule(0.085, 0.75, "#27406B"))
            leg.position = SCNVector3(s * 0.1, 0.38, 0)
            staffNode.addChildNode(leg)
        }
        let torso = SCNNode(geometry: capsule(0.21, 0.78, "#E8483A"))
        torso.position.y = 1.02
        staffNode.addChildNode(torso)
        let apron = SCNNode(geometry: SCNBox(width: 0.3, height: 0.42, length: 0.06, chamferRadius: 0.02))
        apron.geometry?.materials = [solid("#FFFFFF")]
        apron.position = SCNVector3(0, 0.95, 0.19)
        staffNode.addChildNode(apron)
        for (r, y, hex): (CGFloat, Float, String) in [(0.165, 1.56, "#F2D0AE"), (0.168, 1.62, "#E8483A")] {
            let sp = SCNSphere(radius: r)
            sp.segmentCount = 18
            sp.materials = [solid(hex)]
            let n = SCNNode(geometry: sp)
            n.position = SCNVector3(0, y, r > 0.166 ? -0.02 : 0)
            staffNode.addChildNode(n)
        }
        let brim = SCNNode(geometry: SCNCylinder(radius: 0.15, height: 0.03))
        brim.geometry?.materials = [solid("#E8483A")]
        brim.position = SCNVector3(0, 1.64, 0.15)
        staffNode.addChildNode(brim)
        for s: Float in [-1, 1] {
            let arm = s < 0 ? SCNNode() : staffArm
            arm.position = SCNVector3(s * 0.23, 1.3, 0)
            let g = SCNNode(geometry: capsule(0.065, 0.58, "#E8483A"))
            g.position.y = -0.24
            arm.addChildNode(g)
            arm.eulerAngles.z = s * 0.35
            staffNode.addChildNode(arm)
        }
        tagged(.staff, staffNode, into: propNode)

        // 図鑑の写真掲示板
        let album = SCNNode()
        album.position = SCNVector3(-4.5, 0, 4.6)
        for x: Float in [-0.5, 0.5] { cyl(album, 0.045, 1.9, x, 0.95, 0, solid("#6A4A31")) }
        box(album, 1.25, 1.0, 0.07, 0, 1.35, 0, solid("#8A5A34"))
        box(album, 1.12, 0.87, 0.02, 0, 1.35, -0.04, solid("#D8B27A"))
        for (i, hex) in ["#33B8AB", "#D6242E", "#F6C915", "#4FB4F0", "#FF7FAA", "#C9A24B"].enumerated() {
            let x = -0.34 + Float(i % 3) * 0.34, y = 1.55 - Float(i / 3) * 0.4
            box(album, 0.28, 0.32, 0.02, x, y, -0.06, solid("#FFFFFF"))
            box(album, 0.22, 0.2, 0.02, x, y + 0.03, -0.075, solid(hex))
        }
        box(album, 1.5, 0.1, 0.4, 0, 1.95, 0, solid("#C62B30"))
        tagged(.album, album, into: propNode)

        // 事務所（店づくり）
        let office = officeNode
        box(office, 3.6, 2.8, 3.0, -8.2, 1.4, 7.6, solid("#F1EBDD"))
        box(office, 3.9, 0.22, 3.3, -8.2, 2.9, 7.6, solid("#2E7D6B"))
        box(office, 1.5, 1.1, 0.06, -8.7, 1.5, 6.08, glow("#CFEAF5"))
        box(office, 0.8, 2.0, 0.06, -7.2, 1.0, 6.08, solid("#7A5A3C"))
        tagged(.office, office, into: propNode)
        propNode.enumerateChildNodes { n, _ in n.categoryBitMask = Self.cityMask; n.castsShadow = false }
    }

    private func buildPedestrians() {
        let looks: [(String, String, String)] = [
            ("#2F4B7C", "#F0C8A0", "#2B2420"), ("#C44D58", "#F2D0AE", "#5A3A22"), ("#EDEFF2", "#E8BE96", "#1E1B1A"),
            ("#5E8C61", "#F0C8A0", "#6B4A2E"), ("#8A6FB0", "#F2D0AE", "#26211F"), ("#E0A030", "#E8BE96", "#3A2C24"),
        ]
        for i in 0..<9 {
            let far = i < 6
            let parent = far ? farSideNode : rootNode
            let look = looks[i % looks.count]
            let p = SCNNode()
            for s: Float in [-1, 1] {
                let leg = SCNNode(geometry: capsule(0.075, 0.72, "#2C3340"))
                leg.position = SCNVector3(s * 0.09, 0.4, 0)
                leg.pivot = SCNMatrix4MakeTranslation(0, 0.3, 0)
                leg.position.y = 0.7
                leg.runAction(.repeatForever(.sequence([
                    .rotateTo(x: CGFloat(s) * 0.5, y: 0, z: 0, duration: 0.38), .rotateTo(x: CGFloat(-s) * 0.5, y: 0, z: 0, duration: 0.38),
                ])))
                p.addChildNode(leg)
            }
            let body = SCNNode(geometry: capsule(0.19, 0.72, look.0))
            body.position.y = 1.02
            p.addChildNode(body)
            for (r, y, z, hex): (CGFloat, Float, Float, String) in [(0.155, 1.54, 0, look.1), (0.162, 1.58, -0.03, look.2)] {
                let sp = SCNSphere(radius: r)
                sp.segmentCount = 16
                sp.materials = [solid(hex)]
                let n = SCNNode(geometry: sp)
                n.position = SCNVector3(0, y, z)
                p.addChildNode(n)
            }
            p.enumerateChildNodes { n, _ in n.categoryBitMask = Self.cityMask; n.castsShadow = false }
            let z: Float = far ? -17.3 + Float.random(in: -0.5...0.5) : -8.8
            let a: Float = far ? -32 : (i % 2 == 0 ? 11 : -34)
            let b: Float = far ? 32 : (i % 2 == 0 ? 34 : -11)
            let dir: Float = i % 2 == 0 ? 1 : -1
            let start = dir > 0 ? a : b, end = dir > 0 ? b : a
            let t0 = Float.random(in: 0...1)
            p.position = SCNVector3(start + (end - start) * t0, 0, z)
            p.eulerAngles.y = dir * .pi / 2
            let sec = Double(abs(end - start)) / Double.random(in: 1.0...1.4)
            p.runAction(.sequence([
                .move(to: SCNVector3(end, 0, z), duration: sec * Double(1 - t0)),
                .repeatForever(.sequence([.move(to: SCNVector3(start, 0, z), duration: 0), .move(to: SCNVector3(end, 0, z), duration: sec)])),
            ]))
            parent.addChildNode(p)
        }
    }

    // MARK: - 部品

    private func cached(_ key: String, _ make: () -> SCNMaterial) -> SCNMaterial {
        if let m = materials[key] { return m }
        let m = make()
        materials[key] = m
        return m
    }

    private func solid(_ hex: String, roughness: CGFloat = 0.7) -> SCNMaterial {
        cached("s\(hex)\(roughness)") {
            let m = SCNMaterial()
            m.diffuse.contents = UIColor(hexString: hex)
            m.roughness.contents = roughness
            return m
        }
    }

    private func glow(_ hex: String, intensity: CGFloat = 1, name: String? = nil) -> SCNMaterial {
        cached("g\(hex)\(intensity)\(name ?? "")") {
            let m = SCNMaterial()
            m.name = name
            m.diffuse.contents = UIColor(hexString: hex)
            m.emission.contents = UIColor(hexString: hex)
            m.emission.intensity = intensity
            return m
        }
    }

    private func box(_ g: SCNNode, _ w: Float, _ h: Float, _ l: Float, _ x: Float, _ y: Float, _ z: Float, _ m: SCNMaterial) {
        let b = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(l), chamferRadius: 0)
        b.materials = [m]
        let n = SCNNode(geometry: b)
        n.position = SCNVector3(x, y, z)
        n.categoryBitMask = Self.cityMask
        g.addChildNode(n)
    }

    private func cyl(_ g: SCNNode, _ r: CGFloat, _ h: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ m: SCNMaterial) {
        let c = SCNCylinder(radius: r, height: h)
        c.radialSegmentCount = 14
        c.materials = [m]
        let n = SCNNode(geometry: c)
        n.position = SCNVector3(x, y, z)
        n.categoryBitMask = Self.cityMask
        g.addChildNode(n)
    }

    private func capsule(_ r: CGFloat, _ h: CGFloat, _ hex: String) -> SCNGeometry {
        let c = SCNCapsule(capRadius: r, height: h)
        c.radialSegmentCount = 12
        c.materials = [solid(hex)]
        return c
    }

    private func flatten(_ g: SCNNode) -> SCNNode {
        let f = g.flattenedClone()
        f.castsShadow = false
        f.categoryBitMask = Self.cityMask
        f.enumerateChildNodes { n, _ in n.castsShadow = false; n.categoryBitMask = Self.cityMask }
        return f
    }
}

// MARK: - 手続き生成テクスチャ

enum SceneArt {
    private static func render(_ size: CGSize, _ draw: (CGContext) -> Void) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = false
        return UIGraphicsImageRenderer(size: size, format: f).image { draw($0.cgContext) }
    }

    static func softDot(_ color: UIColor) -> UIImage {
        render(CGSize(width: 64, height: 64)) { c in
            let colors = [color.cgColor, color.withAlphaComponent(0).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.15, 1]) {
                let p = CGPoint(x: 32, y: 32)
                c.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: 32, options: [])
            }
        }
    }

    /// 水流の筋。縦方向に継ぎ目なく流せる
    static func streaks() -> UIImage {
        let size = CGSize(width: 64, height: 128)
        return render(size) { c in
            var rng = SeededRNG(seed: 77)
            for _ in 0..<70 {
                let x = CGFloat(rng.nextInt(bound: 64)), y = CGFloat(rng.nextInt(bound: 128)), h = CGFloat(14 + rng.nextInt(bound: 46))
                c.setFillColor(UIColor(white: 1, alpha: 0.10 + CGFloat(rng.nextInt(bound: 30)) / 100).cgColor)
                for oy in [y, y - 128] { c.fillEllipse(in: CGRect(x: x, y: oy, width: 1.5 + CGFloat(rng.nextInt(bound: 3)), height: h)) }
            }
        }
    }

    static func emoji(_ text: String) -> UIImage {
        render(CGSize(width: 128, height: 128)) { _ in
            (text as NSString).draw(at: CGPoint(x: 8, y: 4), withAttributes: [.font: UIFont.systemFont(ofSize: 100)])
        }
    }

    static func sign(_ text: String, bg: String, fg: String, size: CGSize) -> UIImage {
        render(size) { c in
            let rect = CGRect(origin: .zero, size: size)
            c.setFillColor((UIColor(hexString: bg) ?? .black).cgColor)
            c.fill(rect)
            let fgColor = UIColor(hexString: fg) ?? .white
            c.setStrokeColor(fgColor.withAlphaComponent(0.85).cgColor)
            let inset = min(size.width, size.height) * 0.06
            c.setLineWidth(inset * 0.5)
            c.stroke(rect.insetBy(dx: inset, dy: inset))
            let lines = text.split(separator: "\n").map(String.init)
            let longest = CGFloat(lines.map(\.count).max() ?? 1)
            let fs = min((size.width - inset * 4) / longest * 0.95, (size.height - inset * 4) / CGFloat(lines.count) * 0.82)
            let font = UIFont.systemFont(ofSize: fs, weight: .black)
            for (i, line) in lines.enumerated() {
                let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: fgColor]
                let s = (line as NSString).size(withAttributes: attr)
                let y = size.height / 2 + (CGFloat(i) - CGFloat(lines.count) / 2) * fs * 1.12
                (line as NSString).draw(at: CGPoint(x: (size.width - s.width) / 2, y: y - (s.height - fs * 1.12) / 2), withAttributes: attr)
            }
        }
    }

    static func verticalSign(_ text: String, bg: String, fg: String) -> UIImage {
        let cell: CGFloat = 96
        let size = CGSize(width: 120, height: cell * CGFloat(text.count) + 24)
        return render(size) { c in
            c.setFillColor((UIColor(hexString: bg) ?? .red).cgColor)
            c.fill(CGRect(origin: .zero, size: size))
            let attr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 82, weight: .black), .foregroundColor: UIColor(hexString: fg) ?? .white,
            ]
            for (i, ch) in text.enumerated() {
                let s = (String(ch) as NSString).size(withAttributes: attr)
                (String(ch) as NSString).draw(at: CGPoint(x: (size.width - s.width) / 2, y: 12 + CGFloat(i) * cell), withAttributes: attr)
            }
        }
    }

    static func nightFacade(_ hex: String, columns: Int, rows: Int, glowOnly: Bool) -> UIImage {
        let cell = CGSize(width: 30, height: 36)
        let size = CGSize(width: cell.width * CGFloat(columns), height: cell.height * CGFloat(rows))
        return render(size) { c in
            c.setFillColor((glowOnly ? UIColor.black : (UIColor(hexString: hex) ?? .black)).cgColor)
            c.fill(CGRect(origin: .zero, size: size))
            var rng = SeededRNG(seed: UInt32(columns * 53 + rows * 19 + hex.count * 7))
            let lit = ["#FFE2A0", "#FFD07A", "#BFE8FF", "#FFC6E0"]
            for r in 0..<rows {
                for k in 0..<columns {
                    let v = rng.nextInt(bound: 10)
                    let f = CGRect(x: CGFloat(k) * cell.width + 6, y: CGFloat(r) * cell.height + 8, width: cell.width - 12, height: cell.height - 18)
                    if v < 4 {
                        let col = (UIColor(hexString: lit[rng.nextInt(bound: lit.count)]) ?? .white)
                        c.setFillColor(col.withAlphaComponent(glowOnly ? 0.85 : 1).cgColor)
                        c.fill(f)
                    } else if !glowOnly {
                        c.setFillColor(UIColor(white: 0.06, alpha: 1).cgColor)
                        c.fill(f)
                    }
                }
            }
        }
    }

    static func glassFacade(_ hex: String, columns: Int, rows: Int) -> UIImage {
        let cell = CGSize(width: 26, height: 30)
        let size = CGSize(width: cell.width * CGFloat(columns), height: cell.height * CGFloat(rows))
        return render(size) { c in
            let base = UIColor(hexString: hex) ?? .cyan
            let colors = [UIColor(red: 1, green: 0.84, blue: 0.66, alpha: 1).cgColor, base.cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.7]) {
                c.drawLinearGradient(g, start: .zero, end: CGPoint(x: size.width * 0.3, y: size.height), options: [.drawsAfterEndLocation])
            }
            var rng = SeededRNG(seed: UInt32(columns * 11 + rows * 3))
            for r in 0..<rows {
                for k in 0..<columns {
                    c.setFillColor(UIColor(white: rng.nextInt(bound: 2) == 0 ? 1 : 0, alpha: CGFloat(rng.nextInt(bound: 12)) / 100).cgColor)
                    c.fill(CGRect(x: CGFloat(k) * cell.width + 1, y: CGFloat(r) * cell.height + 1, width: cell.width - 2, height: cell.height - 2))
                }
                c.setFillColor(UIColor(white: 1, alpha: 0.35).cgColor)
                c.fill(CGRect(x: 0, y: CGFloat(r) * cell.height, width: size.width, height: 2))
            }
        }
    }

    static func facade(_ hex: String, columns: Int, rows: Int) -> UIImage {
        let cell = CGSize(width: 48, height: 56)
        let ground: CGFloat = 70
        let size = CGSize(width: cell.width * CGFloat(columns), height: cell.height * CGFloat(rows) + ground)
        return render(size) { c in
            let base = UIColor(hexString: hex) ?? .gray
            c.setFillColor(base.cgColor)
            c.fill(CGRect(origin: .zero, size: size))
            var rng = SeededRNG(seed: UInt32(columns * 31 + rows * 17 + hex.count))
            for r in 0..<rows {
                for k in 0..<columns {
                    let f = CGRect(x: CGFloat(k) * cell.width + 10, y: CGFloat(r) * cell.height + 12, width: cell.width - 20, height: cell.height - 26)
                    c.setFillColor(UIColor(white: 0.96, alpha: 0.9).cgColor)
                    c.fill(f.insetBy(dx: -2, dy: -2))
                    let v = rng.nextInt(bound: 10)
                    let glass = v < 2 ? UIColor(red: 1, green: 0.9, blue: 0.62, alpha: 1)
                        : UIColor(red: 0.38 + CGFloat(v) * 0.02, green: 0.55, blue: 0.68, alpha: 1)
                    c.setFillColor(glass.cgColor)
                    c.fill(f)
                    c.setFillColor(UIColor(white: 1, alpha: 0.22).cgColor)
                    c.fill(CGRect(x: f.minX, y: f.minY, width: f.width, height: f.height * 0.3))
                    c.setFillColor(UIColor(white: 0.95, alpha: 1).cgColor)
                    c.fill(CGRect(x: f.midX - 1, y: f.minY, width: 2, height: f.height))
                }
                c.setFillColor(UIColor(white: 0, alpha: 0.12).cgColor)
                c.fill(CGRect(x: 0, y: CGFloat(r + 1) * cell.height - 3, width: size.width, height: 3))
            }
        }
    }
}
