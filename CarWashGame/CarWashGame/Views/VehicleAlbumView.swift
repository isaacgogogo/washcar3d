import SwiftUI

/// ミニカー棚の図鑑。洗った色の車が棚に並び、まだの色は影絵のまま。
public struct VehicleAlbumView: View {
    @ObservedObject public var vm: GameViewModel
    @Environment(\.dismiss) private var dismiss

    public init(vm: GameViewModel) { self.vm = vm }

    public var body: some View {
        ZStack {
            PlankBackground(tone: Color(hex: "#8A5B30")).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text("ミニカー棚").font(.system(size: 24, weight: .black, design: .serif))
                    Spacer()
                    Text("\(vm.saveData.collectedColorCount) / \(VehicleCatalog.totalColorCount) 台")
                        .font(.system(size: 18, weight: .black, design: .rounded)).monospacedDigit()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 20, weight: .black)).frame(width: 40, height: 40)
                    }
                    .buttonStyle(TouchableStyle())
                    .accessibilityLabel("閉じる")
                }
                .foregroundColor(Color(hex: "#FFF0D2"))
                .padding(.leading, 20)
                .padding(.trailing, 10)
                .padding(.vertical, 12)
                ScrollView {
                    LazyVStack(spacing: 22) {
                        ForEach(VehicleCatalog.allVehicles) { cabinet($0) }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 30)
                }
            }
        }
    }

    private func cabinet(_ v: VehicleDefinition) -> some View {
        let got = v.colors.filter { vm.saveData.hasColor($0.id, vehicle: v.id) }.count
        let tier = BayTier(rawValue: v.minBayLevel) ?? .streetCorner
        let rows = stride(from: 0, to: v.colors.count, by: 4).map { Array(v.colors[$0..<min($0 + 4, v.colors.count)]) }
        return VStack(spacing: 0) {
            HStack {
                Text(got > 0 ? v.name : "？？？").font(.system(size: 15, weight: .black, design: .serif))
                if v.exclusiveShop != nil {
                    Text("\(District.of(tier).name)限定").font(.system(size: 11, weight: .black, design: .serif)).foregroundColor(Color(hex: "#3D2612"))
                        .padding(.horizontal, 6).padding(.vertical, 1).background(RoundedRectangle(cornerRadius: 3).fill(Color(hex: "#FFD84A")))
                }
                Spacer()
                if got == 0 {
                    Text(v.exclusiveShop != nil ? "\(District.of(tier).name)店だけ・人気\(v.minPopularity)から" : "\(District.of(tier).name)・人気\(v.minPopularity)から").font(.system(size: 12, weight: .bold, design: .serif))
                } else if got == v.colors.count {
                    Text("コンプリート").font(.system(size: 13, weight: .black, design: .serif)).foregroundColor(Color(hex: "#FFD84A"))
                } else {
                    Text("\(got)/\(v.colors.count)").font(.system(size: 14, weight: .black, design: .rounded)).monospacedDigit()
                }
            }
            .foregroundColor(Color(hex: "#FFF0D2"))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color(hex: "#3D2612"))
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(row) { miniCar(v, $0) }
                    ForEach(row.count..<4, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                }
                .padding(.top, 12)
                .background(LinearGradient(colors: [Color(hex: "#2E1C0E"), Color(hex: "#5B3A1D")], startPoint: .top, endPoint: .bottom))
                ShelfBoard()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Wood.deep, lineWidth: 3))
    }

    private func miniCar(_ v: VehicleDefinition, _ c: PaintColor) -> some View {
        let owned = vm.saveData.hasColor(c.id, vehicle: v.id)
        return Button { vm.openAlbumShowroom(v, color: c) } label: {
            VStack(spacing: 0) {
                StudioImage(studio: vm.studio, key: "\(v.id)\(c.id)\(owned)") { $0.car(v, color: c, silhouette: !owned) }
                    .frame(height: 60)
                    .shadow(color: owned && c.rarity == .legend ? Color(hex: "#FFD84A") : (owned && c.rarity == .rare ? Color(hex: "#6FD8FF") : .clear), radius: 7)
                    .overlay { if !owned { Text("？").font(.system(size: 20, weight: .black)).foregroundColor(Color(hex: "#C9A67A")) } }
                Text(owned ? c.name : c.rarity.label)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundColor(owned ? Color(hex: "#FFF0D2") : (c.rarity == .legend ? Color(hex: "#FFD84A") : (c.rarity == .rare ? Color(hex: "#8FE0FF") : Color(hex: "#C9A67A"))))
                    .padding(.bottom, 2)
            }
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(TouchableStyle())
        .disabled(!owned)
    }
}
