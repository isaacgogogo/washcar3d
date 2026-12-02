import Foundation
import SceneKit
import UIKit

/// 3Dモデルをその場で撮影して、図鑑・商品棚・道具棚の絵にする
@MainActor
public final class ThumbnailStudio: ObservableObject {
    private unowned let street: StreetScene
    private var cache: [String: UIImage] = [:]
    private lazy var renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
    private let previewFactory = StreetScene()

    init(street: StreetScene) { self.street = street }

    /// 図鑑のミニカー。`silhouette` は未発見の影絵
    public func car(_ vehicle: VehicleDefinition, color: PaintColor, silhouette: Bool) -> UIImage? {
        let key = silhouette ? "s_\(vehicle.id)" : "c_\(vehicle.id)_\(color.id)"
        if let hit = cache[key] { return hit }
        guard let node = street.makeCar(vehicle, color: color, dirty: false) else { return nil }
        if silhouette {
            let dark = SCNMaterial()
            dark.lightingModel = .constant
            dark.diffuse.contents = UIColor(red: 0.16, green: 0.12, blue: 0.10, alpha: 1)
            node.enumerateHierarchy { n, _ in
                guard let g = n.geometry else { return }
                g.materials = Array(repeating: dark, count: max(1, g.materials.count))
            }
        }
        // 影板は写さない
        node.childNodes.filter { $0.geometry is SCNPlane }.forEach { $0.removeFromParentNode() }
        return shoot(node, key: key, yaw: 0.72, pitch: 0.2, size: CGSize(width: 300, height: 210), fill: 0.96)
    }

    public func item(_ item: ShopItem, level: Int = 1) -> UIImage? {
        let key = "i_\(item.rawValue)_\(level)"
        if let hit = cache[key] { return hit }
        let node = SCNNode()
        if item == .parking {
            let car = SCNNode()
            previewFactory.buildParkingPreview(into: car)
            node.addChildNode(car)
        } else {
            previewFactory.buildItem(item, level: level, into: node)
        }
        if item == .nobori || item == .bench { keepNearest(node) }
        return shoot(node, key: key, yaw: .pi - 0.45, pitch: 0.12, size: CGSize(width: 260, height: 260), fill: 0.92)
    }

    public func tool(_ stage: WashStage) -> UIImage? {
        let key = "t_\(stage.rawValue)"
        if let hit = cache[key] { return hit }
        let node = SCNNode(), gun = SCNNode(), pad = SCNNode()
        node.addChildNode(gun)
        node.addChildNode(pad)
        ToolRig.buildModel(stage, gun: gun, pad: pad)
        gun.eulerAngles = SCNVector3(0, -Float.pi / 2, 0)
        let yaw: Float = stage.isSpray ? 0.25 : 0.6
        return shoot(node, key: key, yaw: yaw, pitch: stage.isSpray ? 0.1 : 0.6, size: CGSize(width: 220, height: 220), fill: 0.92)
    }

    /// 左右に分かれて置かれる設備は片側だけ写す
    private func keepNearest(_ node: SCNNode) {
        let side = node.childNodes.first?.position.x ?? 0
        node.childNodes.filter { ($0.position.x < 0) != (side < 0) }.forEach { $0.removeFromParentNode() }
    }

    private func shoot(_ node: SCNNode, key: String, yaw: Float, pitch: Float, size: CGSize, fill: Float) -> UIImage? {
        guard renderer.device != nil else { return nil }
        node.enumerateHierarchy { n, _ in n.removeAllActions(); n.categoryBitMask = 1 }
        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        scene.rootNode.addChildNode(node)
        scene.lightingEnvironment.contents = UIColor(white: 0.82, alpha: 1)
        scene.lightingEnvironment.intensity = 1.0
        for (dir, power): (SCNVector3, CGFloat) in [(SCNVector3(-0.7, 0.6, 0), 900), (SCNVector3(-0.4, -2.4, 0), 620)] {
            let l = SCNNode()
            l.light = SCNLight()
            l.light?.type = .directional
            l.light?.intensity = power
            l.eulerAngles = dir
            scene.rootNode.addChildNode(l)
        }
        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light?.type = .ambient
        amb.light?.intensity = 620
        scene.rootNode.addChildNode(amb)
        let box = node.boundingBox
        let center = SIMD3<Float>((box.min.x + box.max.x) / 2, (box.min.y + box.max.y) / 2, (box.min.z + box.max.z) / 2)
        let dir = SIMD3<Float>(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
        let right = simd_normalize(simd_cross(SIMD3(0, 1, 0), dir)), up = simd_cross(dir, right)
        var halfW: Float = 0.01, halfH: Float = 0.01, depth: Float = 1
        for x in [box.min.x, box.max.x] {
            for y in [box.min.y, box.max.y] {
                for z in [box.min.z, box.max.z] {
                    let d = SIMD3<Float>(x, y, z) - center
                    halfW = max(halfW, abs(simd_dot(d, right)))
                    halfH = max(halfH, abs(simd_dot(d, up)))
                    depth = max(depth, simd_length(d))
                }
            }
        }
        let cam = SCNNode()
        cam.camera = SCNCamera()
        cam.camera?.usesOrthographicProjection = true
        let aspect = Float(size.width / size.height)
        cam.camera?.orthographicScale = Double(max(halfH, halfW / aspect) / fill)
        cam.camera?.zNear = 0.01
        cam.camera?.zFar = Double(depth * 8 + 10)
        cam.simdPosition = center + dir * (depth * 3 + 2)
        cam.simdLook(at: center)
        scene.rootNode.addChildNode(cam)
        renderer.scene = scene
        renderer.pointOfView = cam
        let image = renderer.snapshot(atTime: 0, with: CGSize(width: size.width * 1.5, height: size.height * 1.5), antialiasingMode: .multisampling4X)
        cache[key] = image
        return image
    }
}
