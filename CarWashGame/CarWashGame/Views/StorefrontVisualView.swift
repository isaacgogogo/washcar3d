import SwiftUI

/// 店舗の豪華さ・建築ランクを数字だけでなくイラスト外観で直感的に表現するコンポーネント
public struct StorefrontIllustrationView: View {
    public let tier: BayTier
    public var size: CGFloat = 46

    public init(tier: BayTier, size: CGFloat = 46) {
        self.tier = tier
        self.size = size
    }

    public var body: some View {
        ZStack {
            // Sky backing inside miniature badge
            RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                .fill(tierBackgroundGradient)
                .frame(width: size, height: size)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                        .stroke(ArcadePalette.ink, lineWidth: max(1.6, size * 0.045))
                )

            Group {
                switch tier {
                case .streetCorner:
                    tier1TentBooth
                case .coveredStall:
                    tier2LocalGarage
                case .neonWashBay:
                    tier3NeonSpa
                case .flagshipStudio:
                    tier4LuxuryPalace
                }
            }
        }
        .frame(width: size, height: size)
    }

    private var tierBackgroundGradient: LinearGradient {
        switch tier {
        case .streetCorner:
            return LinearGradient(colors: [Color(hex: "#FFE7C2"), Color(hex: "#FFF7E8")], startPoint: .top, endPoint: .bottom)
        case .coveredStall:
            return LinearGradient(colors: [Color(hex: "#BAE6FD"), Color(hex: "#E0F2FE")], startPoint: .top, endPoint: .bottom)
        case .neonWashBay:
            return LinearGradient(colors: [Color(hex: "#1E1B4B"), Color(hex: "#312E81")], startPoint: .top, endPoint: .bottom)
        case .flagshipStudio:
            return LinearGradient(colors: [Color(hex: "#FEF3C7"), Color(hex: "#FDE68A")], startPoint: .top, endPoint: .bottom)
        }
    }

    // Lv.1: 露店の青空テント（オレンジ縞屋根＋バケツ）
    private var tier1TentBooth: some View {
        VStack(spacing: 0) {
            Spacer(minLength: size * 0.14)
            // Striped tarp awning
            HStack(spacing: 0) {
                ForEach(0..<5, id: \.self) { i in
                    Rectangle()
                        .fill(i % 2 == 0 ? Color(hex: "#FF6B35") : Color.white)
                }
            }
            .frame(width: size * 0.72, height: size * 0.22)
            .overlay(Rectangle().stroke(ArcadePalette.ink, lineWidth: 1.3))

            // Timber legs & blue bucket
            HStack(alignment: .bottom, spacing: size * 0.08) {
                Rectangle()
                    .fill(Color(hex: "#925428"))
                    .frame(width: size * 0.08, height: size * 0.34)
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color(hex: "#0EA5E9"))
                    .frame(width: size * 0.22, height: size * 0.18)
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(ArcadePalette.ink, lineWidth: 1.0))
                Rectangle()
                    .fill(Color(hex: "#925428"))
                    .frame(width: size * 0.08, height: size * 0.34)
            }
            // Asphalt ground
            Rectangle()
                .fill(Color(hex: "#64748B"))
                .frame(width: size * 0.84, height: size * 0.10)
        }
    }

    // Lv.2: 屋根付きガレージ店（レンガ壁＋自販機＋のぼり旗）
    private var tier2LocalGarage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: size * 0.10)
            // Corrugated teal roof & sign
            RoundedRectangle(cornerRadius: 3)
                .fill(Color(hex: "#0284C7"))
                .frame(width: size * 0.78, height: size * 0.18)
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(ArcadePalette.ink, lineWidth: 1.3))
                .overlay(
                    Rectangle()
                        .fill(Color(hex: "#F43F5E"))
                        .frame(width: size * 0.45, height: size * 0.06)
                )

            HStack(alignment: .bottom, spacing: size * 0.05) {
                // Brick garage door bay
                Rectangle()
                    .fill(Color(hex: "#B45309"))
                    .frame(width: size * 0.46, height: size * 0.40)
                    .overlay(
                        Rectangle()
                            .fill(Color(hex: "#E0F2FE"))
                            .frame(width: size * 0.30, height: size * 0.24)
                    )
                    .overlay(Rectangle().stroke(ArcadePalette.ink, lineWidth: 1.2))
                // Mini red vending machine
                Rectangle()
                    .fill(Color(hex: "#EF4444"))
                    .frame(width: size * 0.16, height: size * 0.32)
                    .overlay(Rectangle().fill(Color.white).frame(width: size * 0.10, height: size * 0.14).offset(y: -size * 0.04))
                    .overlay(Rectangle().stroke(ArcadePalette.ink, lineWidth: 1.0))
            }
            Rectangle()
                .fill(Color(hex: "#475569"))
                .frame(width: size * 0.84, height: size * 0.10)
        }
    }

    // Lv.3: 都市ネオン洗車工房（ツイン発光アーチ＋シアン/ピンクネオン）
    private var tier3NeonSpa: some View {
        VStack(spacing: 0) {
            Spacer(minLength: size * 0.10)
            // Glowing neon sign header
            Capsule()
                .fill(Color(hex: "#06B6D4"))
                .frame(width: size * 0.65, height: size * 0.10)
                .shadow(color: Color(hex: "#22D3EE"), radius: 3)

            // Dual Neon Wash Portal Arch
            ZStack {
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color(hex: "#1E293B"))
                    .frame(width: size * 0.76, height: size * 0.50)
                    .overlay(
                        RoundedRectangle(cornerRadius: 5)
                            .stroke(
                                LinearGradient(
                                    colors: [Color(hex: "#22D3EE"), Color(hex: "#F472B6")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                lineWidth: 2.4
                            )
                    )

                // Illuminated glass bay center
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(hex: "#38BDF8").opacity(0.45))
                    .frame(width: size * 0.48, height: size * 0.34)
            }
            Rectangle()
                .fill(Color(hex: "#0EA5E9"))
                .frame(width: size * 0.84, height: size * 0.08)
        }
    }

    // Lv.4: 東京ロイヤル殿堂パレス（王冠＋黄金柱パビリオン＋レッドカーペット）
    private var tier4LuxuryPalace: some View {
        VStack(spacing: 0) {
            Image(systemName: "crown.fill")
                .font(.system(size: size * 0.22, weight: .black))
                .foregroundColor(Color(hex: "#F59E0B"))
                .shadow(color: .white, radius: 1)

            // Grand golden pediment & crystal pillars
            ZStack {
                Rectangle()
                    .fill(Color.white)
                    .frame(width: size * 0.78, height: size * 0.44)
                    .overlay(Rectangle().stroke(Color(hex: "#D97706"), lineWidth: 2.0))

                HStack(spacing: size * 0.09) {
                    Rectangle().fill(Color(hex: "#FBBF24")).frame(width: size * 0.08, height: size * 0.40)
                    Rectangle().fill(Color(hex: "#7DD3FC")).frame(width: size * 0.30, height: size * 0.32)
                    Rectangle().fill(Color(hex: "#FBBF24")).frame(width: size * 0.08, height: size * 0.40)
                }
            }

            // Red carpet stairs + gold rim
            Rectangle()
                .fill(Color(hex: "#E11D48"))
                .frame(width: size * 0.42, height: size * 0.14)
                .overlay(Rectangle().stroke(Color(hex: "#FBBF24"), lineWidth: 1.4))
        }
    }
}

