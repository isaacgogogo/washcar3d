import SwiftUI

/// 店頭画面。操作は3D空間の物（札・人・掲示板・事務所・車）に触れて行う。
public struct StreetHUDView: View {
    @ObservedObject public var vm: GameViewModel

    public init(vm: GameViewModel) { self.vm = vm }

    public var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .top) {
                popularity
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            if let n = vm.notice {
                Text(n.text)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(n.positive ? Wood.deep : .white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 6).fill(n.positive ? Color(hex: "#FFF6DC") : Color(hex: "#8E1F2B")))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Wood.dark, lineWidth: 1.5))
                    .padding(.horizontal, 20)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            Spacer()
            hint
                .padding(.bottom, 22)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: vm.notice)
    }

    private var popularity: some View {
        HStack(spacing: 7) {
            Text("人気 \(vm.popularity)")
                .font(.system(size: 15, weight: .black, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            StarRow(count: ShopRules.popularityStars(vm.popularity), size: 12)
            if vm.saveData.flyerRemaining > 0 {
                Text("チラシ \(Int(vm.saveData.flyerRemaining))秒")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Color(hex: "#FFD98A"))
            } else if vm.saveData.shop.flyerReady {
                Text("チラシ準備OK")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(Color(hex: "#FFD98A"))
            }
        }
        .foregroundColor(.white)
        .shadow(color: .black.opacity(0.65), radius: 2, y: 1)
    }

    private var hint: some View {
        let text: String
        if vm.isClosed {
            text = "閉店中。入口の札を裏返すと開店"
        } else if !vm.saveData.queue.isEmpty || !vm.bays.isEmpty {
            text = vm.isClosing ? "受付終了。残りの車を仕上げよう" : "車に触れて洗車・案内。横になぞると端まで見える"
        } else {
            text = vm.incomingCount > 0 ? "お客さまが来ます" : "お客さま待ち…スタッフに呼び込んでもらおう"
        }
        return Text(text)
            .font(.system(size: 13, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
    }
}

/// 3Dの物に追従する木札と吹き出し
struct StreetLabelsLayer: View {
    @ObservedObject var vm: GameViewModel

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(tags, id: \.prop) { tag in
                    if let p = vm.sceneController.screenPoint(vm.sceneController.street.anchor(of: tag.prop)) {
                        Button { vm.touch(tag.prop) } label: { WoodTag(text: tag.text, sub: tag.sub) }
                            .buttonStyle(TouchableStyle())
                            .opacity(tag.dim ? 0.6 : 1)
                            .position(x: p.x, y: p.y + CGFloat(sin(t * 2 + p.x)) * 2)
                    }
                }
                ForEach(vm.saveData.queue) { c in
                    if let a = vm.sceneController.street.anchor(of: c.id), let p = vm.sceneController.screenPoint(a) {
                        Button { vm.guide(c.id) } label: { CustomerBubble(vm: vm, customer: c, progress: nil) }
                            .buttonStyle(TouchableStyle())
                            .position(x: p.x, y: p.y - 34 - lift(vm.sceneController.street.spot(of: c.id)))
                    }
                }
                ForEach(vm.bays.keys.sorted(), id: \.self) { bay in
                    if let w = vm.bays[bay], let p = vm.sceneController.screenPoint(SIMD3(ParkingSpot.bay(bay).x, 2.5, 0)) {
                        Button { vm.touchBay(bay) } label: { CustomerBubble(vm: vm, customer: w.customer, progress: w) }
                            .buttonStyle(TouchableStyle())
                            .position(x: p.x, y: p.y - (bay == 0 ? 112 : 62))
                    }
                }
            }
        }
    }

    /// 隣り合う吹き出しが重ならないよう段違いにする
    private func lift(_ spot: ParkingSpot?) -> CGFloat {
        guard case .slot(let i)? = spot else { return 0 }
        return i % 2 == 0 ? 0 : -8
    }

    private struct Tag { let prop: StreetScene.Prop; let text: String; var sub: String?; var dim = false }

    private var tags: [Tag] {
        var out = [Tag(prop: .openSign, text: vm.isClosed ? "開店する" : (vm.isOpen ? "閉店する" : "すぐ閉める"))]
        if vm.isOpen {
            out.append(Tag(prop: .staff, text: "呼び込み", sub: vm.callInCooldown > 0 ? "あと\(Int(vm.callInCooldown))秒" : nil, dim: vm.callInCooldown > 0))
        }
        out.append(Tag(prop: .office, text: "店づくり", sub: vm.canManageShop ? nil : "閉店後", dim: !vm.canManageShop))
        out.append(Tag(prop: .album, text: "図鑑"))
        return out
    }
}

