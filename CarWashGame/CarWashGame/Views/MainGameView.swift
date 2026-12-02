import SwiftUI
import SceneKit
import UIKit

public struct MainGameView: View {
    @StateObject private var vm = GameViewModel()
    @Environment(\.scenePhase) private var scenePhase

    public init() {}

    public var body: some View {
        ZStack {
            WashSceneContainerView(vm: vm)
                .ignoresSafeArea()

            if vm.screenState == .street && !vm.showMap {
                StreetLabelsLayer(vm: vm).ignoresSafeArea()
            }

            FloatingPopupsLayer(popups: vm.floatingPopups)

            VStack(spacing: 0) {
                if vm.screenState != .showroom {
                    topHeader
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                }
                switch vm.screenState {
                case .title: titleOverlay
                case .street: StreetHUDView(vm: vm)
                case .washing: washingHUD
                case .showroom: showroomHUD
                case .stageClear: EmptyView()
                }
                Spacer(minLength: 0)
            }

            if vm.showMap {
                DistrictMapView(vm: vm).transition(.opacity)
            }

            if vm.screenState == .stageClear, let receipt = vm.receipt {
                StageClearOverlay(vm: vm, receipt: receipt)
            }
        }
        .sheet(isPresented: $vm.showShopSheet) {
            GarageShopSheet(vm: vm).presentationDetents([.large])
        }
        .sheet(isPresented: $vm.showAlbumSheet) {
            VehicleAlbumView(vm: vm).presentationDetents([.large])
        }
        .preferredColorScheme(vm.district.isNight && !vm.showShopSheet && !vm.showAlbumSheet && !vm.showMap ? .dark : .light)
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: vm.enterForeground()
            case .inactive: vm.sceneController.cancelTouch()
            case .background: vm.enterBackground()
            @unknown default: break
            }
        }
    }

    // MARK: - ヘッダー

    private var topHeader: some View {
        HStack(spacing: 8) {
            CoinCounterPill(coins: vm.saveData.coinsYen)
            if vm.screenState == .street || vm.screenState == .title {
                // 矢印型の道しるべ。触れると街の地図
                Button { if vm.screenState == .street { vm.openMap() } } label: {
                    MapSignpost(district: vm.district.name, shop: vm.currentBayTier.shortBadgeTitle, inviting: vm.screenState == .street)
                }
                .buttonStyle(TouchableStyle())
                .accessibilityLabel("街の地図をひらく")
            }
            Spacer(minLength: 2)
            if vm.screenState == .washing {
                iconButton("figure.walk.departure", "店頭にもどる") { vm.returnToStreet() }
            }
            iconButton(vm.saveData.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill", "音") { vm.toggleSound() }
        }
    }

    private func iconButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .bold))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
                .frame(width: 40, height: 40)
        }
        .buttonStyle(TouchableStyle())
        .accessibilityLabel(label)
    }

    // MARK: - タイトル（画面のどこでも触れれば入店）

    private var titleOverlay: some View {
        VStack(spacing: 8) {
            Text(vm.t(.gameTitle))
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: ArcadePalette.ink, radius: 0, x: -2, y: -2)
                .shadow(color: ArcadePalette.ink, radius: 0, x: 2, y: -2)
                .shadow(color: ArcadePalette.ink, radius: 0, x: -2, y: 2)
                .shadow(color: ArcadePalette.ink, radius: 0, x: 2, y: 3)
                .padding(.top, 30)
            Text(vm.t(.gameSubtitle))
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
            Spacer()
            TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { tl in
                Text("画面に触れてお店へ")
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.8), radius: 3, y: 2)
                    .opacity(0.6 + 0.4 * sin(tl.date.timeIntervalSinceReferenceDate * 3))
            }
            .padding(.bottom, 70)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { vm.enterStreet() }
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - 洗車

    private var washingHUD: some View {
        VStack(spacing: 8) {
            CustomerBannerView(vm: vm)
                .frame(maxWidth: 600)
                .padding(.horizontal, 14)
                .padding(.top, 8)

            if let banner = vm.stageBannerText {
                Text(banner)
                    .font(.system(size: 22, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: ArcadePalette.ink, radius: 0, x: 1.5, y: 1.5)
                    .shadow(color: ArcadePalette.ink, radius: 4)
                    .transition(.scale.combined(with: .opacity))
            }
            Spacer()
            if vm.bays.count > 1 { otherBays }
            HStack(alignment: .bottom) {
                CarCompass(vm: vm)
                Spacer()
                if vm.canSkipCurrentStage { serviceBell }
                Button { vm.triggerDirtRadar() } label: {
                    VStack(spacing: 2) {
                        Text("🔦").font(.system(size: 42)).rotationEffect(.degrees(-35))
                        Text("汚れを照らす").font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundColor(.white).shadow(color: .black, radius: 2)
                    }
                }
                .buttonStyle(TouchableStyle())
            }
            .padding(.horizontal, 16)

            ToolDockView(vm: vm)
                .padding(.bottom, 6)
        }
    }

    /// ほかの洗車スペースの車。触れるとそちらへ移る
    private var otherBays: some View {
        HStack(spacing: 14) {
            Spacer()
            ForEach(vm.bays.keys.sorted().filter { $0 != vm.activeBay }, id: \.self) { bay in
                if let w = vm.bays[bay] {
                    Button { vm.enterBay(bay) } label: {
                        VStack(spacing: 0) {
                            StudioImage(studio: vm.studio, key: "\(w.customer.vehicleID)\(w.customer.colorID)") {
                                $0.car(w.customer.vehicle, color: w.customer.color, silhouette: false)
                            }
                            .frame(width: 66, height: 46)
                            Text("\(bay + 1)番").font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundColor(.white).shadow(color: .black, radius: 2)
                        }
                    }
                    .buttonStyle(TouchableStyle())
                }
            }
        }
        .padding(.horizontal, 16)
    }

    /// 卓上ベル。鳴らすとその工程を切り上げる
    private var serviceBell: some View {
        let last = vm.currentStage == vm.stages.last
        return Button { vm.advanceStageManually() } label: {
            VStack(spacing: 2) {
                Text("🛎️").font(.system(size: 46))
                Text(last ? "ここで納車" : "ここで切り上げ").font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white).shadow(color: .black, radius: 2)
            }
        }
        .buttonStyle(TouchableStyle())
        .transition(.scale.combined(with: .opacity))
        .padding(.trailing, 10)
    }

    // MARK: - 図鑑の3D表示

    private var showroomHUD: some View {
        VStack {
            if let v = vm.showroomVehicle, let c = vm.showroomColor {
                VStack(spacing: 4) {
                    Text(v.name).font(.system(size: 18, weight: .black, design: .rounded))
                    HStack(spacing: 6) {
                        Circle().fill(Color(hex: c.chipHex)).frame(width: 16, height: 16).overlay(Circle().stroke(ArcadePalette.ink, lineWidth: 1.5))
                        Text("\(c.name)・\(c.rarity.label)").font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                }
                .foregroundColor(ArcadePalette.ink)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .arcadeCard()
                .padding(.top, 14)
            }
            Spacer()
            Button { vm.closeShowroom() } label: { WoodTag(text: "店先にもどる") }
                .buttonStyle(TouchableStyle())
                .scaleEffect(1.25)
                .padding(.bottom, 36)
        }
    }
}

