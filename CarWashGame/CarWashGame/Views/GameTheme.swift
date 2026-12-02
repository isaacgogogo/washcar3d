import SwiftUI

public enum ArcadePalette {
    // High-saturation comic ink & candy enamel game palette
    public static let ink = Color(red: 0.09, green: 0.14, blue: 0.27)
    public static let creamCard = Color(red: 1.0, green: 0.99, blue: 0.95)
    public static let skyCard = Color(red: 0.91, green: 0.97, blue: 1.0)
    public static let darkArcadePanel = Color(red: 0.11, green: 0.17, blue: 0.34).opacity(0.92)

    public static let cardBackground = creamCard
    public static let cardDarkBackground = Color(red: 0.13, green: 0.20, blue: 0.38)
    public static let cardBorder = ink

    public static let gold = Color(red: 1.0, green: 0.83, blue: 0.12)
    public static let goldDeep = Color(red: 0.92, green: 0.56, blue: 0.02)
    public static let cyanGlow = Color(red: 0.14, green: 0.85, blue: 1.0)
    public static let cyanDeep = Color(red: 0.02, green: 0.54, blue: 0.86)
    public static let mintGreen = Color(red: 0.18, green: 0.88, blue: 0.46)
    public static let mintDeep = Color(red: 0.03, green: 0.58, blue: 0.26)
    public static let coralPink = Color(red: 1.0, green: 0.31, blue: 0.54)
    public static let coralDeep = Color(red: 0.78, green: 0.10, blue: 0.34)
    public static let violet = Color(red: 0.58, green: 0.38, blue: 1.0)
    public static let violetDeep = Color(red: 0.36, green: 0.16, blue: 0.76)
}

public extension Color {
    init(hex: String) {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        var rgb: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255.0
        let g = Double((rgb >> 8) & 0xFF) / 255.0
        let b = Double(rgb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

/// Toy-like glossy candy 3D arcade push button with crisp dark ink outline & solid comic shadow.
public struct ArcadePushButtonStyle: ButtonStyle {
    public let topColor: Color
    public let bottomColor: Color
    public let lipColor: Color
    public let cornerRadius: CGFloat
    public let lipHeight: CGFloat

    public init(
        topColor: Color = ArcadePalette.mintGreen,
        bottomColor: Color = Color(red: 0.08, green: 0.76, blue: 0.38),
        lipColor: Color = ArcadePalette.mintDeep,
        cornerRadius: CGFloat = 18,
        lipHeight: CGFloat = 5
    ) {
        self.topColor = topColor
        self.bottomColor = bottomColor
        self.lipColor = lipColor
        self.cornerRadius = cornerRadius
        self.lipHeight = lipHeight
    }

    public func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(ArcadePalette.ink)
                        .offset(y: pressed ? 2 : lipHeight + 2)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(lipColor)
                        .offset(y: pressed ? 1 : lipHeight)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [topColor, bottomColor],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            // Glossy toy sheen stripe across top
                            VStack {
                                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                    .fill(Color.white.opacity(0.28))
                                    .frame(height: 8)
                                    .padding(.horizontal, 6)
                                    .padding(.top, 3)
                                Spacer()
                            }
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .stroke(ArcadePalette.ink, lineWidth: 2.2)
                        )
                }
            )
            .offset(y: pressed ? lipHeight - 1 : 0)
            .scaleEffect(pressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.18, dampingFraction: 0.65), value: pressed)
    }
}

public struct ArcadeCardModifier: ViewModifier {
    public var cornerRadius: CGFloat = 20
    public var borderColor: Color = ArcadePalette.ink
    public var fill: Color = ArcadePalette.creamCard

    public func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(ArcadePalette.ink)
                        .offset(y: 4)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(fill)
                        .overlay(
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .stroke(borderColor, lineWidth: 2.4)
                        )
                }
            )
    }
}

