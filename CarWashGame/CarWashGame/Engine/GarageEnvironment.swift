import Foundation
import SceneKit
import UIKit

public final class GarageEnvironment {
    public let rootNode = SCNNode()
    private let bayDetailsNode = SCNNode()
    public var detailsOpacity: CGFloat = 1 {
        didSet {
            guard detailsOpacity != oldValue else { return }
            bayDetailsNode.opacity = detailsOpacity
            bayDetailsNode.isHidden = detailsOpacity <= 0.01
        }
    }
    private var floorNode: SCNNode?
    private var keyLightNode: SCNNode?
    private var ambientLightNode: SCNNode?
    private var fillLightNode: SCNNode?

    public init() {
        rootNode.name = "GarageEnvironmentRoot"
        setupBaseFloorAndLights()
        rootNode.addChildNode(bayDetailsNode)
        applyBayTier(.streetCorner)
    }

    private func setupBaseFloorAndLights() {
        let floor = SCNFloor()
        floor.reflectivity = 0.16
        floor.reflectionFalloffStart = 0.4
        floor.reflectionFalloffEnd = 7.5
        // 街並みや車の流れは床に映さない（描画負荷を抑える）
        floor.reflectionCategoryBitMask = 1
        floor.firstMaterial?.diffuse.contents = UIColor(red: 0.42, green: 0.46, blue: 0.50, alpha: 1.0)
        floor.firstMaterial?.roughness.contents = 0.62
        floor.firstMaterial?.metalness.contents = 0.08
        let fNode = SCNNode(geometry: floor)
        fNode.name = "GarageFloor"
        rootNode.addChildNode(fNode)
        self.floorNode = fNode

        // Warm sunlit key light
        let key = SCNLight()
        key.type = .directional
        key.intensity = 1300
        key.color = UIColor(red: 1.0, green: 0.98, blue: 0.94, alpha: 1.0)
        key.castsShadow = true
        key.shadowRadius = 4.0
        key.shadowSampleCount = 8
        key.shadowMapSize = CGSize(width: 2048, height: 2048)
        key.automaticallyAdjustsShadowProjection = false
        key.orthographicScale = 9
        key.zNear = 1
        key.zFar = 50
        key.shadowColor = UIColor(white: 0, alpha: 0.34)
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.position = SCNVector3(14, 20, -3.5)
        keyNode.look(at: SCNVector3(0, 0.7, 0))
        rootNode.addChildNode(keyNode)
        self.keyLightNode = keyNode

        // Crisp sky rim fill light
        let fill = SCNLight()
        fill.type = .directional
        fill.intensity = 760
        fill.color = UIColor(red: 0.72, green: 0.90, blue: 1.0, alpha: 1.0)
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.position = SCNVector3(-3.6, 5.5, 8.0)
        fillNode.look(at: SCNVector3(0, 0.8, 0))
        rootNode.addChildNode(fillNode)
        self.fillLightNode = fillNode

        // Bright studio ambient
        let amb = SCNLight()
        amb.type = .ambient
        amb.intensity = 680
        amb.color = UIColor(red: 0.88, green: 0.93, blue: 1.0, alpha: 1.0)
        let ambNode = SCNNode()
        ambNode.light = amb
        rootNode.addChildNode(ambNode)
        self.ambientLightNode = ambNode
    }

    /// 影を落とす光を、見ている洗車スペースへ合わせる
    public func focusLight(x: Float) {
        guard let key = keyLightNode, abs(key.position.x - (14 + x)) > 0.01 else { return }
        key.position.x = 14 + x
    }

    /// 街区ごとの時間帯・光
    public func applyLight(_ d: District) {
        keyLightNode?.light?.intensity = d.keyIntensity
        keyLightNode?.light?.color = UIColor(hexString: d.keyColor) ?? .white
        fillLightNode?.light?.intensity = d.fillIntensity
        ambientLightNode?.light?.intensity = d.ambientIntensity
    }