// MARK: - SceneKit ブリッジ

public struct WashSceneContainerView: UIViewRepresentable {
    public let vm: GameViewModel

    public func makeUIView(context: Context) -> WashTouchView {
        let view = WashTouchView(frame: .zero)
        view.backgroundColor = UIColor(red: 0.5, green: 0.78, blue: 0.96, alpha: 1.0)
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.isMultipleTouchEnabled = true
        view.controller = vm.sceneController
        DispatchQueue.main.async { vm.attachSceneView(view) }
        return view
    }

    public func updateUIView(_ uiView: WashTouchView, context: Context) {}
}

/// 「地図」と書かれた矢印型の道しるべ
private struct MapSignpost: View {
    let district: String
    let shop: String
    let inviting: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 7) {
                if inviting {
                    VStack(spacing: -2) {
                        Text("🗺️").font(.system(size: 24))
                        Text("地図").font(.system(size: 11, weight: .black, design: .rounded))
                    }
                    .foregroundColor(Wood.deep)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(district).font(.system(size: 15, weight: .black, design: .rounded))
                    Text(inviting ? "ほかの街へ" : shop).font(.system(size: 11, weight: .bold, design: .rounded))
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundColor(Wood.deep)
                if inviting {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .black))
                        .foregroundColor(Color(hex: "#B3262B"))
                        .offset(x: CGFloat(sin(t * 4)) * 2.5)
                }
            }
            .padding(.leading, 10)
            .padding(.trailing, 20)
            .padding(.vertical, 6)
            .background(
                ArrowBoard().fill(Color(hex: "#FFD667"))
                    .overlay(ArrowBoard().stroke(Wood.dark, lineWidth: 2.5))
                    .shadow(color: inviting ? Color(hex: "#FFF3B0").opacity(0.45 + 0.45 * sin(t * 3)) : .black.opacity(0.3), radius: inviting ? 8 : 2)
                    .shadow(color: .black.opacity(0.4), radius: 2, y: 2)
            )
        }
    }

    private struct ArrowBoard: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - 15, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX - 15, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
            return p
        }
    }
}