public extension BayTier {
    var shortBadgeTitle: String {
        switch self {
        case .streetCorner: return "青空露店"
        case .coveredStall: return "町のガレージ"
        case .neonWashBay: return "ネオン工房"
        case .flagshipStudio: return "東京パレス"
        }
    }

    var badgeTint: Color {
        switch self {
        case .streetCorner: return Color(hex: "#FB923C")
        case .coveredStall: return Color(hex: "#38BDF8")
        case .neonWashBay: return Color(hex: "#A855F7")
        case .flagshipStudio: return Color(hex: "#FACC15")
        }
    }
}

/// Top HUD pill showing a live miniature storefront building + shop tier title instead of a plain number.
public struct StorefrontHeaderPill: View {
    public let tier: BayTier

    public init(tier: BayTier) {
        self.tier = tier
    }

    public var body: some View {
        HStack(spacing: 6) {
            StorefrontIllustrationView(tier: tier, size: 28)

            VStack(alignment: .leading, spacing: 0) {
                Text(tier.shortBadgeTitle)
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundColor(ArcadePalette.ink)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                HStack(spacing: 1.5) {
                    ForEach(1...BayTier.maxLevel, id: \.self) { idx in
                        Image(systemName: idx <= tier.rawValue ? "crown.fill" : "circle.fill")
                            .font(.system(size: idx <= tier.rawValue ? 8 : 5))
                            .foregroundColor(idx <= tier.rawValue ? Color(hex: "#D97706") : ArcadePalette.ink.opacity(0.25))
                    }
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.leading, 4)
        .padding(.trailing, 9)
        .padding(.vertical, 3)
        .background(
            ZStack {
                Capsule()
                    .fill(ArcadePalette.ink)
                    .offset(y: 3)
                Capsule()
                    .fill(ArcadePalette.creamCard)
                    .overlay(Capsule().stroke(ArcadePalette.ink, lineWidth: 2.2))
            }
        )
    }
}

/// Visual 4-tier Shop Evolution Row for GarageShopSheet (shows humble tent -> luxury palace progression!).
public struct ShopEvolutionRoadmapView: View {
    public let currentTier: BayTier

    public init(currentTier: BayTier) {
        self.currentTier = currentTier
    }

    public var body: some View {
        HStack(spacing: 6) {
            ForEach(BayTier.allCases) { tier in
                let unlocked = tier.rawValue <= currentTier.rawValue
                let isCurrent = tier == currentTier

                VStack(spacing: 4) {
                    ZStack(alignment: .topTrailing) {
                        StorefrontIllustrationView(tier: tier, size: 54)
                            .saturation(unlocked ? 1.0 : 0.25)
                            .opacity(unlocked ? 1.0 : 0.55)
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(isCurrent ? ArcadePalette.gold : Color.clear, lineWidth: 3)
                            )

                        if isCurrent {
                            Text("営業中")
                                .font(.system(size: 8, weight: .black, design: .rounded))
                                .foregroundColor(ArcadePalette.ink)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(ArcadePalette.gold).overlay(Capsule().stroke(ArcadePalette.ink, lineWidth: 1.2)))
                                .offset(x: 4, y: -5)
                        } else if !unlocked {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .padding(4)
                                .background(Circle().fill(ArcadePalette.ink))
                                .offset(x: 3, y: -4)
                        }
                    }

                    Text(tier.shortBadgeTitle)
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .foregroundColor(isCurrent ? ArcadePalette.ink : ArcadePalette.ink.opacity(0.65))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}
