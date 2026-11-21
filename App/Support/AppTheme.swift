import SwiftUI

/// The kid's chosen look, one per app logo: colors, type and app icon, each in light and dark.
enum AppTheme: String, CaseIterable, Identifiable {
    case buddy, backpack, letter, scan, clock
    // Calmer, minimal looks for older students.
    case graphite, midnight, neon, sand, emerald

    var id: String { rawValue }

    /// Themes from before the logo set map to the closest new one.
    init?(stored raw: String) {
        switch raw {
        case "apricot": self = .buddy
        case "chalkboard": self = .letter
        case "star": self = .clock
        default: self.init(rawValue: raw)
        }
    }

    var name: String {
        switch self {
        case .buddy: "Ընկերիկ"
        case .backpack: "Պայուսակ"
        case .letter: "Դ"
        case .scan: "Սկան"
        case .clock: "Զարթուցիչ"
        case .graphite: "Գրաֆիտ"
        case .midnight: "Կեսգիշեր"
        case .neon: "Նեոն"
        case .sand: "Ավազ"
        case .emerald: "Զմրուխտ"
        }
    }

    var tagline: String {
        switch self {
        case .buddy: "Ժպտացող օրացույց"
        case .backpack: "Պատրաստ ենք դասի"
        case .letter: "Մաքուր և վստահ"
        case .scan: "Նկարիր և վերջ"
        case .clock: "Երեկոյան հիշեցում"
        case .graphite: "Խիստ և պարզ"
        case .midnight: "Օրը մեկ հայացքով"
        case .neon: "Վառ, բայց հանգիստ"
        case .sand: "Տաք և մինիմալ"
        case .emerald: "Կենտրոնացած աշխատանք"
        }
    }

    var symbol: String {
        switch self {
        case .buddy: "face.smiling.inverse"
        case .backpack: "backpack.fill"
        case .letter: "checkmark.seal.fill"
        case .scan: "camera.viewfinder"
        case .clock: "alarm.fill"
        case .graphite: "square.fill"
        case .midnight: "chart.bar.doc.horizontal"
        case .neon: "checkmark.circle"
        case .sand: "calendar"
        case .emerald: "bookmark.fill"
        }
    }

    /// Logo image (light/dark) in `Assets.xcassets/ThemeLogos`.
    var logoName: String {
        switch self {
        case .buddy: "LogoBuddy"
        case .backpack: "LogoBackpack"
        case .letter: "LogoLetter"
        case .scan: "LogoScan"
        case .clock: "LogoClock"
        case .graphite: "LogoGraphite"
        case .midnight: "LogoMidnight"
        case .neon: "LogoNeon"
        case .sand: "LogoSand"
        case .emerald: "LogoEmerald"
        }
    }

    // Every color is a light/dark pair taken from the theme's logo.

    var accent: Color {
        switch self {
        case .buddy: .dynamic(light: 0xE2385F, dark: 0xFF7A93)
        case .backpack: .dynamic(light: 0xD9472B, dark: 0xFF7A59)
        case .letter: .dynamic(light: 0x4B3BE6, dark: 0x8C9BFF)
        case .scan: .dynamic(light: 0x2F55D4, dark: 0x5CE6D8)
        case .clock: .dynamic(light: 0x6A3FC4, dark: 0xFF9A6B)
        case .graphite: .dynamic(light: 0x1C1C1E, dark: 0xC6F432)
        case .midnight: .dynamic(light: 0x2563EB, dark: 0x5B8CFF)
        case .neon: .dynamic(light: 0x9333EA, dark: 0xE879F9)
        case .sand: .dynamic(light: 0xB4472F, dark: 0xE07A5F)
        case .emerald: .dynamic(light: 0x047857, dark: 0x34D399)
        }
    }

    /// Screen background behind cards.
    var background: Color {
        switch self {
        case .buddy: .dynamic(light: 0xFFF7DC, dark: 0x1C1606)
        case .backpack: .dynamic(light: 0xE8F8F5, dark: 0x0C1F1E)
        case .letter: .dynamic(light: 0xF1F2FF, dark: 0x110D33)
        case .scan: .dynamic(light: 0xEEF3FC, dark: 0x0A1030)
        case .clock: .dynamic(light: 0xF6F0FF, dark: 0x150D2E)
        case .graphite: .dynamic(light: 0xF5F5F7, dark: 0x000000)
        case .midnight: .dynamic(light: 0xF2F5FB, dark: 0x0A1428)
        case .neon: .dynamic(light: 0xF7F5FA, dark: 0x0B0B0F)
        case .sand: .dynamic(light: 0xF6F1E8, dark: 0x1E1A15)
        case .emerald: .dynamic(light: 0xEFF5F2, dark: 0x0B1A16)
        }
    }