public extension View {
    func arcadeCard(
        cornerRadius: CGFloat = 20,
        borderColor: Color = ArcadePalette.ink,
        fill: Color = ArcadePalette.creamCard
    ) -> some View {
        modifier(ArcadeCardModifier(cornerRadius: cornerRadius, borderColor: borderColor, fill: fill))
    }
}

/// Toy-style comic outlined yen counter (strictly non-wrapping at any digit count).
public struct CoinCounterPill: View {
    public let coins: Int

    public init(coins: Int) {
        self.coins = coins
    }

    public var body: some View {
        HStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [ArcadePalette.gold, ArcadePalette.goldDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 24, height: 24)
                    .overlay(Circle().stroke(ArcadePalette.ink, lineWidth: 1.8))
                Text("¥")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundColor(ArcadePalette.ink)
            }

            Text(Self.formatYen(coins))
                .font(.system(size: 15, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundColor(ArcadePalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .fixedSize(horizontal: true, vertical: false)
                .contentTransition(.numericText())
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            ZStack {
                Capsule()
                    .fill(ArcadePalette.ink)
                    .offset(y: 3)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 1.0, green: 0.96, blue: 0.72), ArcadePalette.gold],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(Capsule().stroke(ArcadePalette.ink, lineWidth: 2.2))
            }
        )
        .layoutPriority(2)
    }

    public static func formatYen(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

public struct LevelStarsBar: View {
    public let level: Int
    public let maxLevel: Int
    public let color: Color

    public init(level: Int, maxLevel: Int = 5, color: Color = ArcadePalette.goldDeep) {
        self.level = level
        self.maxLevel = maxLevel
        self.color = color
    }

    public var body: some View {
        HStack(spacing: 3) {
            ForEach(1...maxLevel, id: \.self) { idx in
                Image(systemName: idx <= level ? "star.fill" : "star")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(idx <= level ? color : ArcadePalette.ink.opacity(0.22))
            }
        }
    }
}

/// Comic sunburst backdrop used behind Victory stamps and Title emblem.
public struct ComicSunburstView: View {
    public var color: Color = ArcadePalette.gold.opacity(0.32)
    @State private var rotate = false

    public init(color: Color = ArcadePalette.gold.opacity(0.32)) {
        self.color = color
    }

    public var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { i in
                TriangleRay()
                    .fill(color)
                    .frame(width: 44, height: 150)
                    .offset(y: -75)
                    .rotationEffect(.degrees(Double(i) * 30.0))
            }
        }
        .rotationEffect(.degrees(rotate ? 360 : 0))
        .onAppear {
            withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) {
                rotate = true
            }
        }
    }
}

private struct TriangleRay: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

public struct FloatingPopupsLayer: View {
    public let popups: [FloatingPopup]

    public init(popups: [FloatingPopup]) {
        self.popups = popups
    }

    public var body: some View {
        ZStack {
            ForEach(popups) { popup in
                FloatingPopupBubble(popup: popup)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct FloatingPopupBubble: View {
    let popup: FloatingPopup
    @State private var floatUp = false
    @State private var fadeOut = false

    var body: some View {
        Text(popup.text)
            .font(.system(size: popup.isBig ? 24 : 18, weight: .black, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, popup.isBig ? 16 : 12)
            .padding(.vertical, popup.isBig ? 8 : 5)
            .background(
                ZStack {
                    Capsule()
                        .fill(ArcadePalette.ink)
                        .offset(y: 3)
                    Capsule()
                        .fill(Color(hex: popup.colorHex))
                        .overlay(Capsule().stroke(ArcadePalette.ink, lineWidth: 2.2))
                }
            )
            .position(x: popup.position.x, y: popup.position.y - (floatUp ? 72 : 0))
            .scaleEffect(floatUp ? (popup.isBig ? 1.18 : 1.06) : 0.65)
            .opacity(fadeOut ? 0 : 1)
            .onAppear {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                    floatUp = true
                }
                withAnimation(.easeIn(duration: 0.28).delay(0.58)) {
                    fadeOut = true
                }
            }
    }
}