/// 待っている車の上に出る吹き出し
struct CustomerBubble: View {
    @ObservedObject var vm: GameViewModel
    let customer: Customer
    /// 洗車スペースにいる場合の進み具合
    let progress: BayWash?

    var body: some View {
        let washing = progress?.started == true
        let stages = customer.course.stages
        let step = progress.flatMap { w in stages.firstIndex(of: w.stage) } ?? 0
        let r = washing ? Double(step) / Double(max(1, stages.count)) : customer.patienceRatio
        let isNew = !vm.saveData.hasColor(customer.colorID, vehicle: customer.vehicleID)
        let rare = customer.color.rarity > .common
        HStack(spacing: 6) {
            ZStack {
                Circle().stroke(Color.black.opacity(0.12), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: CGFloat(r))
                    .stroke(washing ? ArcadePalette.cyanDeep : r > 0.5 ? ArcadePalette.mintDeep : (r > 0.25 ? ArcadePalette.goldDeep : ArcadePalette.coralPink),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(!washing && r < 0.2 ? "😡" : customer.vehicle.customerEmoji).font(.system(size: 18))
            }
            .frame(width: 34, height: 34)
            .overlay(Text(customer.resting ? "☕️" : customer.temperament.emoji).font(.system(size: 13)).offset(x: 5, y: 5), alignment: .bottomTrailing)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 3) {
                    Text(customer.course.name).font(.system(size: 12, weight: .black, design: .rounded))
                    if isNew {
                        Text("新色").font(.system(size: 9, weight: .black)).foregroundColor(.white)
                            .padding(.horizontal, 3).background(Capsule().fill(rare ? ArcadePalette.goldDeep : ArcadePalette.coralPink))
                    }
                }
                Text("¥\(CoinCounterPill.formatYen(customer.estimatedPay))")
                    .font(.system(size: 13, weight: .black, design: .rounded)).foregroundColor(ArcadePalette.mintDeep)
                Text(washing ? "洗車中 \(step + 1)/\(stages.count)"
                     : (customer.resting ? "休憩室で待機" : (progress != nil ? "洗車待ち・\(customer.temperament.label)" : "\(customer.temperament.label)・\(customer.dirt.label)"))).font(.system(size: 9, weight: .bold, design: .rounded))
            }
            .fixedSize()
        }
        .foregroundColor(ArcadePalette.ink)
        .padding(.horizontal, 9)
        .padding(.top, 6)
        .padding(.bottom, 15)
        .background(
            SpeechBubble().fill(Color.white)
                .overlay(SpeechBubble().stroke(rare ? ArcadePalette.goldDeep : Color.black.opacity(0.15), lineWidth: rare ? 2.5 : 1))
                .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
        )
        .accessibilityLabel("\(customer.vehicle.name) \(customer.course.name)コース 待てる時間\(Int(r * 100))パーセント")
    }
}

struct StarRow: View {
    let count: Int
    var size: CGFloat = 14

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...5, id: \.self) { i in
                Image(systemName: i <= count ? "star.fill" : "star")
                    .font(.system(size: size, weight: .bold))
                    .foregroundColor(i <= count ? ArcadePalette.gold : Color.gray.opacity(0.5))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("星\(count)")
    }
}