    /// Card surface on top of `background`.
    var surface: Color {
        switch self {
        case .buddy: .dynamic(light: 0xFFFFFF, dark: 0x2C2410)
        case .backpack: .dynamic(light: 0xFFFFFF, dark: 0x163331)
        case .letter: .dynamic(light: 0xFFFFFF, dark: 0x1D1850)
        case .scan: .dynamic(light: 0xFFFFFF, dark: 0x16204A)
        case .clock: .dynamic(light: 0xFFFFFF, dark: 0x251A4A)
        case .graphite: .dynamic(light: 0xFFFFFF, dark: 0x1C1C1E)
        case .midnight: .dynamic(light: 0xFFFFFF, dark: 0x13213F)
        case .neon: .dynamic(light: 0xFFFFFF, dark: 0x18181F)
        case .sand: .dynamic(light: 0xFFFDF8, dark: 0x2A251E)
        case .emerald: .dynamic(light: 0xFFFFFF, dark: 0x13261F)
        }
    }

    /// Text/icon color on top of `accent`; white on the light accents, the dark background on the bright dark-mode accents.
    var onAccent: Color {
        switch self {
        case .buddy: .dynamic(light: 0xFFFFFF, dark: 0x1C1606)
        case .backpack: .dynamic(light: 0xFFFFFF, dark: 0x0C1F1E)
        case .letter: .dynamic(light: 0xFFFFFF, dark: 0x110D33)
        case .scan: .dynamic(light: 0xFFFFFF, dark: 0x0A1030)
        case .clock: .dynamic(light: 0xFFFFFF, dark: 0x150D2E)
        case .graphite: .dynamic(light: 0xFFFFFF, dark: 0x000000)
        case .midnight: .dynamic(light: 0xFFFFFF, dark: 0x0A1428)
        case .neon: .dynamic(light: 0xFFFFFF, dark: 0x0B0B0F)
        case .sand: .dynamic(light: 0xFFFFFF, dark: 0x1E1A15)
        case .emerald: .dynamic(light: 0xFFFFFF, dark: 0x0B1A16)
        }
    }

    var fontDesign: Font.Design {
        switch self {
        case .buddy, .backpack, .clock: .rounded
        case .letter, .scan, .graphite, .midnight, .neon, .sand, .emerald: .default
        }
    }

    var fontWidth: Font.Width { self == .scan ? .condensed : .standard }

    /// Kid themes are playful (confetti, bouncy buttons); teen themes stay calm.
    var isPlayful: Bool {
        switch self {
        case .buddy, .backpack, .letter, .scan, .clock: true
        case .graphite, .midnight, .neon, .sand, .emerald: false
        }
    }

    static var kids: [AppTheme] { allCases.filter(\.isPlayful) }
    static var teens: [AppTheme] { allCases.filter { !$0.isPlayful } }

    /// Alternate icon set in the asset catalog (light, dark and tinted); `nil` is the primary `AppIcon`.
    var iconName: String? {
        switch self {
        case .buddy: nil
        case .backpack: "AppIconBackpack"
        case .letter: "AppIconLetter"
        case .scan: "AppIconScan"
        case .clock: "AppIconClock"
        case .graphite: "AppIconGraphite"
        case .midnight: "AppIconMidnight"
        case .neon: "AppIconNeon"
        case .sand: "AppIconSand"
        case .emerald: "AppIconEmerald"
        }
    }

    /// Companion color paired with `accent` for theme gradients and ambient backdrops.
    var secondaryAccent: Color {
        switch self {
        case .buddy: .dynamic(light: 0xF59E0B, dark: 0xFFD166)
        case .backpack: .dynamic(light: 0x0EA5A4, dark: 0x2DD4BF)
        case .letter: .dynamic(light: 0x7C3AED, dark: 0xA78BFA)
        case .scan: .dynamic(light: 0x06B6D4, dark: 0x38BDF8)
        case .clock: .dynamic(light: 0xF97316, dark: 0xFB923C)
        case .graphite: .dynamic(light: 0x52525B, dark: 0x84CC16)
        case .midnight: .dynamic(light: 0x6366F1, dark: 0x818CF8)
        case .neon: .dynamic(light: 0x06B6D4, dark: 0x22D3EE)
        case .sand: .dynamic(light: 0xD97706, dark: 0xF59E0B)
        case .emerald: .dynamic(light: 0x0D9488, dark: 0x10B981)
        }
    }

