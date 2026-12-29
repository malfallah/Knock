import SwiftUI

extension Color {
    static let sand = Color(hex: 0xF2ECDF)
    static let ink = Color(hex: 0x1F2A22)
    static let muted = Color(hex: 0x5A6353)
    static let forest = Color(hex: 0x2F5D46)
    static let soft = Color(hex: 0xCBD8C0)
    static let field = Color(hex: 0xFFFDF8)
    static let alert = Color(hex: 0xC2603A)
    static let sun = Color(hex: 0xF2C879)
    static let sky = Color(hex: 0xFBE9C6)
    static let farHill = Color(hex: 0x9DB98E)
    static let nearHill = Color(hex: 0x5F8A63)
    static let trunk = Color(hex: 0x6B4A35)
    static let night = Color(hex: 0x1F3F30)
    static let nightSky = Color(hex: 0x16291F)
    static let nightFarHill = Color(hex: 0x214735)
    static let nightNearHill = Color(hex: 0x0E1C15)
    static let nightFrame = Color(hex: 0x4A7A5F)

    init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

extension Font {
    static let heading = custom("Outfit-SemiBold", size: 34, relativeTo: .largeTitle)
    static let button = custom("Outfit-SemiBold", size: 18, relativeTo: .body)
    static let label = custom("Outfit-SemiBold", size: 17, relativeTo: .body)
    static let copy = custom("Outfit-Regular", size: 17, relativeTo: .body)
    static let lead = custom("Outfit-Regular", size: 19, relativeTo: .body)
    static let small = custom("Outfit-Regular", size: 14, relativeTo: .footnote)
    static func number(_ size: CGFloat) -> Font { custom("Outfit-SemiBold", size: size, relativeTo: .largeTitle) }
}

/// The large button at the bottom of a screen.
struct BigButton: ButtonStyle {
    enum Kind { case main, soft, outline }

    var kind = Kind.main
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.button)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 58)
            .foregroundStyle(kind == .main ? .white : kind == .soft ? Color.ink : Color.sand)
            .background(kind == .main ? Color.forest : kind == .soft ? .soft : .clear, in: .rect(cornerRadius: 29))
            .overlay {
                if kind == .outline { RoundedRectangle(cornerRadius: 29).strokeBorder(Color.sand, lineWidth: 1.5) }
            }
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}

/// A text button, as in the top corners.
struct LinkButton: ButtonStyle {
    var color = Color.muted
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.copy)
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .contentShape(.rect)
            .foregroundStyle(color)
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.4)
    }
}

/// The layout every screen shares: links on top, content, buttons at the
/// bottom. With very large text the middle scrolls.
struct Page<Top: View, Content: View, Bottom: View>: View {
    var background = Color.sand
    var ink = Color.ink
    /// Something dark is behind a clear background.
    var isDark = false
    @ViewBuilder let top: Top
    @ViewBuilder let content: Content
    @ViewBuilder let bottom: Bottom

    var body: some View {
        VStack(spacing: 0) {
            HStack { top }
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 18)
            GeometryReader { space in
                ScrollView {
                    content
                        .frame(maxWidth: .infinity, minHeight: space.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            VStack(spacing: 8) { bottom }
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .padding(.bottom, 16)
        }
        .foregroundStyle(ink)
        .font(.copy)
        .background(background.ignoresSafeArea())
        // Decides whether the clock at the top is black or white.
        .preferredColorScheme(background == .night || isDark ? .dark : .light)
    }
}
