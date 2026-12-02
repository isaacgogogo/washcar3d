import SwiftUI

public struct StageClearOverlay: View {
    @ObservedObject public var vm: GameViewModel
    public let receipt: WashCompletionReceipt

    @State private var out: CGFloat = 0

    public init(vm: GameViewModel, receipt: WashCompletionReceipt) {
        self.vm = vm
        self.receipt = receipt
    }

    /// レジから出てくるレシート。どこに触れてもお見送り
    public var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.28).ignoresSafeArea()
            VStack(spacing: 14) {
                VStack(spacing: 10) {
                    Text("ピカピカ洗車 \(vm.district.name)店")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                    StarRow(count: receipt.stars, size: 34)
                    Text("「\(receipt.comment)」")
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    StudioImage(studio: vm.studio, key: "\(receipt.vehicle.id)\(receipt.color.id)") {
                        $0.car(receipt.vehicle, color: receipt.color, silhouette: false)
                    }
                    .frame(height: 104)
                    Text(receipt.vehicle.name).font(.system(size: 14, weight: .black, design: .rounded))
                    if receipt.isNewColor {
                        Text("新色を図鑑に登録　\(receipt.color.name)（\(receipt.color.rarity.label)）")
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .foregroundColor(Color(hex: "#B3262B"))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(hex: "#B3262B"), lineWidth: 2))
                            .rotationEffect(.degrees(-2))
                    }
                    dash
                    HStack(spacing: 10) {
                        resultTile(vm.t(.cleanliness), "\(receipt.cleanlinessPercent)%", ArcadePalette.mintDeep)
                        resultTile(
                            "人気",
                            receipt.popularityAfter == receipt.popularityBefore
                                ? "\(receipt.popularityAfter)" : "\(receipt.popularityBefore) → \(receipt.popularityAfter)",
                            receipt.popularityAfter < receipt.popularityBefore ? ArcadePalette.coralDeep : ArcadePalette.cyanDeep
                        )
                    }
                    dash
                    receiptRow(title: "\(receipt.course.name)コース", value: "¥\(CoinCounterPill.formatYen(receipt.basePay))")
                    if receipt.tip > 0 { receiptRow(title: vm.t(.tipBonus), value: "+¥\(CoinCounterPill.formatYen(receipt.tip))") }
                    if receipt.bayMultiplier > 1 { receiptRow(title: "\(vm.currentBayTier.shortBadgeTitle)", value: String(format: "x%.2f", receipt.bayMultiplier)) }
                    if receipt.vendingIncome > 0 { receiptRow(title: "自動販売機", value: "+¥\(receipt.vendingIncome)") }
                    if receipt.discoveryBonus > 0 { receiptRow(title: "新色発見", value: "+¥\(CoinCounterPill.formatYen(receipt.discoveryBonus))") }
                    dash
                    HStack {
                        Text("合計").font(.system(size: 18, weight: .black, design: .monospaced))
                        Spacer()
                        Text("¥\(CoinCounterPill.formatYen(receipt.totalEarned))").font(.system(size: 26, weight: .black, design: .monospaced))
                    }
                }
                .foregroundColor(Color(hex: "#2B2723"))
                .padding(.horizontal, 22)
                .padding(.top, 22)
                .padding(.bottom, 30)
                .background(ReceiptPaper().fill(Color(hex: "#FFFDF6")).shadow(color: .black.opacity(0.4), radius: 8, y: 5))
                .frame(maxWidth: 460)
                .padding(.horizontal, 44)
                Text("画面に触れてお見送り")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.8), radius: 3, y: 1)
            }
            .padding(.top, 70)
            .offset(y: (1 - out) * -900)
        }
        .contentShape(Rectangle())
        .onTapGesture { if out > 0.9 { vm.deliverCar() } }
        .accessibilityAddTraits(.isButton)
        .onAppear { withAnimation(.easeOut(duration: 0.75)) { out = 1 } }
    }

    private var dash: some View {
        Line().stroke(style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])).foregroundColor(.gray).frame(height: 1)
    }

    private struct Line: Shape {
        func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: r.midY)); $0.addLine(to: CGPoint(x: r.width, y: r.midY)) } }
    }

    private func resultTile(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundColor(ArcadePalette.ink.opacity(0.7))
            Text(value)
                .font(.system(size: 26, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
    }

    private func receiptRow(title: String, value: String) -> some View {
        HStack {
            Text(title).font(.system(size: 14, weight: .bold, design: .monospaced))
            Spacer()
            Text(value).font(.system(size: 15, weight: .black, design: .monospaced)).lineLimit(1).fixedSize()
        }
    }
}