    public func applyBayTier(_ tier: BayTier) {
        bayDetailsNode.childNodes.forEach { $0.removeFromParentNode() }

        if let floorGeom = floorNode?.geometry as? SCNFloor, let floorMat = floorGeom.firstMaterial {
            switch tier {
            case .streetCorner:
                floorGeom.reflectivity = 0.08
                floorMat.diffuse.contents = UIColor(red: 0.44, green: 0.46, blue: 0.48, alpha: 1.0)
                floorMat.roughness.contents = 0.78
                floorMat.metalness.contents = 0.02
            case .coveredStall:
                floorGeom.reflectivity = 0.16
                floorMat.diffuse.contents = UIColor(red: 0.32, green: 0.39, blue: 0.48, alpha: 1.0)
                floorMat.roughness.contents = 0.46
                floorMat.metalness.contents = 0.12
            case .neonWashBay:
                floorGeom.reflectivity = 0.12
                floorMat.diffuse.contents = UIColor(red: 0.20, green: 0.28, blue: 0.42, alpha: 1.0)
                floorMat.roughness.contents = 0.24
                floorMat.metalness.contents = 0.24
            case .flagshipStudio:
                floorGeom.reflectivity = 0.42
                floorMat.diffuse.contents = UIColor(red: 0.14, green: 0.17, blue: 0.26, alpha: 1.0)
                floorMat.roughness.contents = 0.12
                floorMat.metalness.contents = 0.35
            }
        }

        switch tier {
        case .streetCorner:
            buildTier1StreetBooth()
        case .coveredStall:
            buildTier2LocalGarage()
        case .neonWashBay:
            buildTier3NeonSpa()
        case .flagshipStudio:
            buildTier4FlagshipPalace()
        }
    }

    // MARK: - Lv.1: Street Tent Wash Corner with Open Drive-Through Portal (露店のドライブスルー洗車)

