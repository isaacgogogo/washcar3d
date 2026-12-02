import Foundation

/// 店ごとの街区。店を移ると街並み・空・光・通る車が変わる。
public struct District: Sendable {
    public let name: String
    public let tagline: String
    /// 空（上・中・地平）と地面側の色
    public let sky: [String]
    public let fog: String
    public let environment: Double
    public let keyColor: String
    public let keyIntensity: Double
    public let fillIntensity: Double
    public let ambientIntensity: Double
    public let road: String
    public let sidewalk: String
    public let line: String
    public let isNight: Bool
    public let traffic: [String: Int]

    public static func of(_ tier: BayTier) -> District {
        switch tier {
        case .streetCorner:
            return District(
                name: "下町商店街", tagline: "ご近所さんが通う、昔ながらの通り",
                sky: ["#3380D6", "#80C7F5", "#DBF0FA", "#5C6675"], fog: "#BDDEF5",
                environment: 1.15, keyColor: "#FFFAF0", keyIntensity: 1300, fillIntensity: 760, ambientIntensity: 680,
                road: "#3A3E45", sidewalk: "#B9B6AE", line: "#EDEDE8", isNight: false,
                traffic: ["01_kei_suv": 10, "02_kei_van": 10, "03_sports_coupe": 2, "09_pickup_4x4": 3, "06_police_patrol": 2,
                          "05_ambulance": 1, "07_garbage_truck": 3, "04_fire_truck": 1, "08_city_bus": 3, "10_vintage_car": 1])
        case .coveredStall:
            return District(
                name: "郊外ロードサイド", tagline: "山が見える国道ぞい。週末ドライブの車が多い",
                sky: ["#4C8FC9", "#A9D3E8", "#FFE9C4", "#6E7A5A"], fog: "#E6E3CE",
                environment: 1.1, keyColor: "#FFE3B0", keyIntensity: 1380, fillIntensity: 700, ambientIntensity: 620,
                road: "#484B4F", sidewalk: "#9DB07A", line: "#F3E7A8", isNight: false,
                traffic: ["01_kei_suv": 9, "02_kei_van": 5, "03_sports_coupe": 6, "09_pickup_4x4": 11, "06_police_patrol": 2,
                          "05_ambulance": 1, "07_garbage_truck": 2, "04_fire_truck": 1, "08_city_bus": 2, "10_vintage_car": 2])
        case .neonWashBay:
            return District(
                name: "ネオン繁華街", tagline: "眠らない夜の街。働く車もひっきりなし",
                sky: ["#080B22", "#1A1A4A", "#57307A", "#14162A"], fog: "#2A2150",
                environment: 0.62, keyColor: "#C9D4FF", keyIntensity: 780, fillIntensity: 620, ambientIntensity: 640,
                road: "#191C28", sidewalk: "#3D3F52", line: "#C8D3E8", isNight: true,
                traffic: ["01_kei_suv": 5, "02_kei_van": 6, "03_sports_coupe": 9, "09_pickup_4x4": 3, "06_police_patrol": 7,
                          "05_ambulance": 5, "07_garbage_truck": 5, "04_fire_truck": 2, "08_city_bus": 4, "10_vintage_car": 1])
        case .flagshipStudio:
            return District(
                name: "湾岸プレミアム", tagline: "海と橋をのぞむ高級ブティック街",
                sky: ["#3A5BA8", "#F0A78C", "#FFDFA0", "#7B6C72"], fog: "#F5CFAE",
                environment: 1.1, keyColor: "#FFD9A0", keyIntensity: 1300, fillIntensity: 720, ambientIntensity: 640,
                road: "#5A5560", sidewalk: "#E4D8C6", line: "#FFF6E0", isNight: false,
                traffic: ["01_kei_suv": 4, "02_kei_van": 2, "03_sports_coupe": 11, "09_pickup_4x4": 3, "06_police_patrol": 3,
                          "05_ambulance": 2, "07_garbage_truck": 1, "04_fire_truck": 3, "08_city_bus": 5, "10_vintage_car": 6])
        }
    }
}
