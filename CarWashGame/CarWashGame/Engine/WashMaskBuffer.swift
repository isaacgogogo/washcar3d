import Foundation
import Metal
import SceneKit
import simd
import UIKit

public struct BrushHitFeedback: Sendable {
    public let painted: Bool
    public let intensityDelta: Float
}

public final class WashMaskBuffer {
    public static let size = 256
    private static let pixelCount = size * size

    public let device: MTLDevice
    public let washTexture: MTLTexture
    public let polishTexture: MTLTexture

    public private(set) var washBytes: [UInt8]
    public private(set) var polishBytes: [UInt8]

    /// Texel indices belonging to washable exterior meshes (`0..<65536`).
    public private(set) var activeIndices: [Int] = []
    /// 進捗の分母。真下を向いた面など、プレイヤーの手が届かない場所は含めない
    public private(set) var scoreIndices: [Int] = []
    private var isGlassMask: [Bool]
    private var isLowerBodyMask: [Bool]

    /// 各テクセルの車体ローカル座標と、近傍検索用の格子（UVの継ぎ目に左右されず、車体表面の丸い範囲を洗うため）
    private var texelPosition: [SIMD3<Float>] = []
    private var grid: [SIMD3<Int32>: [Int32]] = [:]
    private static let gridCell: Float = 0.12
    private var washDirty = false
    private var polishDirty = false

    public init?(device: MTLDevice? = MTLCreateSystemDefaultDevice()) {
        guard let device else { return nil }
        self.device = device

        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm,
            width: Self.size,
            height: Self.size,
            mipmapped: false
        )
        desc.usage = [.shaderRead]
        guard let wTex = device.makeTexture(descriptor: desc),
              let pTex = device.makeTexture(descriptor: desc) else {
            return nil
        }