    private func buildTier1StreetBooth() {
        let lineMat = makeMat(color: UIColor(red: 0.98, green: 0.78, blue: 0.18, alpha: 1.0), roughness: 0.6)
        addApproachDriveway(
            roadColor: UIColor(red: 0.31, green: 0.33, blue: 0.36, alpha: 1.0),
            laneMat: lineMat,
            roughness: 0.85
        )
        addBayBorderLines(padW: 3.1, padL: 5.8, material: lineMat)

        // Wheel guide strips safely outside wheel tread paths (flush, zero clipping)
        let woodMat = makeMat(color: UIColor(red: 0.56, green: 0.36, blue: 0.20, alpha: 1.0), roughness: 0.85)
        let orangeTarp = makeMat(color: UIColor(red: 0.98, green: 0.44, blue: 0.18, alpha: 1.0), roughness: 0.7)
        let creamTarp = makeMat(color: UIColor(red: 1.0, green: 0.96, blue: 0.84, alpha: 1.0), roughness: 0.7)

        // Open drive-through timber portal (clear center: |x| < 1.85m, y < 2.95m)
        for sx: Float in [-2.05, 2.05] {
            addBox(w: 0.18, h: 3.30, l: 0.18, x: sx, y: 1.65, z: -3.05, mat: woodMat)
            addBox(w: 0.14, h: 3.05, l: 0.14, x: sx, y: 1.525, z: -1.85, mat: woodMat)
        }
        // Side booth counters & wing canopies tucked outside the central driveway (|x| >= 2.00m)
        for sx: Float in [-2.55, 2.55] {
            addBox(w: 1.05, h: 1.02, l: 0.18, x: sx, y: 0.51, z: -3.05, mat: woodMat)
            addBox(w: 0.14, h: 2.55, l: 0.14, x: sx + (sx < 0 ? -0.45 : 0.45), y: 1.275, z: -3.05, mat: woodMat)
        }
        // High overhead lintel & cheerful striped tarp banner clearly ABOVE tallest truck (>= 2.96m bottom)
        addBox(w: 4.5, h: 0.16, l: 0.18, x: 0, y: 3.12, z: -3.05, mat: woodMat)
        let stripeCount = 9
        let stripeW: CGFloat = 5.4 / CGFloat(stripeCount)
        for i in 0..<stripeCount {
            let xPos = -2.7 + Float(stripeW) * (Float(i) + 0.5)
            let stripe = SCNBox(width: stripeW, height: 0.07, length: 1.35, chamferRadius: 0.01)
            stripe.materials = [i % 2 == 0 ? orangeTarp : creamTarp]
            let sn = SCNNode(geometry: stripe)
            sn.position = SCNVector3(xPos, 3.18, -2.48)
            sn.eulerAngles.x = 0.16
            bayDetailsNode.addChildNode(sn)
        }
        // Portal signboard overhead
        let boardMat = makeMat(color: UIColor(red: 0.20, green: 0.56, blue: 0.38, alpha: 1.0), roughness: 0.5)
        addBox(w: 2.25, h: 0.48, l: 0.10, x: 0, y: 3.60, z: -2.92, mat: boardMat)
        addBox(w: 1.85, h: 0.13, l: 0.11, x: 0, y: 3.60, z: -2.89, mat: creamTarp)

        // Side booth props (wash bucket + suds on left flank, coiled red hose, front safety cones)
        let bucketMat = makeMat(color: UIColor(red: 0.12, green: 0.64, blue: 0.98, alpha: 1.0), roughness: 0.3)
        addCyl(r: 0.22, h: 0.34, x: -2.25, y: 0.17, z: -1.1, mat: bucketMat)
        let sudMat = makeMat(color: .white, roughness: 0.4, emission: UIColor(white: 0.15, alpha: 1.0))
        let suds = SCNSphere(radius: 0.20)
        suds.materials = [sudMat]
        let sNode = SCNNode(geometry: suds)
        sNode.position = SCNVector3(-2.25, 0.35, -1.1)
        bayDetailsNode.addChildNode(sNode)

        let hoseMat = makeMat(color: UIColor(red: 0.94, green: 0.26, blue: 0.24, alpha: 1.0), roughness: 0.4)
        let hose = SCNTorus(ringRadius: 0.24, pipeRadius: 0.065)
        hose.materials = [hoseMat]
        let hNode = SCNNode(geometry: hose)
        hNode.position = SCNVector3(-2.05, 0.065, 0.95)
        bayDetailsNode.addChildNode(hNode)

        let coneMat = makeMat(color: UIColor(red: 1.0, green: 0.42, blue: 0.12, alpha: 1.0), roughness: 0.4)
        for (cx, cz): (Float, Float) in [(-1.95, 2.95), (1.95, 2.95)] {
            let cone = SCNCone(topRadius: 0.04, bottomRadius: 0.16, height: 0.48)
            cone.materials = [coneMat]
            let cn = SCNNode(geometry: cone)
            cn.position = SCNVector3(cx, 0.24, cz)
            bayDetailsNode.addChildNode(cn)
        }
    }

    // MARK: - Lv.2: Covered Local Garage with Wide Brick Drive-Through Archway (屋根付きドライブスルー整備場)