    /// Two-stop hero gradient derived from the theme's own colors.
    var heroGradient: [Color] { [accent, secondaryAccent] }
}

/// Distinctive, theme-connected ambient background with subtle motifs unique to each `AppTheme`.
struct ThemedCanvasBackground: View {
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            theme.background

            // Dual radial ambient glows that immediately reflect the active theme palette.
            RadialGradient(
                colors: [theme.accent.opacity(scheme == .dark ? 0.24 : 0.16), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 340
            )
            RadialGradient(
                colors: [theme.secondaryAccent.opacity(scheme == .dark ? 0.20 : 0.14), .clear],
                center: .bottomTrailing,
                startRadius: 10,
                endRadius: 360
            )

            themeMotif
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.35), value: theme)
    }

    @ViewBuilder
    private var themeMotif: some View {
        let opacity = scheme == .dark ? 0.11 : 0.09
        switch theme {
        case .buddy:
            symbolScatter(["sparkles", "star.fill", "sun.max.fill", "heart.fill", "face.smiling.inverse"], opacity: opacity)
        case .backpack:
            symbolScatter(["backpack.fill", "pencil", "book.fill", "ruler.fill", "paperclip"], opacity: opacity)
        case .letter:
            ZStack {
                gridPattern(spacing: 34, color: theme.accent.opacity(opacity * 0.85))
                Text("Դ")
                    .font(.system(size: 240, weight: .black, design: .rounded))
                    .foregroundStyle(theme.accent.opacity(opacity * 0.7))
                    .offset(x: 110, y: -120)
            }
        case .scan:
            ZStack {
                dotMatrix(spacing: 26, color: theme.accent.opacity(opacity * 1.1))
                RoundedRectangle(cornerRadius: 28)
                    .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [18, 22]))
                    .foregroundStyle(theme.secondaryAccent.opacity(opacity * 1.2))
                    .padding(28)
            }
        case .clock:
            ZStack {
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .strokeBorder(theme.accent.opacity(opacity * 0.9), lineWidth: 1.5)
                        .frame(width: CGFloat(180 + i * 110), height: CGFloat(180 + i * 110))
                        .offset(x: 120, y: -180)
                }
                symbolScatter(["alarm.fill", "moon.stars.fill", "clock.fill", "sparkles"], opacity: opacity * 0.9)
            }
        case .graphite:
            ZStack {
                gridPattern(spacing: 28, color: theme.accent.opacity(opacity * 0.65))
                Rectangle()
                    .fill(LinearGradient(colors: [theme.accent.opacity(opacity * 0.8), .clear],
                                         startPoint: .topTrailing, endPoint: .bottomLeading))
                    .frame(height: 220)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        case .midnight:
            starrySky(opacity: scheme == .dark ? 0.24 : 0.14)
        case .neon:
            ZStack {
                Circle()
                    .fill(theme.accent.opacity(scheme == .dark ? 0.26 : 0.14))
                    .frame(width: 260, height: 260)
                    .blur(radius: 60)
                    .offset(x: -110, y: -220)
                Circle()
                    .fill(theme.secondaryAccent.opacity(scheme == .dark ? 0.24 : 0.14))
                    .frame(width: 240, height: 240)
                    .blur(radius: 60)
                    .offset(x: 120, y: 180)
                dotMatrix(spacing: 32, color: theme.secondaryAccent.opacity(opacity * 0.85))
            }
        case .sand:
            waveBackdrop(opacity: opacity * 1.4)
        case .emerald:
            ZStack {
                waveBackdrop(opacity: opacity)
                symbolScatter(["leaf.fill", "sparkle", "bookmark.fill", "leaf"], opacity: opacity)
            }
        }
    }

    private func symbolScatter(_ symbols: [String], opacity: Double) -> some View {
        GeometryReader { geo in
            let points: [(CGFloat, CGFloat, CGFloat, Double)] = [
                (0.14, 0.12, 26, -15), (0.84, 0.16, 30, 18), (0.48, 0.28, 22, 8),
                (0.18, 0.48, 28, 22), (0.86, 0.52, 24, -18), (0.32, 0.72, 26, -10),
                (0.76, 0.78, 30, 14), (0.14, 0.88, 22, 12),
            ]
            ForEach(Array(points.enumerated()), id: \.offset) { index, pt in
                Image(systemName: symbols[index % symbols.count])
                    .font(.system(size: pt.2, weight: .semibold))
                    .foregroundStyle((index.isMultiple(of: 2) ? theme.accent : theme.secondaryAccent).opacity(opacity))
                    .rotationEffect(.degrees(pt.3))
                    .position(x: geo.size.width * pt.0, y: geo.size.height * pt.1)
            }
        }
    }

    private func gridPattern(spacing: CGFloat, color: Color) -> some View {
        Canvas { context, size in
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += spacing
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += spacing
            }
            context.stroke(path, with: .color(color), lineWidth: 0.75)
        }
    }

    private func dotMatrix(spacing: CGFloat, color: Color) -> some View {
        Canvas { context, size in
            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    context.fill(Path(ellipseIn: CGRect(x: x - 1.5, y: y - 1.5, width: 3, height: 3)), with: .color(color))
                    x += spacing
                }
                y += spacing
            }
        }
    }

    private func starrySky(opacity: Double) -> some View {
        Canvas { context, size in
            let coords: [(CGFloat, CGFloat, CGFloat)] = [
                (0.12, 0.08, 3), (0.28, 0.14, 2), (0.45, 0.09, 3.5), (0.72, 0.12, 2.5), (0.88, 0.18, 3),
                (0.18, 0.26, 2), (0.62, 0.24, 3), (0.82, 0.34, 2), (0.34, 0.38, 2.5), (0.10, 0.46, 3),
                (0.76, 0.52, 3), (0.24, 0.64, 2), (0.58, 0.68, 2.5), (0.86, 0.74, 3), (0.16, 0.84, 2.5),
            ]
            var constellation = Path()
            constellation.move(to: CGPoint(x: size.width * 0.12, y: size.height * 0.08))
            constellation.addLine(to: CGPoint(x: size.width * 0.28, y: size.height * 0.14))
            constellation.addLine(to: CGPoint(x: size.width * 0.45, y: size.height * 0.09))
            constellation.addLine(to: CGPoint(x: size.width * 0.72, y: size.height * 0.12))
            context.stroke(constellation, with: .color(theme.accent.opacity(opacity * 0.5)), lineWidth: 0.8)
            for (rx, ry, r) in coords {
                let rect = CGRect(x: size.width * rx - r, y: size.height * ry - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: rect), with: .color(theme.secondaryAccent.opacity(opacity)))
            }
        }
    }

    private func waveBackdrop(opacity: Double) -> some View {
        Canvas { context, size in
            for i in 0..<3 {
                var path = Path()
                let baseY = size.height * (0.22 + CGFloat(i) * 0.28)
                path.move(to: CGPoint(x: 0, y: baseY))
                path.addCurve(
                    to: CGPoint(x: size.width, y: baseY + 24),
                    control1: CGPoint(x: size.width * 0.33, y: baseY - 46),
                    control2: CGPoint(x: size.width * 0.66, y: baseY + 62)
                )
                path.addLine(to: CGPoint(x: size.width, y: baseY + 120))
                path.addLine(to: CGPoint(x: 0, y: baseY + 120))
                path.closeSubpath()
                let color = i.isMultiple(of: 2) ? theme.accent : theme.secondaryAccent
                context.fill(path, with: .color(color.opacity(opacity * 0.7)))
            }
        }
    }
}

