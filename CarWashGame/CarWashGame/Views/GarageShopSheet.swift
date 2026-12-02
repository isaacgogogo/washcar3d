import SwiftUI

/// 事務所の商品棚。品物に触れると店員が説明し、もう一度触れると買う。
public struct GarageShopSheet: View {
    @ObservedObject public var vm: GameViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var picked: Goods?

    private enum Goods: Hashable {
        case item(ShopItem), tool(WashToolType), flyer, care
    }

    public init(vm: GameViewModel) { self.vm = vm }

    public var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "#F1DFC0"), Color(hex: "#D9BC8E")], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Text("\(vm.district.name)店 事務所").font(.system(size: 19, weight: .black, design: .serif)).foregroundColor(Wood.deep).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer()
                    CoinCounterPill(coins: vm.saveData.coinsYen)
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 19, weight: .black)).foregroundColor(Wood.deep).frame(width: 38, height: 38)
                    }
                    .buttonStyle(TouchableStyle())
                    .accessibilityLabel("閉じる")
                }
                .padding(.leading, 18)
                .padding(.trailing, 8)
                .padding(.vertical, 12)

                ScrollView {
                    VStack(spacing: 20) {
                        shelf("看板・宣伝（この店だけ）", [.flyer] + items(.advert))
                        shelf("場所・お客さま設備（この店だけ）", items(.comfort))
                        shelf("縁起物・作業（この店だけ）", items(.work))
                        shelf("洗車道具（どの店でも使える）", WashToolType.allCases.map { .tool($0) } + [.care])
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 16)
                }
                clerk
            }
        }
    }

    private func items(_ c: ShopItemCategory) -> [Goods] { ShopItem.allCases.filter { $0.category == c }.map { .item($0) } }

    private func shelf(_ title: String, _ goods: [Goods]) -> some View {
        let rows = stride(from: 0, to: goods.count, by: 3).map { Array(goods[$0..<min($0 + 3, goods.count)]) }
        return VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 14, weight: .black, design: .serif))
                .foregroundColor(Wood.deep)
                .padding(.bottom, 2)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(row, id: \.self) { piece($0) }
                        ForEach(row.count..<3, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                    }
                    ShelfBoard()
                    HStack(spacing: 0) {
                        ForEach(row, id: \.self) { tag($0).frame(maxWidth: .infinity) }
                        ForEach(row.count..<3, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                    }
                    .padding(.top, -8)
                }
                .padding(.top, 10)
            }
        }
    }

    private func piece(_ g: Goods) -> some View {
        let locked = lockReason(g) != nil
        let selected = picked == g
        return Button { touch(g) } label: {
            VStack(spacing: 3) {
                picture(g)
                    .frame(height: selected ? 100 : 86)
                    .saturation(locked ? 0.1 : 1)
                    .opacity(locked ? 0.5 : 1)
                    .offset(y: selected ? -5 : 0)
                    .shadow(color: selected ? Color(hex: "#FFC400") : .black.opacity(0.25), radius: selected ? 9 : 3, y: 2)
                if case .tool(let t) = g {
                    ConditionBar(condition: vm.saveData.condition(for: t)).frame(width: 64)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 2)
        }
        .buttonStyle(TouchableStyle())
        .accessibilityLabel(name(g))
        .animation(.spring(response: 0.28, dampingFraction: 0.6), value: selected)
    }

    @ViewBuilder private func picture(_ g: Goods) -> some View {
        switch g {
        case .item(let i):
            let next = i == .lounge ? min(i.maxLevel(shop: shop), vm.saveData.itemLevel(i) + 1) : 1
            StudioImage(studio: vm.studio, key: "\(i.rawValue)\(next)") { $0.item(i, level: next) }
        case .tool(let t): StudioImage(studio: vm.studio, key: t.rawValue) { $0.tool(stage(t)) }
        case .flyer: Text("📰").font(.system(size: 60))
        case .care: Text("🧰").font(.system(size: 60))
        }
    }

    private func stage(_ t: WashToolType) -> WashStage {
        switch t {
        case .nozzle: return .powerRinse
        case .foamCannon: return .snowFoam
        case .scrubMitt: return .handScrub
        case .dryingTowel: return .drySqueegee
        case .waxPolisher: return .waxPolish
        }
    }

    @ViewBuilder private func tag(_ g: Goods) -> some View {
        if let reason = lockReason(g) {
            PriceTag(text: reason, color: Color(hex: "#D9D2C4"))
        } else if let p = price(g) {
            PriceTag(text: "¥\(CoinCounterPill.formatYen(p))", color: vm.saveData.coinsYen >= p ? Color(hex: "#FFF8E4") : Color(hex: "#F2C6BE"))
        }
    }

    // MARK: 店員の説明

    private var clerk: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("🧑‍🔧").font(.system(size: 46))
            VStack(alignment: .leading, spacing: 3) {
                if vm.insufficientCoinsBanner {
                    Text("お金が足りないみたい…").font(.system(size: 15, weight: .black, design: .rounded)).foregroundColor(ArcadePalette.coralDeep)
                } else if let g = picked {
                    Text(name(g)).font(.system(size: 16, weight: .black, design: .rounded))
                    Text(detail(g)).font(.system(size: 13, weight: .bold, design: .rounded)).fixedSize(horizontal: false, vertical: true)
                    if lockReason(g) == nil, price(g) != nil {
                        Text("もう一度触れると買います").font(.system(size: 12, weight: .black, design: .rounded)).foregroundColor(ArcadePalette.coralDeep)
                    }
                } else {
                    Text("いらっしゃい、店長。品物に触れてみて！").font(.system(size: 15, weight: .black, design: .rounded))
                }
            }
            .foregroundColor(Wood.deep)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 92)
        .background(Color(hex: "#FFFBEF").shadow(color: .black.opacity(0.25), radius: 5, y: -2).ignoresSafeArea(edges: .bottom))
    }

    private func touch(_ g: Goods) {
        guard picked == g else {
            vm.soundEngine.playTapHaptic()
            picked = g
            return
        }
        guard lockReason(g) == nil else { return }
        switch g {
        case .item(let i): vm.buyItem(i)
        case .tool(let t): vm.upgradeTool(t)
        case .flyer: vm.buyFlyers()
        case .care: vm.maintainAllTools()
        }
    }

    private func name(_ g: Goods) -> String {
        switch g {
        case .item(let i): return itemName(i)
        case .tool(let t): return "\(vm.t(t.nameKey)) Lv.\(vm.saveData.level(for: t))"
        case .flyer: return "チラシの束"
        case .care: return "まとめて手入れ"
        }
    }

    private var shop: Int { vm.saveData.currentShop }

    private func itemName(_ i: ShopItem) -> String {
        let lv = vm.saveData.itemLevel(i), top = i.maxLevel(shop: shop)
        switch i {
        case .washBay: return "\(i.name)（いま\(lv + 1)台／この店は最大\(top + 1)台）"
        case .parking: return "\(i.name)（いま\(lv)台／この店は最大\(top)台）"
        default: return top > 1 ? "\(i.name) \(lv)/\(top)" : i.name
        }
    }

    private func detail(_ g: Goods) -> String {
        switch g {
        case .item(let i): return i.effectText
        case .tool(let t): return "\(vm.t(t.descKey))（状態\(Int((vm.saveData.condition(for: t) * 100).rounded()))%）"
        case .flyer: return vm.saveData.shop.flyerReady ? "準備OK。次の開店から\(Int(ShopRules.flyerSeconds))秒間、来店2倍" : "開店した瞬間から\(Int(ShopRules.flyerSeconds))秒間、来店ペース2倍"
        case .care: return "全部の道具を新品同様に。\(Int(ShopRules.wornThreshold * 100))%を切ると洗う力が落ちる"
        }
    }

    private func price(_ g: Goods) -> Int? {
        switch g {
        case .item(let i): return vm.saveData.itemLevel(i) < i.maxLevel(shop: shop) ? i.cost(level: vm.saveData.itemLevel(i), shop: shop) : nil
        case .tool(let t): return WashToolType.upgradeCost(currentLevel: vm.saveData.level(for: t))
        case .flyer: return ShopRules.flyerCost
        case .care: return vm.totalMaintenanceCost
        }
    }

    private func lockReason(_ g: Goods) -> String? {
        switch g {
        case .item(let i):
            if vm.saveData.itemLevel(i) >= i.maxLevel(shop: shop) { return i == .washBay || i == .parking ? "満杯" : (i.maxLevel(shop: shop) > 1 ? "最高" : "設置済み") }
            return i.requiredBay > vm.saveData.currentShop ? "\(BayTier(rawValue: i.requiredBay)?.shortBadgeTitle ?? "")から" : nil
        case .tool(let t):
            if vm.saveData.level(for: t) >= WashToolType.maxLevel { return "最高" }
            return vm.toolUpgradeBlockedBy(t).map { "\($0.shortBadgeTitle)から" }
        case .flyer:
            if vm.saveData.shop.flyerReady { return "準備OK" }
            return vm.saveData.flyerRemaining > 0 ? "まだ効果中" : nil
        case .care: return vm.totalMaintenanceCost == 0 ? "良好" : nil
        }
    }
}
