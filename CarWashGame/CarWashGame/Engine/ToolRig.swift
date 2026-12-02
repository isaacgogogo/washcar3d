import Foundation
import SceneKit
import UIKit
import simd

/// 手に持つ道具と、水・泡の見た目。`update` に渡された状態だけを映すので、指を離せば必ず止まる。
@MainActor
final class ToolRig {
    let rootNode = SCNNode()
    private let gun = SCNNode()
    private let pad = SCNNode()
    private let padSpin = SCNNode()
    private let jet = SCNNode()
    private let hose = SCNNode()
    private static let hoseSegments = 26
    private let jetMaterial = SCNMaterial()
    private let coreMaterial = SCNMaterial()
    private let mistEmitter = SCNNode()
    private let splashEmitter = SCNNode()
    private let mist = SCNParticleSystem()
    private let splash = SCNParticleSystem()
    private let drops = SCNParticleSystem()
    private var stage: WashStage = .preRinse
    private var scroll: Float = 0
    private var recoil: Float = 0
    private var visible: Float = 0
    private var aim = SIMD3<Float>(0, 0.8, 0)
    private var padPos = SIMD3<Float>.zero
    private var padPrimed = false
    private var spin: Float = 0

    struct State {
        var active: Bool
        var target: SIMD3<Float>
        var normal: SIMD3<Float>
        var onCar: Bool
        var speed: Float
        var radius: Float
    }

    init() {
        rootNode.name = "ToolRig"
        let streak = SceneArt.streaks()
        for m in [jetMaterial, coreMaterial] {
            m.lightingModel = .constant
            m.diffuse.contents = streak
            m.diffuse.wrapT = .repeat
            m.diffuse.wrapS = .repeat
            m.writesToDepthBuffer = false
            m.isDoubleSided = true
            m.blendMode = .alpha
        }
        for n in [gun, pad, jet, hose, mistEmitter, splashEmitter] { rootNode.addChildNode(n) }
        pad.addChildNode(padSpin)
        padSpin.scale = SCNVector3(1.5, 1.4, 1.5)

        // ホースは短い筒をつないで毎フレーム曲げる
        let rubber = Self.material("#B3352B", rough: 0.55)
        for _ in 0..<Self.hoseSegments {
            let g = SCNCapsule(capRadius: 0.022, height: 1)
            g.radialSegmentCount = 12
            g.materials = [rubber]
            hose.addChildNode(SCNNode(geometry: g))
        }

        let dot = SceneArt.softDot(.white)
        for ps in [mist, splash, drops] {
            ps.particleImage = dot
            ps.loops = true
            ps.birthRate = 0
            ps.emissionDuration = 1
            ps.blendMode = .alpha
            ps.isLightingEnabled = false
            ps.sortingMode = .none
        }
        mistEmitter.addParticleSystem(mist)
        splashEmitter.addParticleSystem(splash)
        splashEmitter.addParticleSystem(drops)
        rootNode.enumerateChildNodes { n, _ in n.castsShadow = false; n.categoryBitMask = StreetScene.cityMask }
        setStage(.preRinse)
        hideAll()
    }

    func hideAll() {
        visible = 0
        padPrimed = false
        gun.isHidden = true
        hose.isHidden = true
        pad.isHidden = true
        jet.isHidden = true
        mist.birthRate = 0
        splash.birthRate = 0
        drops.birthRate = 0
    }