    private func buildTier2LocalGarage() {
        let safetyMat = makeMat(color: UIColor(red: 1.0, green: 0.80, blue: 0.14, alpha: 1.0), roughness: 0.35)
        addApproachDriveway(
            roadColor: UIColor(red: 0.22, green: 0.26, blue: 0.32, alpha: 1.0),
            laneMat: safetyMat,
            roughness: 0.52
        )
        addBayBorderLines(padW: 3.3, padL: 6.1, material: safetyMat)
        addMetalDrainGrates()

        let brickMat = makeMat(color: UIColor(red: 0.68, green: 0.32, blue: 0.24, alpha: 1.0), roughness: 0.75)
        let tealSteel = makeMat(color: UIColor(red: 0.10, green: 0.56, blue: 0.68, alpha: 1.0), roughness: 0.35, metalness: 0.45)
        let creamMat = makeMat(color: UIColor(red: 0.96, green: 0.96, blue: 0.94, alpha: 1.0), roughness: 0.4)
        let roofMat = makeMat(color: UIColor(red: 0.78, green: 0.83, blue: 0.88, alpha: 1.0), roughness: 0.4, metalness: 0.65)
        let winGlow = makeMat(color: UIColor(red: 0.88, green: 0.97, blue: 1.0, alpha: 1.0), emission: UIColor(red: 0.50, green: 0.82, blue: 0.96, alpha: 1.0))

        // Twin Brick Side Piers (slim framing so 360° camera orbit stays airy & clear)
        for sx: Float in [-2.42, 2.42] {
            addBox(w: 1.05, h: 3.25, l: 0.24, x: sx, y: 1.625, z: -3.65, mat: brickMat)
            addBox(w: 0.72, h: 0.85, l: 0.08, x: sx, y: 1.65, z: -3.51, mat: winGlow)
            addBox(w: 0.16, h: 3.15, l: 0.28, x: sx + (sx < 0 ? 0.52 : -0.52), y: 1.575, z: -3.65, mat: tealSteel)
        }
        // Overhead Brick & Lit Window Portal Bridge strictly ABOVE y = 2.98m!
        addBox(w: 5.9, h: 0.68, l: 0.28, x: 0, y: 3.36, z: -3.65, mat: brickMat)
        addBox(w: 3.4, h: 0.36, l: 0.08, x: 0, y: 3.36, z: -3.50, mat: winGlow)
        addBox(w: 3.9, h: 0.14, l: 0.32, x: 0, y: 3.00, z: -3.65, mat: tealSteel)

        // Dual wide steel roof gantries (x = ±3.15, overhead beam bottom y = 3.22m)
        for az: Float in [-2.95, 1.45] {
            for sx: Float in [-3.15, 3.15] {
                addBox(w: 0.22, h: 3.45, l: 0.22, x: sx, y: 1.725, z: az, mat: tealSteel)
            }
            addBox(w: 6.5, h: 0.28, l: 0.26, x: 0, y: 3.42, z: az, mat: tealSteel)
        }
        // Corrugated steel roof deck + bright marquee sign
        addBox(w: 6.6, h: 0.12, l: 4.8, x: 0, y: 3.58, z: -0.75, mat: roofMat)
        addBox(w: 3.8, h: 0.48, l: 0.12, x: 0, y: 3.46, z: 1.62, mat: creamMat)
        addBox(w: 3.4, h: 0.16, l: 0.14, x: 0, y: 3.46, z: 1.63, mat: makeMat(color: UIColor(red: 0.96, green: 0.26, blue: 0.34, alpha: 1.0)))

        // Japanese red vending machine & spare tire stack neatly along side wings (|x| >= 2.25m)
        let vendRed = makeMat(color: UIColor(red: 0.92, green: 0.18, blue: 0.22, alpha: 1.0), roughness: 0.28)
        addBox(w: 0.72, h: 1.65, l: 0.56, x: -2.42, y: 0.825, z: -2.85, mat: vendRed)
        addBox(w: 0.52, h: 0.85, l: 0.08, x: -2.42, y: 1.05, z: -2.55, mat: winGlow)

        let tireMat = makeMat(color: UIColor(white: 0.16, alpha: 1.0), roughness: 0.8)
        for i in 0..<4 {
            let t = SCNTorus(ringRadius: 0.25, pipeRadius: 0.10)
            t.materials = [tireMat]
            let tn = SCNNode(geometry: t)
            tn.position = SCNVector3(2.42, 0.10 + Float(i) * 0.18, -2.55)
            bayDetailsNode.addChildNode(tn)
        }
    }

    // MARK: - Lv.3: Neon Urban Car Spa Workshop with Glowing Open Tunnel (都市ネオン精洗トンネル)

