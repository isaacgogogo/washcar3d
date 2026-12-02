import SwiftUI

public struct CustomerBannerView: View {
    @ObservedObject public var vm: GameViewModel

    public init(vm: GameViewModel) { self.vm = vm }

    public var body: some View {
        VStack(spacing: 7) {
            if let c = vm.customer {
                HStack(spacing: 9) {
                    Text(c.vehicle.customerEmoji)
                        .font(.system(size: 22))
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(vm.currentStage.accentColor.opacity(0.5)).overlay(Circle().stroke(ArcadePalette.ink, lineWidth: 2)))
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(c.vehicle.name)
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Text("評価の見込み").font(.system(size: 9, weight: .bold, design: .rounded))
                            StarRow(count: vm.expectedStars, size: 11)
                        }
                        HStack(spacing: 6) {
                            Text("\(c.course.name)コース・\(c.dirt.label)")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                            Spacer()
                            timer(c)
                        }
                    }
                }
            }

            if let c = vm.customer { patience(c) }

            HStack(spacing: 4) {
                ForEach(vm.stages) { stage in
                    let isDone = stage.rawValue < vm.currentStage.rawValue
                    let isActive = stage == vm.currentStage
                    HStack(spacing: 3) {
                        Image(systemName: isDone ? "checkmark" : stage.icon)
                            .font(.system(size: isActive ? 12 : 10, weight: .black))
                        if isActive {
                            Text(vm.t(stage.titleKey))
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .lineLimit(1)
                        }
                    }
                    .foregroundColor(isDone || isActive ? .white : ArcadePalette.ink.opacity(0.55))
                    .frame(maxWidth: isActive ? .infinity : 32)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(isDone ? ArcadePalette.mintDeep : (isActive ? ArcadePalette.cyanDeep : Color.black.opacity(0.08)))
                            .overlay(Capsule().stroke(isDone || isActive ? ArcadePalette.ink : ArcadePalette.ink.opacity(0.22), lineWidth: 1.4))
                    )
                }
            }

            VStack(spacing: 4) {
                HStack {
                    Text(vm.t(vm.currentStage.goalKey))
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer()
                    Text("\(Int(min(100, (vm.stageProgress / vm.currentStage.clearThreshold * 100).rounded())))%")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(ArcadePalette.cyanDeep)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.12))
                        Capsule()
                            .fill(vm.currentStage.accentColor)
                            .frame(width: geo.size.width * CGFloat(min(1, max(0.02, vm.stageProgress / vm.currentStage.clearThreshold))))
                            .animation(.easeOut(duration: 0.14), value: vm.stageProgress)
                        Capsule().stroke(ArcadePalette.ink, lineWidth: 1.5)
                    }
                }
                .frame(height: 11)
            }
        }
        .foregroundColor(ArcadePalette.ink)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .arcadeCard(cornerRadius: 20)
    }

    /// いまのお客さまの、待てる時間の残り（洗い始めると減らない）
    private func patience(_ c: Customer) -> some View {
        let r = c.patienceRatio
        let left = Int(c.patience.rounded())
        return HStack(spacing: 6) {
            Text("\(c.resting ? "☕️" : c.temperament.emoji) がまん").font(.system(size: 11, weight: .black, design: .rounded))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.12))
                    Capsule()
                        .fill(r > 0.5 ? ArcadePalette.mintGreen : (r > 0.25 ? ArcadePalette.gold : ArcadePalette.coralPink))
                        .frame(width: max(4, geo.size.width * CGFloat(r)))
                }
            }
            .frame(height: 7)
            Text("\(c.temperament.label) 残り\(left / 60):\(String(format: "%02d", left % 60))")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("がまん \(Int(r * 100))%")
    }

    private func timer(_ c: Customer) -> some View {
        let late = vm.washElapsed > c.targetSeconds
        let s = Int(vm.washElapsed), g = Int(c.targetSeconds)
        return Label("\(s / 60):\(String(format: "%02d", s % 60)) / 目標 \(g / 60):\(String(format: "%02d", g % 60))", systemImage: "stopwatch.fill")
            .font(.system(size: 11, weight: .black, design: .rounded))
            .monospacedDigit()
            .foregroundColor(late ? ArcadePalette.coralDeep : ArcadePalette.ink.opacity(0.75))
    }
}