    private static func material(_ hex: String, rough: CGFloat = 0.45, metal: CGFloat = 0) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = UIColor(hexString: hex)
        m.roughness.contents = rough
        m.metalness.contents = metal
        return m
    }

    private static func part(_ parent: SCNNode, _ g: SCNGeometry, _ m: SCNMaterial, _ p: SCNVector3, _ e: SCNVector3 = SCNVector3Zero) {
        g.materials = [m]
        let n = SCNNode(geometry: g)
        n.position = p
        n.eulerAngles = e
        n.castsShadow = false
        n.categoryBitMask = StreetScene.cityMask
        parent.addChildNode(n)
    }

    func setStage(_ stage: WashStage) {
        self.stage = stage
        gun.childNodes.forEach { $0.removeFromParentNode() }
        padSpin.childNodes.forEach { $0.removeFromParentNode() }
        jet.childNodes.forEach { $0.removeFromParentNode() }
        hideAll()

        Self.buildModel(stage, gun: gun, pad: padSpin)
        let white = UIColor.white

        // 噴流（長さ1の円錐を距離に合わせて伸ばす）
        if stage.isSpray {
            let spread: CGFloat = [.preRinse: 0.17, .powerRinse: 0.13, .snowFoam: 0.24][stage] ?? 0.08
            let outer = SCNCone(topRadius: spread, bottomRadius: 0.014, height: 1)
            outer.radialSegmentCount = 18
            outer.materials = [jetMaterial]
            let core = SCNCone(topRadius: spread * 0.42, bottomRadius: 0.01, height: 1)
            core.radialSegmentCount = 12
            core.materials = [coreMaterial]
            for g in [outer, core] {
                let n = SCNNode(geometry: g)
                n.eulerAngles.x = -.pi / 2
                n.position.z = -0.5
                n.castsShadow = false
                n.categoryBitMask = StreetScene.cityMask
                jet.addChildNode(n)
            }
            let tint = stage == .snowFoam ? UIColor(red: 0.98, green: 0.97, blue: 1, alpha: 1) : UIColor(red: 0.82, green: 0.93, blue: 1, alpha: 1)
            jetMaterial.multiply.contents = tint
            jetMaterial.transparency = stage == .powerRinse ? 0.9 : 0.75
            coreMaterial.multiply.contents = white
            coreMaterial.transparency = stage == .powerRinse ? 1.0 : 0.85
        }

        configureParticles()
    }

    /// 握りと、その底から出るホースの根元
    private static func grip(_ gun: SCNNode, black: SCNMaterial, steel: SCNMaterial, z: Float) {
        part(gun, SCNBox(width: 0.052, height: 0.2, length: 0.075, chamferRadius: 0.025), black, SCNVector3(0, -0.105, z + 0.025), SCNVector3(-0.25, 0, 0))
        part(gun, SCNBox(width: 0.018, height: 0.085, length: 0.02, chamferRadius: 0.006), material("#E8483A"), SCNVector3(0, -0.075, z - 0.05), SCNVector3(-0.4, 0, 0))
        part(gun, SCNCylinder(radius: 0.03, height: 0.045), steel, SCNVector3(0, -0.215, z + 0.053), SCNVector3(-0.25, 0, 0))
        part(gun, SCNCylinder(radius: 0.026, height: 0.07), material("#8E241C"), SCNVector3(0, -0.262, z + 0.065), SCNVector3(-0.25, 0, 0))
    }

    /// 先端から握りまでの長さと、ホースの付け根（ガンの座標）
    private var reach: Float { stage == .snowFoam ? 0.53 : 0.63 }
    private var hoseRoot: SIMD3<Float> { SIMD3(0, -0.285, reach + 0.071) }

    /// 道具の立体モデル（カタログ・道具棚の写真にも使う）
    static func buildModel(_ stage: WashStage, gun: SCNNode, pad: SCNNode) {
        let black = material("#24282E"), yellow = material("#F4B81E"), steel = material("#C9CFD6", rough: 0.2, metal: 0.9)
        let flat = SCNVector3(Float.pi / 2, 0, 0)

        // ガンは -z が噴射方向、先端が原点
        switch stage {
        case .preRinse, .powerRinse:
            // 先端 → ランス → 握り → 回転金具 → ホース、とひと続きに繋がる
            part(gun, SCNCone(topRadius: 0.013, bottomRadius: 0.022, height: 0.07), stage == .powerRinse ? material("#E8483A") : yellow, SCNVector3(0, 0, 0.03), SCNVector3(-Float.pi / 2, 0, 0))
            part(gun, SCNCylinder(radius: 0.012, height: 0.42), steel, SCNVector3(0, 0, 0.25), flat)
            part(gun, SCNCylinder(radius: 0.02, height: 0.2), black, SCNVector3(0, 0, 0.34), flat)
            part(gun, SCNCylinder(radius: 0.026, height: 0.04), steel, SCNVector3(0, 0, 0.455), flat)
            part(gun, SCNBox(width: 0.062, height: 0.08, length: 0.22, chamferRadius: 0.025), yellow, SCNVector3(0, -0.004, 0.57))
            grip(gun, black: black, steel: steel, z: 0.63)
        case .snowFoam:
            part(gun, SCNCylinder(radius: 0.034, height: 0.05), black, SCNVector3(0, 0, 0.02), flat)
            part(gun, SCNCylinder(radius: 0.022, height: 0.2), steel, SCNVector3(0, 0, 0.13), flat)
            part(gun, SCNCylinder(radius: 0.03, height: 0.06), black, SCNVector3(0, -0.04, 0.13))
            part(gun, SCNCylinder(radius: 0.075, height: 0.2), material("#EAF7FF", rough: 0.2), SCNVector3(0, -0.17, 0.13))
            part(gun, SCNCylinder(radius: 0.076, height: 0.1), material("#FF8FB8", rough: 0.3), SCNVector3(0, -0.22, 0.13))
            part(gun, SCNCylinder(radius: 0.016, height: 0.16), steel, SCNVector3(0, 0, 0.3), flat)
            part(gun, SCNBox(width: 0.062, height: 0.08, length: 0.22, chamferRadius: 0.025), yellow, SCNVector3(0, -0.004, 0.47))
            grip(gun, black: black, steel: steel, z: 0.53)
        case .handScrub:
            part(pad, SCNBox(width: 0.25, height: 0.09, length: 0.19, chamferRadius: 0.045), material("#FFC13D", rough: 0.95), SCNVector3(0, 0.045, 0))
            for i in 0..<14 {
                let a = Float(i) * 0.449
                part(pad, SCNSphere(radius: 0.032), material("#FFD36E", rough: 1), SCNVector3(cos(a) * 0.11, 0.02, sin(a) * 0.075))
            }
        case .drySqueegee:
            part(pad, SCNBox(width: 0.30, height: 0.035, length: 0.22, chamferRadius: 0.016), material("#4FA3E3", rough: 1), SCNVector3(0, 0.02, 0))
            part(pad, SCNBox(width: 0.28, height: 0.03, length: 0.13, chamferRadius: 0.014), material("#7BBEF0", rough: 1), SCNVector3(0.01, 0.045, 0.02), SCNVector3(0, 0.12, 0))
        case .waxPolish:
            part(pad, SCNCylinder(radius: 0.14, height: 0.045), material("#FFD84A", rough: 1), SCNVector3(0, 0.022, 0))
            part(pad, SCNCylinder(radius: 0.12, height: 0.02), black, SCNVector3(0, 0.054, 0))
            part(pad, SCNBox(width: 0.02, height: 0.012, length: 0.2, chamferRadius: 0.004), material("#F08A24"), SCNVector3(0, 0.066, 0))
            part(pad, SCNCylinder(radius: 0.05, height: 0.1), material("#E8483A"), SCNVector3(0, 0.11, 0))
        }
    }

    private func configureParticles() {
        let foam = stage == .snowFoam
        // 噴流に沿うしぶき
        mist.emittingDirection = SCNVector3(0, 0, -1)
        mist.spreadingAngle = foam ? 8 : (stage == .powerRinse ? 3 : 5)
        mist.particleSize = foam ? 0.035 : 0.011
        mist.particleSizeVariation = foam ? 0.02 : 0.006
        mist.particleColor = UIColor(red: 0.93, green: 0.98, blue: 1, alpha: foam ? 0.8 : 0.6)
        mist.stretchFactor = foam ? 0 : 0.05
        // 当たった所の飛び散り（放射状・重力で落ちる）
        splash.emittingDirection = SCNVector3(0, 1, 0)
        splash.spreadingAngle = foam ? 55 : 72
        splash.acceleration = SCNVector3(0, foam ? -1.2 : -5.5, 0)
        splash.particleLifeSpan = foam ? 0.6 : 0.34
        splash.particleLifeSpanVariation = 0.15
        splash.particleVelocity = foam ? 0.55 : (stage == .powerRinse ? 2.2 : 1.4)
        splash.particleVelocityVariation = 0.7
        splash.particleSize = foam ? 0.05 : 0.016
        splash.particleSizeVariation = foam ? 0.03 : 0.01
        splash.particleColor = UIColor(white: 1, alpha: foam ? 0.85 : 0.6)
        splash.stretchFactor = foam ? 0 : 0.04
        // 霧・泡・磨きのきらめき
        drops.emittingDirection = SCNVector3(0, 1, 0)
        drops.spreadingAngle = 80
        drops.acceleration = SCNVector3(0, -0.4, 0)
        drops.particleLifeSpan = 0.55
        drops.particleVelocity = 0.4
        drops.particleVelocityVariation = 0.3
        switch stage {
        case .handScrub:
            drops.particleSize = 0.045
            drops.particleSizeVariation = 0.025
            drops.particleColor = UIColor(white: 1, alpha: 0.8)
        case .drySqueegee:
            drops.particleSize = 0.010
            drops.particleSizeVariation = 0.004
            drops.particleColor = UIColor(red: 0.85, green: 0.95, blue: 1, alpha: 0.6)
        case .waxPolish:
            drops.particleSize = 0.016
            drops.particleSizeVariation = 0.01
            drops.particleColor = UIColor(red: 1, green: 0.95, blue: 0.7, alpha: 0.85)
        default:
            drops.particleSize = 0.16
            drops.particleSizeVariation = 0.08
            drops.particleColor = UIColor(white: 1, alpha: foam ? 0.10 : 0.12)
        }
    }

    func update(_ state: State?, camera: SCNNode, dt: Float) {
        guard let s = state, s.active else {
            // 噴射・粒子は即座に止め、道具だけすっと下げる
            mist.birthRate = 0
            splash.birthRate = 0
            drops.birthRate = 0
            jet.isHidden = true
            padPrimed = false
            visible = max(0, visible - dt * 7)
            recoil = 0
            if visible <= 0 { gun.isHidden = true; hose.isHidden = true; pad.isHidden = true }
            if stage.isSpray && visible > 0 { placeGun(camera) } else { pad.isHidden = true }
            return
        }
        if visible == 0 { aim = s.target }
        visible = min(1, visible + dt * 9)
        aim += (s.target - aim) * min(1, dt * 26)

        if stage.isSpray {
            pad.isHidden = true
            gun.isHidden = false
            hose.isHidden = false
            recoil += dt
            placeGun(camera)
            let tip = gun.simdWorldPosition
            let dist = max(0.1, simd_distance(tip, aim))
            jet.isHidden = visible < 0.5
            jet.simdPosition = tip
            jet.simdLook(at: aim)
            jet.simdScale = SIMD3(1, 1, dist)
            scroll -= dt * (stage == .snowFoam ? 3.2 : 7.5)
            let shift = SCNMatrix4Mult(SCNMatrix4MakeScale(2, max(1, dist * 0.8), 1), SCNMatrix4MakeTranslation(0, scroll, 0))
            jetMaterial.diffuse.contentsTransform = shift
            coreMaterial.diffuse.contentsTransform = shift

            mistEmitter.simdPosition = tip
            mistEmitter.simdLook(at: aim)
            let v: Float = stage == .snowFoam ? 6 : 11
            mist.particleVelocity = CGFloat(v)
            mist.particleLifeSpan = CGFloat(dist / v)
            mist.birthRate = stage == .snowFoam ? 260 : 220

            place(splashEmitter, at: aim + s.normal * 0.02, normal: s.normal)
            splash.birthRate = s.onCar ? (stage == .snowFoam ? 150 : 380) : 60
            drops.birthRate = s.onCar ? 26 : 8
        } else {
            gun.isHidden = true
            hose.isHidden = true
            jet.isHidden = true
            mist.birthRate = 0
            splash.birthRate = 0
            pad.isHidden = !s.onCar
            if !padPrimed { padPos = s.target; padPrimed = true }
            padPos += (s.target - padPos) * min(1, dt * 30)
            place(pad, at: padPos + s.normal * 0.005, normal: s.normal)
            spin += dt * (stage == .waxPolish ? 34 : min(14, s.speed * 9))
            padSpin.eulerAngles.y = stage == .waxPolish ? spin : sin(spin) * 0.28
            let moving = min(1, s.speed / 0.6)
            place(splashEmitter, at: padPos, normal: s.normal)
            let rate: Float = stage == .handScrub ? 70 : (stage == .waxPolish ? 26 : 34)
            drops.birthRate = s.onCar ? CGFloat(rate * (stage == .waxPolish ? 1 : moving)) : 0
        }
    }

    /// 手元（握り）は画面右下に固定し、銃口だけを狙った点へ向ける
    private func placeGun(_ camera: SCNNode) {
        let drop = (1 - visible) * 0.5
        let shake = SIMD3<Float>(sin(recoil * 71), sin(recoil * 57 + 1), 0) * 0.0025
        let hand = camera.simdConvertPosition(SIMD3<Float>(0.27, -0.56 - drop, -1.35) + shake, to: nil)
        let v = aim - hand
        let dir = simd_length(v) > 0.01 ? simd_normalize(v) : SIMD3<Float>(0, 0, -1)
        gun.simdPosition = hand + dir * reach
        gun.simdLook(at: hand + dir * 10)
        bendHose(camera)
    }

    /// 握りの底から画面の外（足元のポンプ）まで、垂れ下がるホース
    private func bendHose(_ camera: SCNNode) {
        let a = gun.simdConvertPosition(hoseRoot, to: nil)
        let down = simd_normalize(gun.simdConvertVector(SIMD3(0, -1, 0.25), to: nil))
        let sway = sin(recoil * 5.3) * 0.02
        let b = camera.simdConvertPosition(SIMD3(0.36 + sway, -1.95, -1.0), to: nil)
        let c1 = a + down * 0.38
        let c2 = camera.simdConvertPosition(SIMD3(0.62 + sway, -1.25, -1.3), to: nil)
        func point(_ t: Float) -> SIMD3<Float> {
            let u = 1 - t
            return a * (u * u * u) + c1 * (3 * u * u * t) + c2 * (3 * u * t * t) + b * (t * t * t)
        }
        let n = Self.hoseSegments
        for (i, node) in hose.childNodes.enumerated() {
            let p = point(Float(i) / Float(n)), q = point(Float(i + 1) / Float(n))
            let d = q - p, len = max(0.001, simd_length(d))
            (node.geometry as? SCNCapsule)?.height = CGFloat(len + 0.04)
            node.simdPosition = (p + q) / 2
            node.simdOrientation = simd_quatf(from: SIMD3(0, 1, 0), to: d / len)
        }
    }

    private func place(_ node: SCNNode, at p: SIMD3<Float>, normal: SIMD3<Float>) {
        node.simdPosition = p
        let up = SIMD3<Float>(0, 1, 0)
        let n = simd_length(normal) > 0.01 ? simd_normalize(normal) : up
        node.simdOrientation = simd_dot(n, up) < -0.999 ? simd_quatf(angle: .pi, axis: SIMD3(1, 0, 0)) : simd_quatf(from: up, to: n)
    }
}
