import Foundation

enum DiaryError: LocalizedError {
    case notImplemented, http(Int)
    var errorDescription: String? {
        switch self {
        case .notImplemented: "Эндпоинт ещё не подключён"
        case .http(let c): "Ошибка сервера: \(c)"
        }
    }
}

protocol DiaryService: Sendable {
    func lessons(on date: Date) async throws -> [Lesson]
    func marks() async throws -> [SubjectMarks]
    func homework() async throws -> [HomeworkItem]
}

/// Реальный клиент. Принимает ГОТОВЫЙ токен: логин и пароль от Госуслуг
/// в приложение вводить не нужно. Токен получите отдельно (например, через
/// OctoDiary-py) и храните в Keychain.
/// Адреса и модели ответов возьмите из исходников OctoDiary-py / OctoDiary-kt.
struct LiveDiaryService: DiaryService {
    var token: String
    var baseURL = URL(string: "https://REPLACE-WITH-API-HOST")!

    private func get<T: Decodable>(_ path: String, _ type: T.Type) async throws -> T {
        var req = URLRequest(url: baseURL.appending(path: path))
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let code = (resp as? HTTPURLResponse)?.statusCode, !(200..<300).contains(code) {
            throw DiaryError.http(code)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func lessons(on date: Date) async throws -> [Lesson] { throw DiaryError.notImplemented }
    func marks() async throws -> [SubjectMarks] { throw DiaryError.notImplemented }
    func homework() async throws -> [HomeworkItem] { throw DiaryError.notImplemented }
}

struct MockDiaryService: DiaryService {
    func lessons(on date: Date) async throws -> [Lesson] {
        [
            Lesson(subject: "Алгебра", teacher: "Иванова О. П.", room: "312", start: "08:30", end: "09:15", mark: 5, homework: "№ 214–218"),
            Lesson(subject: "Физика", teacher: "Смирнов А. В.", room: "204", start: "09:30", end: "10:15", homework: "§ 24, вопросы"),
            Lesson(subject: "Литература", teacher: "Кузнецова Е. Н.", room: "118", start: "10:35", end: "11:20", mark: 4),
            Lesson(subject: "Английский язык", teacher: "Петрова М. С.", room: "221", start: "11:40", end: "12:25", homework: "Unit 6, упр. 3"),
            Lesson(subject: "Информатика", teacher: "Орлов Д. И.", room: "305", start: "12:45", end: "13:30"),
        ]
    }

    func marks() async throws -> [SubjectMarks] {
        [
            SubjectMarks(subject: "Алгебра", icon: "function", marks: [Mark(value: 5, date: "05.12", weight: 2), Mark(value: 4, date: "28.11", weight: 1), Mark(value: 5, date: "21.11", weight: 3)]),
            SubjectMarks(subject: "Физика", icon: "atom", marks: [Mark(value: 4, date: "03.12", weight: 2), Mark(value: 3, date: "25.11", weight: 1)]),
            SubjectMarks(subject: "Литература", icon: "book.closed", marks: [Mark(value: 4, date: "08.12", weight: 1), Mark(value: 5, date: "30.11", weight: 2)]),
            SubjectMarks(subject: "Английский язык", icon: "globe", marks: [Mark(value: 5, date: "02.12", weight: 2), Mark(value: 5, date: "18.11", weight: 1)]),
        ]
    }

    func homework() async throws -> [HomeworkItem] {
        [
            HomeworkItem(subject: "Алгебра", text: "№ 214–218", due: "Завтра"),
            HomeworkItem(subject: "Физика", text: "§ 24, ответить на вопросы", due: "Завтра"),
            HomeworkItem(subject: "Английский язык", text: "Unit 6, упр. 3", due: "Пт, 11 дек"),
        ]
    }
}