    private func buildTier3NeonSpa() {
        let neonCyan = makeMat(
            color: UIColor(red: 0.14, green: 0.94, blue: 1.0, alpha: 1.0),
            roughness: 0.2,
            emission: UIColor(red: 0.14, green: 0.94, blue: 1.0, alpha: 1.0)
        )
        let neonPink = makeMat(
            color: UIColor(red: 1.0, green: 0.24, blue: 0.68, alpha: 1.0),
            roughness: 0.2,
            emission: UIColor(red: 1.0, green: 0.24, blue: 0.68, alpha: 1.0)
        )
        let darkSteel = makeMat(color: UIColor(red: 0.12, green: 0.15, blue: 0.24, alpha: 1.0), roughness: 0.28, metalness: 0.72)
        let tileMat = makeMat(color: UIColor(red: 0.86, green: 0.94, blue: 1.0, alpha: 1.0), roughness: 0.2)

        addApproachDriveway(
            roadColor: UIColor(red: 0.14, green: 0.19, blue: 0.30, alpha: 1.0),
            laneMat: neonCyan,
            roughness: 0.26
        )
        addBayBorderLines(padW: 3.5, padL: 6.4, material: neonCyan)
        addMetalDrainGrates()

        // Studio floor tile guide strips
        for row in stride(from: Float(-2.2), through: Float(2.2), by: 0.88) {
            addBox(w: 3.1, h: 0.004, l: 0.05, x: 0, y: 0.002, z: row, mat: tileMat)
        }

        let translucentGlass = makeMat(color: UIColor(red: 0.58, green: 0.86, blue: 1.0, alpha: 0.34), roughness: 0.10, metalness: 0.18)

        // Twin Translucent Neon Glass Portal Pylons framing an OPEN 3.7m center drive-through tunnel
        for sx: Float in [-2.42, 2.42] {
            // Outer & inner slim steel frame pillars with see-through illuminated glass center
            addBox(w: 0.18, h: 3.60, l: 0.22, x: sx + (sx < 0 ? -0.45 : 0.45), y: 1.80, z: -3.70, mat: darkSteel)
            addBox(w: 0.18, h: 3.60, l: 0.22, x: sx + (sx < 0 ? 0.45 : -0.45), y: 1.80, z: -3.70, mat: darkSteel)
            addBox(w: 0.82, h: 3.00, l: 0.06, x: sx, y: 1.52, z: -3.70, mat: translucentGlass)
            // Vertical neon portal inner frame strips
            addCyl(r: 0.045, h: 3.05, x: sx + (sx < 0 ? 0.56 : -0.56), y: 1.55, z: -3.62, mat: sx < 0 ? neonCyan : neonPink)
            for (i, ny) in [Float(0.95), Float(1.75), Float(2.55)].enumerated() {
                addBox(w: 0.78, h: 0.06, l: 0.07, x: sx, y: ny, z: -3.64, mat: i % 2 == 0 ? neonCyan : neonPink)
            }
        }
        // High Glowing Neon Portal Bridge Header (bottom y >= 3.04m)
        addBox(w: 6.0, h: 0.70, l: 0.26, x: 0, y: 3.45, z: -3.70, mat: darkSteel)
        addBox(w: 4.1, h: 0.12, l: 0.12, x: 0, y: 3.15, z: -3.55, mat: neonCyan)
        addBox(w: 3.6, h: 0.10, l: 0.12, x: 0, y: 3.55, z: -3.55, mat: neonPink)

        // Dual glowing neon automated wash arches spaced wide (x = ±3.15, overhead beam bottom y >= 3.30m)
        for (idx, az) in [Float(-2.2), Float(1.4)].enumerated() {
            let glowMat = idx == 0 ? neonPink : neonCyan
            for sx: Float in [-3.15, 3.15] {
                addBox(w: 0.22, h: 3.62, l: 0.22, x: sx, y: 1.81, z: az, mat: darkSteel)
                addCyl(r: 0.04, h: 3.25, x: sx + (sx < 0 ? 0.13 : -0.13), y: 1.72, z: az, mat: glowMat)
            }
            addBox(w: 6.55, h: 0.24, l: 0.26, x: 0, y: 3.56, z: az, mat: darkSteel)
            addBox(w: 5.8, h: 0.09, l: 0.12, x: 0, y: 3.43, z: az + 0.11, mat: glowMat)
        }

        // Roof side beams + bright white studio LED ceiling panels
        let ledMat = makeMat(color: .white, emission: UIColor(white: 0.95, alpha: 1.0))
        for sx: Float in [-3.15, 3.15] {
            addBox(w: 0.18, h: 0.18, l: 3.8, x: sx, y: 3.56, z: -0.4, mat: darkSteel)
        }
        addBox(w: 3.6, h: 0.06, l: 2.2, x: 0, y: 3.60, z: -0.4, mat: ledMat)

        // Red mechanic cabinet & cyan foam cylinder parked safely outside bay flanks
        let cabRed = makeMat(color: UIColor(red: 0.92, green: 0.14, blue: 0.18, alpha: 1.0), roughness: 0.22, metalness: 0.35)
        addBox(w: 0.65, h: 1.25, l: 1.45, x: -2.65, y: 0.625, z: -2.3, mat: cabRed)
        addCyl(r: 0.22, h: 1.45, x: 2.65, y: 0.725, z: -2.5, mat: neonCyan)
    }

