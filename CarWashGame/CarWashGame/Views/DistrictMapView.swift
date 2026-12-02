import SwiftUI

/// 街の絵地図。店のある街へ移ったり、次の街に出店したりする。
struct DistrictMapView: View {
    @ObservedObject var vm: GameViewModel
    @State private var pulse = false

    private let spots: [(tier: BayTier, x: CGFloat, y: CGFloat)] = [
        (.streetCorner, 0.28, 0.80), (.coveredStall, 0.70, 0.60), (.neonWashBay, 0.30, 0.39), (.flagshipStudio, 0.68, 0.19),
    ]

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack(alignment: .topLeading) {
                Canvas { ctx, s in draw(ctx, s) }
                    .ignoresSafeArea()
                ForEach(spots, id: \.tier) { spot in
                    place(spot.tier)
                        .position(x: size.width * spot.x, y: size.height * spot.y)
                }
                HStack {
                    Text("街の地図").font(.system(size: 24, weight: .black, design: .serif)).foregroundColor(Wood.deep)
                    Spacer()
                    Button { vm.showMap = false } label: {
                        Image(systemName: "xmark").font(.system(size: 20, weight: .black)).foregroundColor(Wood.deep).frame(width: 44, height: 44)
                    }
                    .buttonStyle(TouchableStyle())
                    .accessibilityLabel("地図を閉じる")
                }
                .padding(.horizontal, 18)
                if !vm.canManageShop {
                    Text("移動と出店は閉店してから")
                        .font(.system(size: 15, weight: .black, design: .serif))
                        .foregroundColor(Color(hex: "#8E1F2B"))
                        .frame(maxWidth: .infinity)
                        .position(x: size.width / 2, y: size.height * 0.965)
                }
            }
        }
        .background(Color(hex: "#F3E3BE").ignoresSafeArea())
    }

    private func place(_ tier: BayTier) -> some View {
        let owned = tier.rawValue <= vm.saveData.bayLevel
        let here = tier == vm.currentBayTier
        let next = tier.rawValue == vm.saveData.bayLevel + 1
        let d = District.of(tier)
        return VStack(spacing: 4) {
            Button { vm.travel(to: tier) } label: {
                StorefrontIllustrationView(tier: tier, size: 92)
                    .saturation(owned ? 1 : 0)
                    .opacity(owned ? 1 : 0.5)
                    .shadow(color: here ? Color(hex: "#FF8A00") : .black.opacity(0.3), radius: here ? 10 : 4, y: 2)
                    .overlay {
                        // 行ける店は光る輪で誘う
                        if owned && !here && vm.canManageShop {
                            RoundedRectangle(cornerRadius: 26)
                                .stroke(Color(hex: "#FF8A00"), lineWidth: 4)
                                .scaleEffect(pulse ? 1.16 : 1.02)
                                .opacity(pulse ? 0.15 : 0.95)
                                .onAppear { withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) { pulse = true } }
                        }
                    }
                    .overlay(alignment: .top) {
                        if here { Text("📍").font(.system(size: 34)).offset(y: -30) }
                    }
            }
            .buttonStyle(TouchableStyle())
            .disabled(!owned || (!vm.canManageShop && !here))
            VStack(spacing: 1) {
                Text(d.name).font(.system(size: 16, weight: .black, design: .serif))
                if owned {
                    Text("限定 \(VehicleCatalog.allVehicles.first { $0.exclusiveShop == tier.rawValue }?.name ?? "")")
                        .font(.system(size: 11, weight: .bold, design: .serif))
                    Text("洗車 最大\(ShopItem.washBay.maxLevel(shop: tier.rawValue) + 1)台・待ち 最大\(ShopItem.parking.maxLevel(shop: tier.rawValue))台")
                        .font(.system(size: 11, weight: .bold, design: .serif))
                    HStack(spacing: 4) {
                        Text("人気 \(ShopRules.popularity(vm.saveData, shop: tier.rawValue))").font(.system(size: 13, weight: .black, design: .rounded)).monospacedDigit()
                        StarRow(count: ShopRules.popularityStars(ShopRules.popularity(vm.saveData, shop: tier.rawValue)), size: 11)
                    }
                    if here {
                        Text("いまここ").font(.system(size: 13, weight: .black, design: .serif)).foregroundColor(Color(hex: "#B3262B"))
                    } else {
                        Button { vm.travel(to: tier) } label: { WoodTag(text: vm.canManageShop ? "ここへ行く ▶︎" : "閉店後に移動") }
                            .buttonStyle(TouchableStyle())
                            .disabled(!vm.canManageShop)
                            .opacity(vm.canManageShop ? 1 : 0.6)
                    }
                } else if next {
                    conditions
                } else {
                    Text(d.tagline).font(.system(size: 11, weight: .bold, design: .serif)).multilineTextAlignment(.center)
                }
            }
            .foregroundColor(Wood.deep)
            .frame(width: 176)
        }
    }

    /// 出店条件の立て札
    @ViewBuilder private var conditions: some View {
        if let top = BayTier(rawValue: vm.saveData.bayLevel), let r = top.upgradeRequirement {
            let atTop = vm.saveData.currentShop == vm.saveData.bayLevel
            let ready = vm.canManageShop && atTop && vm.unmetBayConditions().isEmpty
            VStack(spacing: 1) {
                row("洗った車", vm.saveData.totalWashedCars, r.cars)
                row("人気", vm.popularity, r.popularity)
                row("図鑑", vm.saveData.collectedColorCount, r.colors)
            }
            .padding(.horizontal, 8)
            Button { vm.openNewShop() } label: {
                WoodTag(text: ready ? "ここに出店する" : "出店費用", sub: "¥\(CoinCounterPill.formatYen(r.cost))")
            }
            .buttonStyle(TouchableStyle())
            .disabled(!ready)
            .opacity(ready ? 1 : 0.65)
            if !atTop {
                Text("条件の人気は\(District.of(top).name)店で数えます").font(.system(size: 10, weight: .bold, design: .serif))
            }
        }
    }

    private func row(_ title: String, _ now: Int, _ need: Int) -> some View {
        HStack {
            Text(now >= need ? "◎" : "・")
            Text(title)
            Spacer()
            Text("\(min(now, need))/\(need)").monospacedDigit()
        }
        .font(.system(size: 12, weight: .black, design: .serif))
        .foregroundColor(now >= need ? Color(hex: "#2E7D32") : Wood.deep)
    }

    private func draw(_ ctx: GraphicsContext, _ s: CGSize) {
        // 海・山・田畑の塗り
        var sea = Path()
        sea.move(to: .zero)
        sea.addLine(to: CGPoint(x: s.width, y: 0))
        sea.addLine(to: CGPoint(x: s.width, y: s.height * 0.10))
        sea.addCurve(to: CGPoint(x: 0, y: s.height * 0.17), control1: CGPoint(x: s.width * 0.6, y: s.height * 0.05), control2: CGPoint(x: s.width * 0.4, y: s.height * 0.2))
        sea.closeSubpath()
        ctx.fill(sea, with: .color(Color(hex: "#A9D3DE")))
        for i in 0..<5 {
            let x = s.width * (0.04 + CGFloat(i) * 0.08), y = s.height * (0.62 - CGFloat(i % 2) * 0.02)
            var m = Path()
            m.move(to: CGPoint(x: x - 34, y: y + 30))
            m.addLine(to: CGPoint(x: x, y: y - 26))
            m.addLine(to: CGPoint(x: x + 34, y: y + 30))
            m.closeSubpath()
            ctx.fill(m, with: .color(Color(hex: i % 2 == 0 ? "#9DB48A" : "#88A47C")))
        }
        ctx.fill(Path(ellipseIn: CGRect(x: s.width * 0.02, y: s.height * 0.30, width: s.width * 0.56, height: s.height * 0.16)), with: .color(Color(hex: "#C7B3D6").opacity(0.55)))
        ctx.fill(Path(ellipseIn: CGRect(x: s.width * 0.42, y: s.height * 0.11, width: s.width * 0.56, height: s.height * 0.15)), with: .color(Color(hex: "#F5CFA0").opacity(0.6)))
        ctx.fill(Path(ellipseIn: CGRect(x: s.width * 0.02, y: s.height * 0.72, width: s.width * 0.54, height: s.height * 0.16)), with: .color(Color(hex: "#E8BE9A").opacity(0.6)))
        // 道
        var road = Path()
        road.move(to: CGPoint(x: s.width * 0.1, y: s.height * 1.02))
        let pts = spots.map { CGPoint(x: s.width * $0.x, y: s.height * $0.y) }
        road.addQuadCurve(to: pts[0], control: CGPoint(x: s.width * 0.1, y: s.height * 0.88))
        for i in 1..<pts.count {
            let a = pts[i - 1], b = pts[i]
            road.addCurve(to: b, control1: CGPoint(x: b.x, y: a.y), control2: CGPoint(x: a.x, y: b.y))
        }
        ctx.stroke(road, with: .color(Color(hex: "#8C8073")), style: StrokeStyle(lineWidth: 22, lineCap: .round))
        ctx.stroke(road, with: .color(Color(hex: "#FFF6DF")), style: StrokeStyle(lineWidth: 2.5, dash: [12, 10]))
    }
}
