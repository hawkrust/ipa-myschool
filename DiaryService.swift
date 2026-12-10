import Foundation

enum DiaryError: LocalizedError {
    case notImplemented, badURL, noStudent
    case http(Int, String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .notImplemented: "Эндпоинт ещё не подключён"
        case .badURL: "Неверный адрес запроса"
        case .noStudent: "В профиле нет ученика (вход под аккаунтом ученика пока не поддержан)"
        case .http(let code, let body):
            (code == 401 || code == 403 ? "Токен не принят (\(code)). " : "Ошибка сервера \(code). ") + body
        case .decoding(let m): "Не удалось разобрать ответ: \(m)"
        }
    }
}

protocol DiaryService: Sendable {
    func lessons(on date: Date) async throws -> [Lesson]
    func marks() async throws -> [SubjectMarks]
    func homework() async throws -> [HomeworkItem]
}

/// Моя школа МО. Адреса из NetworkService.BaseUrl и интерфейсов в OctoDiary-kt.
/// Для запросов профиля есть два кандидата: первый получен по коду (хост authedu),
/// второй по таблице из api.md. Берётся первый, который ответил.
enum MESConfig {
    static let eventsBase = "https://authedu.mosreg.ru"
    static let familyPrefixes = [
        "https://authedu.mosreg.ru/api/family/mobile/v1",
        "https://api.myschool.mosreg.ru/family/mobile/v1",
    ]
    static let subsystem = "familymp"
    static let clientType = "diary-mobile"
    static let role = "student"
}

// MARK: - Мягкий разбор JSON (для полей с неизвестной структурой)

enum JSON: Decodable {
    case string(String), number(Double), bool(Bool), array([JSON]), object([String: JSON]), null

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let d = try? c.decode(Double.self) { self = .number(d) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSON].self) { self = .array(a) }
        else if let o = try? c.decode([String: JSON].self) { self = .object(o) }
        else { self = .null }
    }

    func strings(forKeys keys: Set<String>) -> [String] {
        switch self {
        case .object(let o):
            var out: [String] = []
            for key in o.keys.sorted() {
                guard let v = o[key] else { continue }
                if keys.contains(key), case .string(let s) = v, !s.isEmpty { out.append(s) }
                else { out += v.strings(forKeys: keys) }
            }
            return out
        case .array(let a): return a.flatMap { $0.strings(forKeys: keys) }
        default: return []
        }
    }

    var text: String? { if case .string(let s) = self { return s } else { return nil } }
    var isNull: Bool { if case .null = self { return true } else { return false } }
}

// MARK: - DTO

private struct ProfileDTO: Decodable {
    struct Child: Decodable {
        let id: Int
        let contingentGuid: String?
    }
    let children: [Child]
}

private struct EventsDTO: Decodable { let response: [EventDTO] }

private struct EventDTO: Decodable {
    struct MarkDTO: Decodable {
        let value: String?
        let weight: Int?
    }
    let startAt: String
    let finishAt: String?
    let subjectName: String?
    let lessonName: String?
    let title: String?
    let roomNumber: String?
    let roomName: String?
    let place: String?
    let cancelled: Bool?
    let authorName: JSON?
    let marks: [MarkDTO]?
    let homework: JSON?

    var name: String { subjectName ?? lessonName ?? title ?? "Событие" }
}

// MARK: - Реальный клиент

/// Принимает готовый токен. Логин и пароль Госуслуг в приложение не вводятся.
struct LiveDiaryService: DiaryService {
    var token: String

    private var familyHeaders: [String: String] {
        ["auth-token": token,
         "Authorization": "Bearer \(token)",
         "X-Mes-Subsystem": MESConfig.subsystem]
    }
    private var eventsHeaders: [String: String] {
        ["Authorization": "Bearer \(token)",
         "X-Mes-Subsystem": MESConfig.subsystem,
         "X-Mes-Role": MESConfig.role,
         "Client-Type": MESConfig.clientType]
    }