    // MARK: - Lv.4: Tokyo Flagship Luxury Palace with Open Triumphal Arch (東京パレス凱旋門)

    private func buildTier4FlagshipPalace() {
        let goldMat = makeMat(
            color: UIColor(red: 1.0, green: 0.84, blue: 0.24, alpha: 1.0),
            roughness: 0.18,
            metalness: 0.85,
            emission: UIColor(red: 0.35, green: 0.25, blue: 0.04, alpha: 1.0)
        )
        let marbleWhite = makeMat(color: UIColor(red: 0.96, green: 0.95, blue: 0.92, alpha: 1.0), roughness: 0.16, metalness: 0.08)
        let royalRed = makeMat(color: UIColor(red: 0.76, green: 0.08, blue: 0.18, alpha: 1.0), roughness: 0.65)
        let crystalGlass = makeMat(color: UIColor(red: 0.75, green: 0.92, blue: 1.0, alpha: 0.65), roughness: 0.08, metalness: 0.25)
        let cyanJewel = makeMat(color: UIColor(red: 0.25, green: 0.92, blue: 1.0, alpha: 1.0), emission: UIColor(red: 0.20, green: 0.85, blue: 1.0, alpha: 1.0))

        addApproachDriveway(
            roadColor: UIColor(red: 0.12, green: 0.14, blue: 0.22, alpha: 1.0),
            laneMat: goldMat,
            roughness: 0.18
        )

        // Raised Champagne-Gold Rimmed VIP Turntable Disc under car (flush height <= 0.04m)
        let padDisc = SCNCylinder(radius: 2.72, height: 0.030)
        padDisc.materials = [makeMat(color: UIColor(red: 0.18, green: 0.20, blue: 0.28, alpha: 1.0), roughness: 0.14, metalness: 0.45)]
        let dNode = SCNNode(geometry: padDisc)
        dNode.position = SCNVector3(0, 0.015, 0)
        bayDetailsNode.addChildNode(dNode)

        let goldFloorRing = SCNTorus(ringRadius: 2.74, pipeRadius: 0.025)
        goldFloorRing.materials = [goldMat]
        let gNode = SCNNode(geometry: goldFloorRing)
        gNode.position = SCNVector3(0, 0.015, 0)
        bayDetailsNode.addChildNode(gNode)

        // Crimson Red Carpet VIP Runner leading smoothly forward toward exit
        addBox(w: 2.15, h: 0.014, l: 2.6, x: 0, y: 0.008, z: 3.1, mat: royalRed)
        addBox(w: 0.08, h: 0.018, l: 2.6, x: -1.075, y: 0.009, z: 3.1, mat: goldMat)
        addBox(w: 0.08, h: 0.018, l: 2.6, x: 1.075, y: 0.009, z: 3.1, mat: goldMat)

        // Velvet Gold Stanchion Posts outside exit corridor (x = ±1.62m -> 3.24m wide clear lane!)
        for sx: Float in [-1.62, 1.62] {
            for sz: Float in [2.35, 3.65] {
                addCyl(r: 0.055, h: 0.78, x: sx, y: 0.39, z: sz, mat: goldMat)
                let topOrb = SCNSphere(radius: 0.08)
                topOrb.materials = [goldMat]
                let oNode = SCNNode(geometry: topOrb)
                oNode.position = SCNVector3(sx, 0.81, sz)
                bayDetailsNode.addChildNode(oNode)
            }
            addCyl(r: 0.028, h: 1.32, x: sx, y: 0.68, z: 3.0, mat: royalRed, rotX: .pi * 0.5)
        }

        // Twin Grand White Marble & Gold Triumphal Portal Wings flanking an OPEN 3.7m center drive-through arch
        for sx: Float in [-2.80, 2.80] {
            addBox(w: 1.75, h: 3.65, l: 0.28, x: sx, y: 1.825, z: -3.6, mat: marbleWhite)
            addBox(w: 1.10, h: 2.45, l: 0.10, x: sx, y: 1.55, z: -3.44, mat: crystalGlass)
        }
        // Fluted Gold Architectural Columns framing the 3.6m open arch (x = ±1.92) & outer pavilion corners (±3.35)
        for px: Float in [-3.35, -1.92, 1.92, 3.35] {
            addCyl(r: 0.18, h: 3.70, x: px, y: 1.85, z: -3.42, mat: goldMat)
        }

        // Grand Crown / Jewel Sign Entablature high ABOVE the open drive-through portal (bottom y >= 3.20m)
        addBox(w: 7.5, h: 0.52, l: 0.58, x: 0, y: 3.64, z: -3.38, mat: marbleWhite)
        addBox(w: 7.55, h: 0.14, l: 0.62, x: 0, y: 3.32, z: -3.38, mat: goldMat)
        addBox(w: 7.55, h: 0.14, l: 0.62, x: 0, y: 3.92, z: -3.38, mat: goldMat)
        for (i, cx) in [Float(-0.55), Float(0), Float(0.55)].enumerated() {
            let jewel = SCNCone(topRadius: 0.02, bottomRadius: 0.18, height: i == 1 ? 0.55 : 0.40)
            jewel.materials = [i == 1 ? cyanJewel : goldMat]
            let jn = SCNNode(geometry: jewel)
            jn.position = SCNVector3(cx, 4.22, -3.30)
            bayDetailsNode.addChildNode(jn)
        }

        // Twin Overhead Golden Chandelier Halo Rings (strictly >= 3.36m above floor)
        for (ry, rr): (Float, CGFloat) in [(3.62, 2.75), (3.44, 1.85)] {
            let halo = SCNTorus(ringRadius: rr, pipeRadius: 0.055)
            halo.materials = [goldMat]
            let hNode = SCNNode(geometry: halo)
            hNode.position = SCNVector3(0, ry, -0.2)
            bayDetailsNode.addChildNode(hNode)
        }

        // Luxury Potted Ornamental Topiary Trees framing the outer pavilion
        let foliageMat = makeMat(color: UIColor(red: 0.14, green: 0.68, blue: 0.34, alpha: 1.0), roughness: 0.65)
        for (tx, tz): (Float, Float) in [(-2.75, -2.25), (2.75, -2.25)] {
            addBox(w: 0.52, h: 0.45, l: 0.52, x: tx, y: 0.225, z: tz, mat: marbleWhite)
            addBox(w: 0.56, h: 0.06, l: 0.56, x: tx, y: 0.44, z: tz, mat: goldMat)
            addCyl(r: 0.05, h: 0.55, x: tx, y: 0.68, z: tz, mat: makeMat(color: UIColor(red: 0.45, green: 0.28, blue: 0.16, alpha: 1.0)))
            let crown1 = SCNSphere(radius: 0.32)
            crown1.materials = [foliageMat]
            let c1 = SCNNode(geometry: crown1)
            c1.position = SCNVector3(tx, 1.05, tz)
            bayDetailsNode.addChildNode(c1)
            let crown2 = SCNSphere(radius: 0.22)
            crown2.materials = [foliageMat]
            let c2 = SCNNode(geometry: crown2)
            c2.position = SCNVector3(tx, 1.38, tz)
            bayDetailsNode.addChildNode(c2)
        }
    }

