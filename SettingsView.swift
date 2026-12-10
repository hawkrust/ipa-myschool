import SwiftUI

struct SettingsView: View {
    @Environment(ThemeStore.self) private var theme
    @Environment(AuthStore.self) private var auth

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    accountCard

                    Text("Дизайн").font(.title3.weight(.bold)).padding(.top, 6)
                    ForEach(DesignStyle.allCases) { s in
                        StyleOptionCard(style: s, selected: theme.style == s) {
                            withAnimation(.snappy) { theme.style = s }
                        }
                    }

                    if theme.style != .nothing {
                        Text("Акцентный цвет").font(.title3.weight(.bold)).padding(.top, 6)
                        accentPicker
                    }
                }
                .padding(.horizontal).padding(.bottom, 24)
            }
            .background(AppBackground())
            .navigationTitle("Настройки")
        }
    }

    private var accountCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "person.fill").font(.title2)
                .frame(width: 52, height: 52).surface(radius: 18, emphasized: true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Ученик").font(.headline)
                Text(auth.state == .demo ? "Демо-режим" : "Вход выполнен")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Выйти") { auth.signOut() }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .surface(radius: 14)
                .buttonStyle(.plain)
        }
        .padding(16)
        .surface()
    }

    private var accentPicker: some View {
        HStack(spacing: 14) {
            ForEach(AccentOption.all) { o in
                let c = Color(hue: o.hue, saturation: 0.55, brightness: 0.95)
                Button { withAnimation(.snappy) { theme.accentIndex = o.id } } label: {
                    Circle().fill(c).frame(width: 36, height: 36)
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: theme.accentIndex == o.id ? 3 : 0).padding(-4))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(o.name)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .surface()
    }
}

struct StyleOptionCard: View {
    @Environment(ThemeStore.self) private var theme
    let style: DesignStyle
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                preview
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(style.title).font(.headline)
                        Text(style.subtitle).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(selected ? theme.accent : Color.secondary)
                }
            }
            .padding(14)
            .surface(radius: 26, emphasized: selected)
        }
        .buttonStyle(.plain)
    }

    private var preview: some View {
        ZStack {
            AppBackground(style: style)
            VStack(spacing: 7) {
                row(width: 70)
                row(width: 100)
            }
            .padding(12)
        }
        .frame(height: 104)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func row(width: CGFloat) -> some View {
        HStack {
            RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.75)).frame(width: width, height: 6)
            Spacer()
            Circle().fill(theme.accent(for: style)).frame(width: 14, height: 14)
        }
        .padding(10)
        .surface(radius: 12, style: style)
    }
}