    private func send<T: Decodable>(_ type: T.Type, base: String, path: String,
                                    query: [String: String] = [:],
                                    headers: [String: String]) async throws -> T {
        guard var comps = URLComponents(string: base + path) else { throw DiaryError.badURL }
        if !query.isEmpty {
            comps.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps.url else { throw DiaryError.badURL }
        var req = URLRequest(url: url)
        req.timeoutInterval = 20
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let code = (resp as? HTTPURLResponse)?.statusCode, !(200..<300).contains(code) {
            throw DiaryError.http(code, String(data: data.prefix(140), encoding: .utf8) ?? "")
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do { return try decoder.decode(T.self, from: data) }
        catch { throw DiaryError.decoding(String(String(describing: error).prefix(200))) }
    }

    private func profile() async throws -> ProfileDTO {
        var lastError: Error = DiaryError.badURL
        for prefix in MESConfig.familyPrefixes {
            do {
                return try await send(ProfileDTO.self, base: prefix, path: "/profile", headers: familyHeaders)
            } catch {
                if case DiaryError.http(let code, _) = error, code == 401 || code == 403 { throw error }
                lastError = error
            }
        }
        throw lastError
    }

    /// person_ids для календаря берётся из contingent_guid ребёнка: это предположение.
    private func student() async throws -> (id: Int, guid: String) {
        let p = try await profile()
        guard let c = p.children.first else { throw DiaryError.noStudent }
        return (c.id, c.contingentGuid ?? "")
    }

    private func events(from: Date, to: Date, expand: String) async throws -> [EventDTO] {
        let s = try await student()
        let r = try await send(EventsDTO.self, base: MESConfig.eventsBase,
                               path: "/api/eventcalendar/v1/api/events",
                               query: ["person_ids": s.guid,
                                       "begin_date": Self.iso(from),
                                       "end_date": Self.iso(to),
                                       "expand": expand],
                               headers: eventsHeaders)
        return r.response.sorted { $0.startAt < $1.startAt }
    }

    // MARK: DiaryService

    func lessons(on date: Date) async throws -> [Lesson] {
        try await events(from: date, to: date, expand: "homework,marks")
            .filter { $0.cancelled != true }
            .map { e in
                Lesson(subject: e.name,
                       teacher: e.authorName?.text ?? "",
                       room: e.roomNumber ?? e.roomName ?? e.place ?? "",
                       start: Self.time(e.startAt),
                       end: Self.time(e.finishAt ?? ""),
                       mark: e.marks?.compactMap { $0.value.flatMap { Int($0) } }.first,
                       homework: Self.homeworkText(e.homework))
            }
    }

    func marks() async throws -> [SubjectMarks] {
        let now = Date()
        let from = Calendar.current.date(byAdding: .day, value: -60, to: now) ?? now
        let evs = try await events(from: from, to: now, expand: "marks").reversed()
        var bySubject: [String: [Mark]] = [:]
        for e in evs {
            for m in e.marks ?? [] {
                guard let v = m.value.flatMap({ Int($0) }), (2...5).contains(v) else { continue }
                bySubject[e.name, default: []].append(
                    Mark(value: v, date: Self.shortDay(e.startAt), weight: max(m.weight ?? 1, 1)))
            }
        }
        return bySubject.keys.sorted().map {
            SubjectMarks(subject: $0, icon: Self.icon(for: $0), marks: bySubject[$0] ?? [])
        }
    }

    func homework() async throws -> [HomeworkItem] {
        let now = Date()
        let to = Calendar.current.date(byAdding: .day, value: 14, to: now) ?? now
        return try await events(from: now, to: to, expand: "homework").compactMap { e in
            guard let text = Self.homeworkText(e.homework) else { return nil }
            return HomeworkItem(subject: e.name, text: text, due: Self.dueLabel(e.startAt))
        }
    }

    // MARK: Помощники

    private static func iso(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
    private static func time(_ s: String) -> String {
        guard let r = s.range(of: #"\d{1,2}:\d{2}"#, options: .regularExpression) else { return "" }
        return String(s[r])
    }
    private static func dayString(_ s: String) -> String? {
        guard let r = s.range(of: #"\d{4}-\d{2}-\d{2}"#, options: .regularExpression) else { return nil }
        return String(s[r])
    }
    private static func shortDay(_ s: String) -> String {
        guard let d = dayString(s) else { return "" }
        let p = d.split(separator: "-")
        return p.count == 3 ? "\(p[2]).\(p[1])" : d
    }
    private static func dueLabel(_ s: String) -> String {
        guard let d = dayString(s) else { return "" }
        if d == iso(Date()) { return "Сегодня" }
        if let t = Calendar.current.date(byAdding: .day, value: 1, to: Date()), d == iso(t) { return "Завтра" }
        return shortDay(s)
    }
    /// Структура поля homework мне неизвестна, поэтому текст ищется по типичным ключам.
    private static func homeworkText(_ j: JSON?) -> String? {
        guard let j, !j.isNull else { return nil }
        let parts = j.strings(forKeys: ["description", "descriptions", "text"])
        return parts.isEmpty ? "Есть задание" : parts.joined(separator: "\n")
    }
    private static func icon(for subject: String) -> String {
        let s = subject.lowercased()
        if s.contains("алгебр") || s.contains("геометр") || s.contains("матем") { return "function" }
        if s.contains("физик") { return "atom" }
        if s.contains("хими") { return "flask" }
        if s.contains("биолог") { return "leaf" }
        if s.contains("англ") || s.contains("язык") { return "globe" }
        if s.contains("литер") { return "book.closed" }
        if s.contains("информ") { return "desktopcomputer" }
        if s.contains("истор") || s.contains("общест") { return "building.columns" }
        if s.contains("географ") { return "map" }
        if s.contains("физкульт") || s.contains("физическ") { return "figure.run" }
        return "book"
    }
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