        self.washTexture = wTex
        self.polishTexture = pTex
        self.washBytes = [UInt8](repeating: 0, count: Self.pixelCount * 4)
        self.polishBytes = [UInt8](repeating: 0, count: Self.pixelCount * 4)
        self.isGlassMask = [Bool](repeating: false, count: Self.pixelCount)
        self.isLowerBodyMask = [Bool](repeating: false, count: Self.pixelCount)
        self.activeIndices = Array(0..<Self.pixelCount)
        self.scoreIndices = self.activeIndices
        uploadAll()
    }

    // MARK: - Exact UV Triangle Rasterizer (only washable exterior materials)

    public func buildCoverage(from scene: SCNScene, washableMaterials: Set<String>) {
        var covered = [Bool](repeating: false, count: Self.pixelCount)
        var glassFlags = [Bool](repeating: false, count: Self.pixelCount)
        var lowerFlags = [Bool](repeating: false, count: Self.pixelCount)
        var reachable = [Bool](repeating: false, count: Self.pixelCount)
        var positionMap = [SIMD3<Float>](repeating: .zero, count: Self.pixelCount)

        scene.rootNode.enumerateChildNodes { node, _ in
            guard let geom = node.geometry,
                  let uvSource = geom.sources(for: .texcoord).first,
                  let posSource = geom.sources(for: .vertex).first else { return }

            let uvs = Self.extractFloat2(from: uvSource)
            let toCar = node.simdWorldTransform
            let positions = Self.extractFloat3(from: posSource).map { p -> SIMD3<Float> in
                let w = toCar * SIMD4<Float>(p.x, p.y, p.z, 1)
                return SIMD3<Float>(w.x, w.y, w.z)
            }
            let normals = geom.sources(for: .normal).first.map { Self.extractFloat3(from: $0) } ?? []
            guard !uvs.isEmpty, !positions.isEmpty else { return }

            let mats = geom.materials
            for (elemIdx, element) in geom.elements.enumerated() {
                let matName = mats.isEmpty ? "" : (mats[elemIdx % mats.count].name ?? "")
                guard washableMaterials.contains(matName), element.primitiveType == .triangles else { continue }
                let isGlass = (matName == VehicleCatalog.glassMaterialName)

                let indices = Self.extractIndices(from: element)
                var t = 0
                while t + 2 < indices.count {
                    let i0 = indices[t], i1 = indices[t + 1], i2 = indices[t + 2]
                    t += 3
                    guard max(i0, i1, i2) < uvs.count, max(i0, i1, i2) < positions.count else { continue }
                    let p0 = positions[i0], p1 = positions[i1], p2 = positions[i2]
                    let avgY = (p0.y + p1.y + p2.y) / 3.0
                    var facesDown = false
                    if max(i0, i1, i2) < normals.count {
                        let n = normals[i0] + normals[i1] + normals[i2]
                        let len = simd_length(n)
                        facesDown = len > 1e-5 && n.y / len < -0.45
                    }
                    let isLower = avgY < 0.72
                    let canReach = !facesDown && avgY > 0.10
                    Self.rasterizeTriangle(uv0: uvs[i0], uv1: uvs[i1], uv2: uvs[i2]) { idx, w0, w1, w2 in
                        covered[idx] = true
                        positionMap[idx] = p0 * w0 + p1 * w1 + p2 * w2
                        if isGlass { glassFlags[idx] = true }
                        if isLower { lowerFlags[idx] = true }
                        if canReach { reachable[idx] = true }
                    }
                }
            }
        }

        // Dilate by 1 texel to eliminate seam edge fringes
        var dilated = covered
        let s = Self.size
        for y in 0..<s {
            for x in 0..<s where covered[y * s + x] {
                let src = y * s + x
                for dy in -1...1 {
                    for dx in -1...1 {
                        let nx = x + dx, ny = y + dy
                        guard nx >= 0, nx < s, ny >= 0, ny < s else { continue }
                        let ni = ny * s + nx
                        if !covered[ni] && !dilated[ni] {
                            dilated[ni] = true
                            positionMap[ni] = positionMap[src]
                            glassFlags[ni] = glassFlags[src]
                            lowerFlags[ni] = lowerFlags[src]
                        }
                    }
                }
            }
        }

        var active = (0..<Self.pixelCount).filter { dilated[$0] }
        if active.isEmpty { active = Array(0..<Self.pixelCount) }
        let score = active.filter { covered[$0] && reachable[$0] }
        activeIndices = active
        scoreIndices = score.isEmpty ? active : score
        isGlassMask = glassFlags
        isLowerBodyMask = lowerFlags
        texelPosition = positionMap

        grid.removeAll(keepingCapacity: true)
        for i in active {
            grid[Self.cell(positionMap[i]), default: []].append(Int32(i))
        }
    }

    private func forEachTexel(near center: SIMD3<Float>, radius: Float, _ body: (_ index: Int, _ normalizedDistance: Float) -> Void) {
        let lo = Self.cell(center - SIMD3<Float>(repeating: radius))
        let hi = Self.cell(center + SIMD3<Float>(repeating: radius))
        for gx in lo.x...hi.x {
            for gy in lo.y...hi.y {
                for gz in lo.z...hi.z {
                    guard let bucket = grid[SIMD3<Int32>(gx, gy, gz)] else { continue }
                    for raw in bucket {
                        let d = simd_distance(texelPosition[Int(raw)], center) / radius
                        if d < 1 { body(Int(raw), d) }
                    }
                }
            }
        }
    }

    /// なめらかな3次元ノイズ(0...1)
    private static func noise(_ p: SIMD3<Float>) -> Float {
        let f0 = SIMD3<Float>(floor(p.x), floor(p.y), floor(p.z))
        let f = p - f0
        let u = f * f * (SIMD3<Float>(repeating: 3) - 2 * f)
        func h(_ x: Float, _ y: Float, _ z: Float) -> Float {
            let v = sin(f0.x * 127.1 + x * 127.1 + (f0.y + y) * 311.7 + (f0.z + z) * 74.7) * 43758.547
            return v - floor(v)
        }
        func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
        let x00 = mix(h(0, 0, 0), h(1, 0, 0), u.x), x10 = mix(h(0, 1, 0), h(1, 1, 0), u.x)
        let x01 = mix(h(0, 0, 1), h(1, 0, 1), u.x), x11 = mix(h(0, 1, 1), h(1, 1, 1), u.x)
        return mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z)
    }

    private static func cell(_ p: SIMD3<Float>) -> SIMD3<Int32> {
        SIMD3<Int32>(Int32(floor(p.x / gridCell)), Int32(floor(p.y / gridCell)), Int32(floor(p.z / gridCell)))
    }

    // MARK: - Dirty Car Generation & Stage Reset

    public func seedDirtyCar(seed: UInt32, dirtIntensity: Float = 1.0, withFilm: Bool = true) {
        var rng = SeededRNG(seed: seed == 0 ? 1337 : seed)
        let offset = SIMD3<Float>(Float(rng.nextInt(bound: 500)), Float(rng.nextInt(bound: 500)), Float(rng.nextInt(bound: 500)))
        for i in 0..<Self.pixelCount {
            let k = i * 4
            for c in 0..<4 { washBytes[k + c] = 0; polishBytes[k + c] = 0 }
            polishBytes[k + 3] = 255
        }
        // 車体表面に沿った、むらのある汚れ（下ほど濃い）
        for i in activeIndices {
            let k = i * 4
            let p = i < texelPosition.count ? texelPosition[i] : .zero
            let n = Self.noise(p * 2.6 + offset) * 0.6 + Self.noise(p * 7.5 + offset) * 0.4
            let low = max(0, min(1, (1.05 - p.y) / 0.85))
            var mud = 92 + 105 * low * low + (n - 0.5) * 120
            var film = 168 + (n - 0.5) * 50
            if isGlassMask[i] { mud = 84 + (n - 0.5) * 60; film = 150 + (n - 0.5) * 40 }
            washBytes[k] = UInt8(clamping: Int(max(62, mud) * dirtIntensity))
            washBytes[k + 1] = UInt8(clamping: Int(film * dirtIntensity))
        }
        // 跳ねた泥のかたまり
        if !texelPosition.isEmpty {
            for _ in 0..<Int(70 * dirtIntensity) {
                let center = texelPosition[activeIndices[rng.nextInt(bound: activeIndices.count)]]
                let chance = center.y < 0.75 ? 1.0 : 0.35
                guard Double(rng.nextInt(bound: 1000)) / 1000 < chance else { continue }
                let radius = 0.05 + Float(rng.nextInt(bound: 100)) / 100 * 0.15
                forEachTexel(near: center, radius: radius) { i, d in
                    let t = 1 - d
                    let mud = 250 * t * t * (3 - 2 * t) * (0.8 + 0.4 * Self.noise(texelPosition[i] * 22))
                    let k = i * 4
                    if mud > Float(washBytes[k]) {
                        washBytes[k] = UInt8(clamping: Int(mud))
                        washBytes[k + 1] = max(washBytes[k + 1], UInt8(clamping: Int(mud * 0.9)))
                    }
                }
            }
        }
        // 水洗いコースの車は、水で落ちる汚れだけが付いている
        if !withFilm {
            for i in 0..<Self.pixelCount { washBytes[i * 4 + 1] = 0 }
        }
        uploadAll()
    }

    public func setCleanShowroomState() {
        for i in 0..<Self.pixelCount {
            let k = i * 4
            washBytes[k] = 0
            washBytes[k + 1] = 0
            washBytes[k + 2] = 0
            washBytes[k + 3] = 0
            polishBytes[k] = 225
            polishBytes[k + 1] = 0
            polishBytes[k + 2] = 0
            polishBytes[k + 3] = 255
        }
        uploadAll()
    }

    // MARK: - Interactive Brush Painting

    /// 車体ローカル座標 `center` を中心に、半径 `radius`(m) の表面を洗う。`flush()` を呼ぶまで GPU へは送らない。
    @discardableResult
    public func applyBrush(at center: SIMD3<Float>, stage: WashStage, radius: Float, amount: Float) -> BrushHitFeedback {
        guard center.x.isFinite, center.y.isFinite, center.z.isFinite,
              radius.isFinite, amount.isFinite, radius > 0.001, radius < 2, amount > 0 else {
            return BrushHitFeedback(painted: false, intensityDelta: 0)
        }
        var totalDelta: Float = 0
        forEachTexel(near: center, radius: radius) { i, d in
            // 中央は均一、縁だけなだらかに弱まる
            let edge = max(0, min(1, (d - 0.5) / 0.5))
            let falloff = (1 - edge * edge * (3 - 2 * edge)) * amount
            totalDelta += paintTexel(i, stage: stage, falloff: falloff)
        }
        return BrushHitFeedback(painted: totalDelta > 0.05, intensityDelta: totalDelta)
    }

    public func flush() {
        if washDirty { uploadWash(); washDirty = false }
        if polishDirty { uploadPolish(); polishDirty = false }
    }

    @inline(__always)
    private func paintTexel(_ i: Int, stage: WashStage, falloff: Float) -> Float {
        let k = i * 4
        var totalDelta: Float = 0
        switch stage {
        case .preRinse:
            let oldMud = washBytes[k]
            if oldMud > 0 {
                let drop = UInt8(clamping: Int(falloff * 255.0))
                let newMud = oldMud > drop ? oldMud - drop : 0
                washBytes[k] = newMud
                totalDelta += Float(oldMud - newMud) / 255.0
                washDirty = true
            }
            let wetTarget = UInt8(clamping: Int(185.0 * falloff + Float(washBytes[k + 3])))
            if wetTarget > washBytes[k + 3] {
                washBytes[k + 3] = min(210, wetTarget)
                washDirty = true
            }

        case .snowFoam:
            let oldFoam = washBytes[k + 2]
            let addFoam = Int(falloff * 245.0)
            let newFoam = UInt8(clamping: Int(oldFoam) + addFoam)
            if newFoam > oldFoam {
                washBytes[k + 2] = newFoam
                totalDelta += Float(newFoam - oldFoam) / 255.0
                washDirty = true
            }

        case .handScrub:
            let oldFilm = washBytes[k + 1]
            if oldFilm > 0 {
                let drop = UInt8(clamping: Int(falloff * 245.0))
                let newFilm = oldFilm > drop ? oldFilm - drop : 0
                washBytes[k + 1] = newFilm
                totalDelta += Float(oldFilm - newFilm) / 255.0
                washDirty = true
            }
            // Scrubbing whips up lather in the foam channel
            let lather = UInt8(clamping: max(Int(washBytes[k + 2]), min(210, Int(washBytes[k + 2]) + Int(falloff * 210.0))))
            if lather > washBytes[k + 2] {
                washBytes[k + 2] = lather
                washDirty = true
            }

        case .powerRinse:
            let oldFoam = washBytes[k + 2]
            let oldMud = washBytes[k]
            let drop = UInt8(clamping: Int(falloff * 255.0))
            if oldFoam > 0 || oldMud > 0 {
                let newFoam = oldFoam > drop ? oldFoam - drop : 0
                let newMud = oldMud > drop ? oldMud - drop : 0
                washBytes[k + 2] = newFoam
                washBytes[k] = newMud
                let foamDiff = Int(oldFoam) - Int(newFoam)
                let mudDiff = Int(oldMud) - Int(newMud)
                totalDelta += Float(foamDiff + mudDiff) / 255.0
                washDirty = true
            }
            let wet = UInt8(clamping: max(Int(washBytes[k + 3]), min(238, Int(washBytes[k + 3]) + Int(falloff * 238.0))))
            if wet > washBytes[k + 3] {
                washBytes[k + 3] = wet
                washDirty = true
            }

        case .drySqueegee:
            let oldWet = washBytes[k + 3]
            if oldWet > 0 {
                let glassBoost: Float = isGlassMask[i] ? 1.35 : 1.0
                let drop = UInt8(clamping: Int(falloff * glassBoost * 255.0))
                let newWet = oldWet > drop ? oldWet - drop : 0
                washBytes[k + 3] = newWet
                totalDelta += Float(oldWet - newWet) / 255.0
                washDirty = true
            }

        case .waxPolish:
            let oldWax = polishBytes[k]
            if oldWax < 255 {
                let addWax = Int(falloff * 250.0)
                let newWax = UInt8(clamping: Int(oldWax) + addWax)
                polishBytes[k] = newWax
                totalDelta += Float(newWax - oldWax) / 255.0
                polishDirty = true
            }
        }


        // Clear radar highlight immediately on touched area
        if polishBytes[k + 1] > 0 {
            polishBytes[k + 1] = 0
            polishDirty = true
        }
        return totalDelta
    }

    // MARK: - Stage Progress & Auto-Snap

    public func stageProgress(for stage: WashStage) -> Double {
        guard !scoreIndices.isEmpty else { return 1.0 }
        var completed = 0
        for idx in scoreIndices {
            let k = idx * 4
            switch stage {
            case .preRinse:
                if washBytes[k] < 40 { completed += 1 }
            case .snowFoam:
                if washBytes[k + 2] > 165 { completed += 1 }
            case .handScrub:
                if washBytes[k + 1] < 40 { completed += 1 }
            case .powerRinse:
                if washBytes[k + 2] < 32 && washBytes[k] < 35 { completed += 1 }
            case .drySqueegee:
                if washBytes[k + 3] < 40 { completed += 1 }
            case .waxPolish:
                if polishBytes[k] > 180 { completed += 1 }
            }
        }
        return Double(completed) / Double(scoreIndices.count)
    }

    public func snapCleanStage(_ stage: WashStage) {
        for idx in activeIndices {
            let k = idx * 4
            switch stage {
            case .preRinse:
                washBytes[k] = 0
                washBytes[k + 3] = max(washBytes[k + 3], 150)
            case .snowFoam:
                washBytes[k + 2] = max(washBytes[k + 2], 235)
            case .handScrub:
                washBytes[k + 1] = 0
                washBytes[k + 2] = max(washBytes[k + 2], 210)
            case .powerRinse:
                washBytes[k] = 0
                washBytes[k + 2] = 0
                washBytes[k + 3] = max(washBytes[k + 3], 225)
            case .drySqueegee:
                washBytes[k + 3] = 0
            case .waxPolish:
                polishBytes[k] = 255
            }
            polishBytes[k + 1] = 0
        }
        uploadAll()
    }

    public func triggerRadarPulse(for stage: WashStage, strength: UInt8 = 255) {
        for idx in scoreIndices {
            let k = idx * 4
            let needsWork: Bool
            switch stage {
            case .preRinse: needsWork = washBytes[k] >= 40
            case .snowFoam: needsWork = washBytes[k + 2] <= 165
            case .handScrub: needsWork = washBytes[k + 1] >= 40
            case .powerRinse: needsWork = washBytes[k + 2] >= 32 || washBytes[k] >= 35
            case .drySqueegee: needsWork = washBytes[k + 3] >= 40
            case .waxPolish: needsWork = polishBytes[k] <= 180
            }
            polishBytes[k + 1] = needsWork ? strength : 0
        }
        uploadPolish()
    }

    public func fadeRadarPulse() -> Bool {
        var anyLit = false
        for i in 0..<Self.pixelCount {
            let k = i * 4 + 1
            if polishBytes[k] > 0 {
                polishBytes[k] = polishBytes[k] > 28 ? polishBytes[k] - 28 : 0
                if polishBytes[k] > 0 { anyLit = true }
            }
        }
        uploadPolish()
        return anyLit
    }

    // MARK: - Persistence Compression

    public func exportMasks() -> (wash: Data?, polish: Data?) {
        let wData = try? (Data(washBytes) as NSData).compressed(using: .lzfse) as Data
        let pData = try? (Data(polishBytes) as NSData).compressed(using: .lzfse) as Data
        return (wData, pData)
    }

    public func restoreMasks(wash: Data?, polish: Data?) -> Bool {
        guard let wash, let polish,
              let wRaw = try? (wash as NSData).decompressed(using: .lzfse) as Data,
              let pRaw = try? (polish as NSData).decompressed(using: .lzfse) as Data,
              wRaw.count == Self.pixelCount * 4,
              pRaw.count == Self.pixelCount * 4 else {
            return false
        }
        washBytes = [UInt8](wRaw)
        polishBytes = [UInt8](pRaw)
        uploadAll()
        return true
    }

    // MARK: - GPU Upload

    public func uploadAll() {
        uploadWash()
        uploadPolish()
    }

    private func uploadWash() {
        let region = MTLRegionMake2D(0, 0, Self.size, Self.size)
        washBytes.withUnsafeBytes { ptr in
            if let base = ptr.baseAddress {
                washTexture.replace(region: region, mipmapLevel: 0, withBytes: base, bytesPerRow: Self.size * 4)
            }
        }
    }

    private func uploadPolish() {
        let region = MTLRegionMake2D(0, 0, Self.size, Self.size)
        polishBytes.withUnsafeBytes { ptr in
            if let base = ptr.baseAddress {
                polishTexture.replace(region: region, mipmapLevel: 0, withBytes: base, bytesPerRow: Self.size * 4)
            }
        }
    }

    // MARK: - Private Geometry Extractors

    private static func extractFloat2(from source: SCNGeometrySource) -> [SIMD2<Float>] {
        guard source.usesFloatComponents, source.bytesPerComponent == 4 else { return [] }
        var out: [SIMD2<Float>] = []
        out.reserveCapacity(source.vectorCount)
        source.data.withUnsafeBytes { raw in
            for i in 0..<source.vectorCount {
                let off = source.dataOffset + i * source.dataStride
                if off + 8 <= raw.count {
                    let u = raw.loadUnaligned(fromByteOffset: off, as: Float.self)
                    let v = raw.loadUnaligned(fromByteOffset: off + 4, as: Float.self)
                    out.append(SIMD2<Float>(u, v))
                }
            }
        }
        return out
    }

    private static func extractFloat3(from source: SCNGeometrySource) -> [SIMD3<Float>] {
        guard source.usesFloatComponents, source.bytesPerComponent == 4 else { return [] }
        var out: [SIMD3<Float>] = []
        out.reserveCapacity(source.vectorCount)
        source.data.withUnsafeBytes { raw in
            for i in 0..<source.vectorCount {
                let off = source.dataOffset + i * source.dataStride
                if off + 12 <= raw.count {
                    let x = raw.loadUnaligned(fromByteOffset: off, as: Float.self)
                    let y = raw.loadUnaligned(fromByteOffset: off + 4, as: Float.self)
                    let z = raw.loadUnaligned(fromByteOffset: off + 8, as: Float.self)
                    out.append(SIMD3<Float>(x, y, z))
                }
            }
        }
        return out
    }

    private static func extractIndices(from element: SCNGeometryElement) -> [Int] {
        let count = element.primitiveCount * 3
        var out: [Int] = []
        out.reserveCapacity(count)
        element.data.withUnsafeBytes { raw in
            if element.bytesPerIndex == 4 {
                for i in 0..<count where i * 4 + 4 <= raw.count {
                    out.append(Int(raw.loadUnaligned(fromByteOffset: i * 4, as: UInt32.self)))
                }
            } else if element.bytesPerIndex == 2 {
                for i in 0..<count where i * 2 + 2 <= raw.count {
                    out.append(Int(raw.loadUnaligned(fromByteOffset: i * 2, as: UInt16.self)))
                }
            }
        }
        return out
    }

    private static func rasterizeTriangle(
        uv0: SIMD2<Float>, uv1: SIMD2<Float>, uv2: SIMD2<Float>,
        emit: (_ index: Int, _ w0: Float, _ w1: Float, _ w2: Float) -> Void
    ) {
        guard uv0.x.isFinite, uv0.y.isFinite,
              uv1.x.isFinite, uv1.y.isFinite,
              uv2.x.isFinite, uv2.y.isFinite else { return }
        let s = Float(Self.size)
        let p0 = SIMD2<Float>(uv0.x * s, uv0.y * s)
        let p1 = SIMD2<Float>(uv1.x * s, uv1.y * s)
        let p2 = SIMD2<Float>(uv2.x * s, uv2.y * s)

        let minX = max(0, Int(floor(min(p0.x, p1.x, p2.x))))
        let maxX = min(Self.size - 1, Int(ceil(max(p0.x, p1.x, p2.x))))
        let minY = max(0, Int(floor(min(p0.y, p1.y, p2.y))))
        let maxY = min(Self.size - 1, Int(ceil(max(p0.y, p1.y, p2.y))))
        guard minX <= maxX, minY <= maxY else { return }

        let area = edgeFunc(p0, p1, p2)
        if abs(area) < 1e-4 {
            let cx = max(0, min(Self.size - 1, Int((p0.x + p1.x + p2.x) / 3.0)))
            let cy = max(0, min(Self.size - 1, Int((p0.y + p1.y + p2.y) / 3.0)))
            emit(cy * Self.size + cx, 1 / 3, 1 / 3, 1 / 3)
            return
        }

        let invArea = 1.0 / area
        for y in minY...maxY {
            for x in minX...maxX {
                let pt = SIMD2<Float>(Float(x) + 0.5, Float(y) + 0.5)
                let w0 = edgeFunc(p1, p2, pt) * invArea
                let w1 = edgeFunc(p2, p0, pt) * invArea
                let w2 = edgeFunc(p0, p1, pt) * invArea
                if w0 >= -0.02 && w1 >= -0.02 && w2 >= -0.02 {
                    emit(y * Self.size + x, w0, w1, w2)
                }
            }
        }
    }

    private static func edgeFunc(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>) -> Float {
        (c.x - a.x) * (b.y - a.y) - (c.y - a.y) * (b.x - a.x)
    }
}

public struct SeededRNG {
    private var state: UInt64
    public init(seed: UInt32) {
        self.state = UInt64(seed) | 1
    }
    public mutating func next() -> UInt32 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return UInt32(truncatingIfNeeded: state >> 32)
    }
    public mutating func nextInt(bound: Int) -> Int {
        guard bound > 0 else { return 0 }
        return Int(next() % UInt32(bound))
    }
}