private struct ThemeKey: EnvironmentKey {
    static let defaultValue = AppTheme.buddy
}

extension EnvironmentValues {
    var theme: AppTheme {
        get { self[ThemeKey.self] }
        set { self[ThemeKey.self] = newValue }
    }
}

extension View {
    /// Applies the theme to a whole screen tree: tint, appearance, type and `\.theme`.
    /// A `nil` theme stays neutral (system colors), e.g. before the kid has picked one.
    func themed(_ theme: AppTheme?, appearance: Appearance = .system) -> some View {
        environment(\.theme, theme ?? .buddy)
            .tint(theme?.accent)
            .preferredColorScheme(appearance.colorScheme)
            .fontDesign(theme?.fontDesign ?? .rounded)
            .fontWidth(theme?.fontWidth)
    }
}

/// Light, dark, or follow the system.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Ավտո"
        case .light: "Լույս"
        case .dark: "Մութ"
        }
    }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.stars.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Segmented light / dark / auto switch.
struct AppearancePicker: View {
    @Binding var selection: Appearance

    var body: some View {
        Picker("Տեսք", selection: $selection) {
            ForEach(Appearance.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
        }
        .pickerStyle(.segmented)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

extension Color {
    /// Resolves per trait collection: `light` in light mode, `dark` in dark mode.
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(rgb: dark)) : UIColor(Color(rgb: light)) })
    }

    /// `0xRRGGBB` in sRGB.
    init(rgb: UInt32) {
        self.init(.sRGB, red: Double((rgb >> 16) & 0xFF) / 255,
                  green: Double((rgb >> 8) & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }
}
