import SwiftUI

struct AuroraBackground: View {
    var body: some View {
        ZStack {
            Color(red: 0.03, green: 0.04, blue: 0.08)
            Circle().fill(Color.indigo.opacity(0.55)).frame(width: 340)
                .blur(radius: 90).offset(x: -140, y: -280)
            Circle().fill(Color.cyan.opacity(0.30)).frame(width: 300)
                .blur(radius: 100).offset(x: 160, y: -40)
            Circle().fill(Color.purple.opacity(0.40)).frame(width: 360)
                .blur(radius: 110).offset(x: -90, y: 360)
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Liquid Glass на iOS 26+, на старых версиях стеклянный материал.
    @ViewBuilder
    func glass(cornerRadius: CGFloat = 24, tint: Color? = nil) -> some View {
        if #available(iOS 26, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint.opacity(0.3)), in: .rect(cornerRadius: cornerRadius))
            } else {
                self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(0.12)))
        }
    }
}

struct MarkBadge: View {
    let value: Int
    var size: CGFloat = 38
    var body: some View {
        Text("\(value)")
            .font(.system(size: size * 0.5, weight: .bold, design: .rounded))
            .frame(width: size, height: size)
            .glass(cornerRadius: size / 2.5, tint: value.markColor)
    }
}
