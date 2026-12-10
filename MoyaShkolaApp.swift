import SwiftUI

@main
struct MoyaShkolaApp: App {
    @State private var theme = ThemeStore()
    @State private var auth = AuthStore()
    @State private var store = DiaryStore(service: MockDiaryService())

    var body: some Scene {
        WindowGroup {
            Group {
                if auth.state == .loggedOut { LoginView() } else { RootView() }
            }
            .environment(theme)
            .environment(auth)
            .environment(store)
            .preferredColorScheme(.dark)
            .fontDesign(theme.style.fontDesign)
            .tint(theme.accent)
            .task(id: auth.state) { store.configure(for: auth) }
            .onChange(of: theme.style) { theme.save() }
            .onChange(of: theme.accentIndex) { theme.save() }
        }
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case schedule, grades, homework, settings
    var id: String { rawValue }
    var title: String {
        switch self {
        case .schedule: "Расписание"
        case .grades: "Оценки"
        case .homework: "Задания"
        case .settings: "Настройки"
        }
    }
    var icon: String {
        switch self {
        case .schedule: "calendar"
        case .grades: "star.fill"
        case .homework: "checklist"
        case .settings: "slider.horizontal.3"
        }
    }
}

struct RootView: View {
    @State private var tab: AppTab = .schedule

    var body: some View {
        ZStack {
            switch tab {
            case .schedule: ScheduleView()
            case .grades: GradesView()
            case .homework: HomeworkView()
            case .settings: SettingsView()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { AppTabBar(selection: $tab) }
    }
}

struct AppTabBar: View {
    @Environment(ThemeStore.self) private var theme
    @Binding var selection: AppTab

    var body: some View {
        switch theme.style {
        case .liquidGlass: glassBar
        case .material3: materialBar
        case .nothing: nothingBar
        }
    }

    private func select(_ t: AppTab) { withAnimation(.snappy) { selection = t } }

    private var glassBar: some View {
        HStack(spacing: 4) {
            ForEach(AppTab.allCases) { t in
                let on = selection == t
                Button { select(t) } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.icon).font(.system(size: 19, weight: .semibold))
                        Text(t.title).font(.caption2)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background { if on { Capsule().fill(Color.white.opacity(0.14)) } }
                    .foregroundStyle(on ? Color.white : Color.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .surface(radius: 30)
        .padding(.horizontal, 16).padding(.bottom, 4)
    }

    private var materialBar: some View {
        let p = theme.m3
        return HStack {
            ForEach(AppTab.allCases) { t in
                let on = selection == t
                Button { select(t) } label: {
                    VStack(spacing: 4) {
                        Image(systemName: t.icon).font(.system(size: 20))
                            .frame(width: 64, height: 32)
                            .background(on ? p.secondaryContainer : Color.clear, in: Capsule())
                        Text(t.title).font(.caption.weight(on ? .bold : .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(on ? p.onContainer : p.onSurfaceVariant)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 12).padding(.bottom, 8)
        .background(p.container.ignoresSafeArea(edges: .bottom))
    }

    private var nothingBar: some View {
        HStack {
            ForEach(AppTab.allCases) { t in
                let on = selection == t
                Button { select(t) } label: {
                    VStack(spacing: 5) {
                        Circle().fill(on ? ThemeStore.nothingRed : Color.clear).frame(width: 5, height: 5)
                        Image(systemName: t.icon).font(.system(size: 18))
                        Text(t.title.uppercased()).font(.system(size: 9, weight: .medium, design: .monospaced))
                    }
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(on ? Color.white : Color.white.opacity(0.45))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 8).padding(.bottom, 6)
        .background(Color.black.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.18)).frame(height: 1) }
    }
}
