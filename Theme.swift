import SwiftUI
import Observation

// MARK: - Стили

enum DesignStyle: String, CaseIterable, Identifiable {
    case liquidGlass, material3, nothing
    var id: String { rawValue }

    var title: String {
        switch self {
        case .liquidGlass: "Liquid Glass"
        case .material3: "Material You 3"
        case .nothing: "Nothing OS"
        }
    }
    var subtitle: String {
        switch self {
        case .liquidGlass: "Стекло, размытие и свечение"
        case .material3: "Тональные цвета, крупные скругления"
        case .nothing: "Чёрный фон, точки, красный акцент"
        }
    }
    var fontDesign: Font.Design {
        switch self {
        case .liquidGlass: .rounded
        case .material3: .default
        case .nothing: .monospaced
        }
    }
}

struct AccentOption: Identifiable {
    let id: Int
    let name: String
    let hue: Double
    static let all: [AccentOption] = [
        AccentOption(id: 0, name: "Индиго", hue: 0.66),
        AccentOption(id: 1, name: "Бирюза", hue: 0.50),
        AccentOption(id: 2, name: "Зелёный", hue: 0.36),
        AccentOption(id: 3, name: "Оранжевый", hue: 0.08),
        AccentOption(id: 4, name: "Розовый", hue: 0.93),
        AccentOption(id: 5, name: "Фиолетовый", hue: 0.77),
    ]
}

/// Упрощённая тональная палитра в духе Material 3 (тёмная схема) от одного оттенка.
struct M3Palette {
    let hue: Double
    var surface: Color { Color(hue: hue, saturation: 0.12, brightness: 0.09) }
    var container: Color { Color(hue: hue, saturation: 0.14, brightness: 0.15) }
    var containerHigh: Color { Color(hue: hue, saturation: 0.15, brightness: 0.20) }
    var primary: Color { Color(hue: hue, saturation: 0.40, brightness: 0.96) }
    var primaryContainer: Color { Color(hue: hue, saturation: 0.55, brightness: 0.40) }
    var secondaryContainer: Color { Color(hue: hue, saturation: 0.28, brightness: 0.32) }
    var onContainer: Color { Color(hue: hue, saturation: 0.10, brightness: 0.96) }
    var onSurfaceVariant: Color { Color(hue: hue, saturation: 0.08, brightness: 0.78) }
}

@Observable
final class ThemeStore {
    var style: DesignStyle
    var accentIndex: Int

    init() {
        let d = UserDefaults.standard
        style = DesignStyle(rawValue: d.string(forKey: "designStyle") ?? "") ?? .liquidGlass
        accentIndex = d.object(forKey: "accentIndex") as? Int ?? 0
    }

    func save() {
        let d = UserDefaults.standard
        d.set(style.rawValue, forKey: "designStyle")
        d.set(accentIndex, forKey: "accentIndex")
    }

    static let nothingRed = Color(red: 0.84, green: 0.10, blue: 0.13)

    var hue: Double {
        AccentOption.all[min(max(accentIndex, 0), AccentOption.all.count - 1)].hue
    }
    var m3: M3Palette { M3Palette(hue: hue) }

    func accent(for style: DesignStyle) -> Color {
        switch style {
        case .nothing: ThemeStore.nothingRed
        case .material3: m3.primary
        case .liquidGlass: Color(hue: hue, saturation: 0.55, brightness: 1.0)
        }
    }
    var accent: Color { accent(for: style) }
}

// MARK: - Фон

struct DotGrid: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 16
            var path = Path()
            var y = step / 2
            while y < size.height {
                var x = step / 2
                while x < size.width {
                    path.addEllipse(in: CGRect(x: x - 0.9, y: y - 0.9, width: 1.8, height: 1.8))
                    x += step
                }
                y += step
            }
            context.fill(path, with: .color(.white.opacity(0.13)))
        }
    }
}

struct AppBackground: View {
    @Environment(ThemeStore.self) private var theme
    var style: DesignStyle? = nil

    var body: some View {
        ZStack {
            switch style ?? theme.style {
            case .liquidGlass:
                aurora
            case .material3:
                theme.m3.surface
            case .nothing:
                Color.black
                DotGrid()
            }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder private var aurora: some View {
        let h = theme.hue
        ZStack {
            Color(red: 0.03, green: 0.04, blue: 0.08)
            Circle().fill(Color(hue: h, saturation: 0.75, brightness: 0.9).opacity(0.5))
                .frame(width: 340).blur(radius: 90).offset(x: -140, y: -280)
            Circle().fill(Color(hue: (h + 0.14).truncatingRemainder(dividingBy: 1), saturation: 0.7, brightness: 0.9).opacity(0.32))
                .frame(width: 300).blur(radius: 100).offset(x: 160, y: -40)
            Circle().fill(Color(hue: (h + 0.30).truncatingRemainder(dividingBy: 1), saturation: 0.7, brightness: 0.85).opacity(0.38))
                .frame(width: 360).blur(radius: 110).offset(x: -90, y: 360)
        }
    }
}

// MARK: - Поверхности

extension View {
    @ViewBuilder
    func liquidGlass(radius: CGFloat, tint: Color?) -> some View {
        if #available(iOS 26, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint.opacity(0.3)), in: .rect(cornerRadius: radius))
            } else {
                self.glassEffect(.regular, in: .rect(cornerRadius: radius))
            }
        } else {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(.white.opacity(0.12)))
        }
    }

    func surface(radius: CGFloat = 24, emphasized: Bool = false, style: DesignStyle? = nil) -> some View {
        modifier(Surface(radius: radius, emphasized: emphasized, style: style))
    }
}

struct Surface: ViewModifier {
    @Environment(ThemeStore.self) private var theme
    var radius: CGFloat
    var emphasized: Bool
    var style: DesignStyle?

    func body(content: Content) -> some View {
        let s = style ?? theme.style
        let accent = theme.accent(for: s)
        switch s {
        case .liquidGlass:
            content.liquidGlass(radius: radius, tint: emphasized ? accent : nil)
        case .material3:
            let p = theme.m3
            content.background(emphasized ? p.primaryContainer : p.containerHigh,
                               in: RoundedRectangle(cornerRadius: radius * 1.15, style: .continuous))
        case .nothing:
            let shape = RoundedRectangle(cornerRadius: radius * 0.8, style: .continuous)
            content
                .background(Color.black, in: shape)
                .overlay(shape.strokeBorder(emphasized ? accent : Color.white.opacity(0.22), lineWidth: 1))
        }
    }
}

struct MarkBadge: View {
    @Environment(ThemeStore.self) private var theme
    let value: Int
    var size: CGFloat = 38

    var body: some View {
        let c = value.markColor
        let label = Text("\(value)")
            .font(.system(size: size * 0.5, weight: .bold))
            .frame(width: size, height: size)
        switch theme.style {
        case .liquidGlass:
            label.liquidGlass(radius: size / 2.5, tint: c)
        case .material3:
            label.foregroundStyle(c).background(c.opacity(0.25), in: RoundedRectangle(cornerRadius: size / 2.8, style: .continuous))
        case .nothing:
            label.foregroundStyle(c).overlay(Circle().strokeBorder(c, lineWidth: 1.5))
        }
    }
}
