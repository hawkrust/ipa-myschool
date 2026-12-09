import SwiftUI

@main
struct MoyaShkolaApp: App {
    // Сейчас работает на демо-данных. Для реального API замените на
    // LiveDiaryService(token: ...), см. DiaryService.swift
    @State private var store = DiaryStore(service: MockDiaryService())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            Tab("Расписание", systemImage: "calendar") { ScheduleView() }
            Tab("Оценки", systemImage: "star.fill") { GradesView() }
            Tab("Задания", systemImage: "checklist") { HomeworkView() }
            Tab("Профиль", systemImage: "person.crop.circle") { ProfileView() }
        }
        .tint(.white)
    }
}
