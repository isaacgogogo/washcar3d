import Foundation
import SceneKit
import simd

/// 地面(XZ)上の経路。車は進行方向を向いて走り、`reverse` の区間は後退する。
public struct PathLeg {
    public let points: [SIMD2<Float>]
    public let reverse: Bool
    public let length: Float

    public init(_ points: [SIMD2<Float>], reverse: Bool = false) {
        self.points = points
        self.reverse = reverse
        self.length = zip(points, points.dropFirst()).reduce(0) { $0 + simd_distance($1.0, $1.1) }
    }

    /// 始点から `distance` 進んだ位置と車の向き(yaw)
    public func sample(_ distance: Float) -> (position: SIMD2<Float>, yaw: Float) {
        var rest = max(0, min(length, distance))
        for (a, b) in zip(points, points.dropFirst()) {
            let d = simd_distance(a, b)
            if rest <= d || b == points.last! {
                let t = d > 1e-5 ? min(1, rest / d) : 1
                var dir = b - a
                if reverse { dir = -dir }
                return (a + (b - a) * t, atan2(dir.x, dir.y))
            }
            rest -= d
        }
        return (points.last ?? .zero, 0)
    }

    /// 角を丸める二次ベジェ
    public static func curve(_ a: SIMD2<Float>, _ c: SIMD2<Float>, _ b: SIMD2<Float>, steps: Int = 18) -> [SIMD2<Float>] {
        (0...steps).map { i in
            let t = Float(i) / Float(steps), u = 1 - t
            return a * (u * u) + c * (2 * u * t) + b * (t * t)
        }
    }
}

/// 経路を区間ごとに加減速しながらなぞる
public struct PathMotion {
    private let legs: [PathLeg]
    private let speed: Float
    private var leg = 0
    private var clock: Float = 0

    public init(legs: [PathLeg], speed: Float) {
        self.legs = legs.filter { $0.length > 0.01 }
        self.speed = speed
    }

    public var started: Bool { leg > 0 || clock > 0 }

    private func duration(_ l: PathLeg) -> Float { max(0.35, l.length / (speed * (l.reverse ? 0.75 : 1))) }

    /// 進めた結果の姿勢。終端に達したら finished = true
    public mutating func advance(_ dt: Float) -> (position: SIMD2<Float>, yaw: Float, finished: Bool) {
        guard !legs.isEmpty else { return (.zero, 0, true) }
        clock += dt
        if clock >= duration(legs[leg]) {
            if leg == legs.count - 1 {
                let end = legs[leg].sample(legs[leg].length)
                return (end.position, end.yaw, true)
            }
            clock -= duration(legs[leg])
            leg += 1
        }
        let t = min(1, clock / duration(legs[leg]))
        let s = legs[leg].sample(legs[leg].length * t * t * (3 - 2 * t))
        return (s.position, s.yaw, false)
    }
}

/// 車の行き先
public enum ParkingSpot: Equatable, Hashable, Sendable {
    /// 待ちスペース
    case slot(Int)
    /// 洗車スペース
    case bay(Int)

    var x: Float {
        switch self {
        case .slot(let i): return StreetLayout.slotX[min(i, StreetLayout.slotX.count - 1)]
        case .bay(let i): return StreetLayout.bayX[min(i, StreetLayout.bayX.count - 1)]
        }
    }

    var z: Float {
        switch self {
        case .slot: return StreetLayout.slotZ
        case .bay: return 0
        }
    }
}

/// 店先の寸法と動線。洗車スペースと待ちスペースが横に交互に並ぶ
public enum StreetLayout {
    /// 手前車線（店側・-x 方向へ走る。左側通行なので店へは左折で入れる）
    public static let nearLaneZ: Float = -11.3
    public static let farLaneZ: Float = -14.7
    public static let bayX: [Float] = [0, 6, -6, 12, -12]
    public static let slotX: [Float] = [3, -3, 9, -9, 15, -15]
    public static let slotZ: Float = -5.9
    static let apronZ: Float = -9.4
    static let turn: Float = 2.6

    /// 敷地の半幅（店が大きいほど広い）
    public static func lotHalf(shop: Int) -> Float { [10.6, 10.6, 14.2, 17.4][max(0, min(3, shop - 1))] }

    /// 車線 → 敷地内。始点は (x + 5, 車線)
    public static func entry(_ spot: ParkingSpot) -> PathLeg {
        PathLeg(
            PathLeg.curve(SIMD2(spot.x + 5, nearLaneZ), SIMD2(spot.x, nearLaneZ), SIMD2(spot.x, -7.4)) + [SIMD2(spot.x, spot.z)]
        )
    }

    /// 頭から停めた場所から歩道前へバックで出て、x = `end` まで下がる
    static func backOut(_ spot: ParkingSpot, to end: Float) -> PathLeg {
        PathLeg(
            [SIMD2(spot.x, spot.z), SIMD2(spot.x, apronZ + turn)]
                + PathLeg.curve(SIMD2(spot.x, apronZ + turn), SIMD2(spot.x, apronZ), SIMD2(spot.x + turn, apronZ))
                + [SIMD2(max(end, spot.x + turn), apronZ)],
            reverse: true
        )
    }

    /// 待ちスペース → 洗車スペース
    public static func move(from: ParkingSpot, to: ParkingSpot) -> [PathLeg] {
        let start = max(from.x, to.x) + turn
        return [
            backOut(from, to: start),
            PathLeg(
                [SIMD2(start, apronZ)]
                    + PathLeg.curve(SIMD2(to.x + turn, apronZ), SIMD2(to.x, apronZ), SIMD2(to.x, apronZ + turn))
                    + [SIMD2(to.x, to.z)]
            ),
        ]
    }

    /// 通りへ出て、手前車線に合流するところまで
    public static func leave(_ spot: ParkingSpot) -> [PathLeg] {
        let x = spot.x + turn
        return [
            backOut(spot, to: x),
            PathLeg(PathLeg.curve(SIMD2(x, apronZ), SIMD2(x - 3, apronZ), SIMD2(x - 6, nearLaneZ))),
        ]
    }
}