    // MARK: - Helpers

    private func addApproachDriveway(roadColor: UIColor, laneMat: SCNMaterial, roughness: CGFloat) {
        let roadMat = makeMat(color: roadColor, roughness: roughness)
        addBox(w: 3.3, h: 0.008, l: 6.6, x: 0, y: 0.004, z: -6.3, mat: roadMat)
        // Edge lane rails leading cleanly into the open bay portal
        for ex: Float in [-1.55, 1.55] {
            addBox(w: 0.07, h: 0.010, l: 6.2, x: ex, y: 0.006, z: -6.1, mat: laneMat)
        }
        // Dashed center approach markers
        for az in stride(from: Float(-8.4), through: Float(-3.6), by: 1.4) {
            addBox(w: 0.10, h: 0.010, l: 0.65, x: 0, y: 0.006, z: az, mat: laneMat)
        }
    }

    private func addBayBorderLines(padW: CGFloat, padL: CGFloat, material: SCNMaterial) {
        let barThick: CGFloat = 0.08
        let barH: CGFloat = 0.012
        let sides: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0,  padL * 0.5, padW, barThick),
            (0, -padL * 0.5, padW, barThick),
            ( padW * 0.5, 0, barThick, padL),
            (-padW * 0.5, 0, barThick, padL),
        ]
        for (x, z, w, l) in sides {
            let box = SCNBox(width: w, height: barH, length: l, chamferRadius: 0.004)
            box.materials = [material]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(Float(x), 0.006, Float(z))
            bayDetailsNode.addChildNode(n)
        }
    }

    private func addMetalDrainGrates() {
        let grateMat = makeMat(color: UIColor(white: 0.24, alpha: 1.0), roughness: 0.35, metalness: 0.75)
        for gz: Float in [-2.55, 2.55] {
            addBox(w: 2.3, h: 0.008, l: 0.24, x: 0, y: 0.004, z: gz, mat: grateMat)
        }
    }

    private func makeMat(
        color: UIColor,
        roughness: CGFloat = 0.5,
        metalness: CGFloat = 0.0,
        emission: UIColor = .black
    ) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = color
        m.roughness.contents = roughness
        m.metalness.contents = metalness
        m.emission.contents = emission
        return m
    }

    private func addBox(w: CGFloat, h: CGFloat, l: CGFloat, x: Float, y: Float, z: Float, mat: SCNMaterial) {
        let box = SCNBox(width: w, height: h, length: l, chamferRadius: min(w, h, l) * 0.05)
        box.materials = [mat]
        let n = SCNNode(geometry: box)
        n.position = SCNVector3(x, y, z)
        bayDetailsNode.addChildNode(n)
    }

    private func addCyl(r: CGFloat, h: CGFloat, x: Float, y: Float, z: Float, mat: SCNMaterial, rotX: Float = 0) {
        let c = SCNCylinder(radius: r, height: h)
        c.materials = [mat]
        let n = SCNNode(geometry: c)
        n.position = SCNVector3(x, y, z)
        n.eulerAngles.x = rotX
        bayDetailsNode.addChildNode(n)
    }
}
