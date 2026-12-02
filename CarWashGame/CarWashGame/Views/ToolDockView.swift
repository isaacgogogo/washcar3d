import SwiftUI

/// 木の道具棚。いま使う道具だけ手前に取り出されている。
public struct ToolDockView: View {
    @ObservedObject public var vm: GameViewModel

    public init(vm: GameViewModel) { self.vm = vm }

    private let shelf: [(tool: WashToolType, stage: WashStage)] = [
        (.nozzle, .preRinse), (.foamCannon, .snowFoam), (.scrubMitt, .handScrub), (.dryingTowel, .drySqueegee), (.waxPolisher, .waxPolish),
    ]

    public var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(shelf, id: \.tool) { entry in
                    let active = vm.currentStage.toolType == entry.tool
                    let condition = vm.saveData.condition(for: entry.tool)
                    StudioImage(studio: vm.studio, key: entry.tool.rawValue) { $0.tool(entry.stage) }
                        .frame(height: active ? 74 : 50)
                        .opacity(active ? 1 : 0.75)
                        .shadow(color: active ? Color(hex: "#FFE27A") : .black.opacity(0.4), radius: active ? 9 : 2, y: active ? 0 : 2)
                        .offset(y: active ? -10 : 0)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .bottom) {
                            if condition < ShopRules.wornThreshold {
                                Text("傷み").font(.system(size: 10, weight: .black)).foregroundColor(.white)
                                    .padding(.horizontal, 5).background(RoundedRectangle(cornerRadius: 3).fill(ArcadePalette.coralDeep))
                            }
                        }
                        .animation(.spring(response: 0.3, dampingFraction: 0.65), value: active)
                }
            }
            .padding(.horizontal, 8)
            ShelfBoard()
            HStack(spacing: 0) {
                ForEach(shelf, id: \.tool) { entry in
                    Text("Lv.\(vm.saveData.level(for: entry.tool))")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: .black, radius: 2)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 3)
        }
    }
}

/// 道具の傷み具合。35%を切ると洗う力が落ちる
struct ConditionBar: View {
    let condition: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.2))
                Capsule()
                    .fill(condition < ShopRules.wornThreshold ? ArcadePalette.coralPink : ArcadePalette.mintGreen)
                    .frame(width: max(3, geo.size.width * CGFloat(condition)))
            }
        }
        .frame(height: 4)
        .accessibilityLabel("道具の状態 \(Int(condition * 100))%")
    }
}

/// 上から見た車。見たい面に触れると回り込む
struct CarCompass: View {
    @ObservedObject var vm: GameViewModel

    var body: some View {
        ZStack {
            Circle().fill(Color.black.opacity(0.35))
            RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.92)).frame(width: 26, height: 46)
            VStack(spacing: 9) {
                RoundedRectangle(cornerRadius: 3).fill(ArcadePalette.ink.opacity(0.75)).frame(width: 18, height: 8)
                RoundedRectangle(cornerRadius: 3).fill(ArcadePalette.ink.opacity(0.55)).frame(width: 18, height: 6)
            }
            .offset(y: 1)
            zone("前", .front).offset(y: -35)
            zone("後", .rear).offset(y: 35)
            zone("左", .side).offset(x: -33)
            zone("右", .otherSide).offset(x: 33)
            Button { vm.selectCameraPreset(.top) } label: { Color.clear.frame(width: 28, height: 40) }
                .accessibilityLabel("上から見る")
        }
        .frame(width: 104, height: 104)
    }

    private func zone(_ text: String, _ preset: WashSceneController.CameraPreset) -> some View {
        Button { vm.selectCameraPreset(preset) } label: {
            Text(text)
                .font(.system(size: 13, weight: .black))
                .foregroundColor(.white)
                .frame(width: 34, height: 32)
        }
        .buttonStyle(TouchableStyle())
    }
}
