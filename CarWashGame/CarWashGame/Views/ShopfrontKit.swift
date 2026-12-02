import SwiftUI

// 店らしい素材の部品（木札・木棚・値札・吹き出し・紙）

enum Wood {
    static let light = Color(hex: "#E3B778")
    static let mid = Color(hex: "#B9803F")
    static let dark = Color(hex: "#7A4C22")
    static let deep = Color(hex: "#4C2E15")
}

/// 木目の板
struct PlankBackground: View {
    var tone: Color = Wood.mid

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(tone))
            var y: CGFloat = 0
            var i = 0
            while y < size.height {
                var p = Path()
                p.move(to: CGPoint(x: 0, y: y))
                let wave = CGFloat((i * 37) % 11) - 5
                p.addCurve(to: CGPoint(x: size.width, y: y + wave * 0.4),
                           control1: CGPoint(x: size.width * 0.3, y: y + wave), control2: CGPoint(x: size.width * 0.7, y: y - wave))
                ctx.stroke(p, with: .color(Wood.deep.opacity(0.10 + Double((i * 13) % 5) * 0.02)), lineWidth: 1)
                y += 5 + CGFloat((i * 7) % 6)
                i += 1
            }
        }
    }
}

/// 紐で吊った木札
struct WoodTag: View {
    let text: String
    var sub: String?

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Wood.deep.opacity(0.8)).frame(width: 2, height: 7)
            VStack(spacing: 0) {
                Text(text).font(.system(size: 14, weight: .black, design: .serif))
                if let sub { Text(sub).font(.system(size: 11, weight: .bold, design: .serif)).monospacedDigit() }
            }
            .foregroundColor(Wood.deep)
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(PlankBackground(tone: Wood.light).clipShape(RoundedRectangle(cornerRadius: 4)))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Wood.dark, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
        }
        .fixedSize()
    }
}

struct SpeechBubble: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(roundedRect: CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height - 9), cornerRadius: 14)
        p.move(to: CGPoint(x: r.midX - 8, y: r.maxY - 10))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX + 8, y: r.maxY - 10))
        p.closeSubpath()
        return p
    }
}

/// 糸付きの値札
struct PriceTag: View {
    let text: String
    var color: Color = Color(hex: "#FFF8E4")

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .black, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundColor(Wood.deep)
            .padding(.leading, 15)
            .padding(.trailing, 8)
            .padding(.vertical, 4)
            .background(
                TagShape().fill(color).overlay(TagShape().stroke(Wood.dark, lineWidth: 1.2))
                    .overlay(Circle().fill(Wood.deep).frame(width: 4, height: 4).offset(x: 8), alignment: .leading)
            )
            .shadow(color: .black.opacity(0.25), radius: 1.5, y: 1)
    }

    private struct TagShape: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX + 8, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + 8, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.midY))
            p.closeSubpath()
            return p
        }
    }
}

/// 物を載せる棚板
struct ShelfBoard: View {
    var body: some View {
        VStack(spacing: 0) {
            PlankBackground(tone: Wood.light).frame(height: 7)
            PlankBackground(tone: Wood.dark).frame(height: 10)
        }
        .shadow(color: .black.opacity(0.4), radius: 4, y: 4)
    }
}

/// ふちがギザギザのレシート
struct ReceiptPaper: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let t: CGFloat = 9
        let n = max(1, Int(r.width / (t * 2)))
        let w = r.width / CGFloat(n)
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - t))
        for i in 0..<n {
            p.addLine(to: CGPoint(x: r.maxX - w * (CGFloat(i) + 0.5), y: r.maxY))
            p.addLine(to: CGPoint(x: r.maxX - w * CGFloat(i + 1), y: r.maxY - t))
        }
        p.closeSubpath()
        return p
    }
}

/// 押すと少し沈むだけの、飾らない触り心地
struct TouchableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .brightness(configuration.isPressed ? 0.06 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// 3D撮影した絵。撮影が済むまで空けておく
struct StudioImage: View {
    @ObservedObject var studio: ThumbnailStudio
    let key: String
    let shoot: @MainActor (ThumbnailStudio) -> UIImage?
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Color.clear
            }
        }
        .task(id: key) {
            // モデル読込中は少し待って撮り直す
            for _ in 0..<40 {
                await Task.yield()
                if let img = shoot(studio) {
                    image = img
                    return
                }
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
        }
    }
}
