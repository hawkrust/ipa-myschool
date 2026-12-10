import SwiftUI
import Observation

@Observable
final class DiaryStore {
    var subjects: [SubjectMarks] = []
    var homework: [HomeworkItem] = []
    var errorMessage: String?

    private(set) var service: DiaryService
    init(service: DiaryService) { self.service = service }

    func configure(for auth: AuthStore) {
        switch auth.state {
        case .loggedIn: service = LiveDiaryService(token: auth.token ?? "")
        case .demo: service = MockDiaryService()
        case .loggedOut: break
        }
        errorMessage = nil
        subjects = []
        homework = []
    }

    func lessons(on date: Date) async -> [Lesson] {
        do { errorMessage = nil; return try await service.lessons(on: date) }
        catch { errorMessage = error.localizedDescription; return [] }
    }

    func reload() async {
        do {
            subjects = try await service.marks()
            homework = try await service.homework()
        } catch { errorMessage = error.localizedDescription }
    }

    var overallAverage: Double {
        let all = subjects.map(\.average).filter { $0 > 0 }
        return all.isEmpty ? 0 : all.reduce(0, +) / Double(all.count)
    }
}
