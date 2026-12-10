import SwiftUI

struct Lesson: Identifiable, Hashable {
    let id = UUID()
    let subject: String
    let teacher: String
    let room: String
    let start: String
    let end: String
    var mark: Int? = nil
    var homework: String? = nil
}

struct Mark: Identifiable, Hashable {
    let id = UUID()
    let value: Int
    let date: String
    let weight: Int
}

struct SubjectMarks: Identifiable, Hashable {
    let id = UUID()
    let subject: String
    let icon: String
    let marks: [Mark]

    var average: Double {
        let w = marks.reduce(0) { $0 + $1.weight }
        guard w > 0 else { return 0 }
        return Double(marks.reduce(0) { $0 + $1.value * $1.weight }) / Double(w)
    }
}

struct HomeworkItem: Identifiable, Hashable {
    let id = UUID()
    let subject: String
    let text: String
    let due: String
    var done = false
}

extension Int {
    var markColor: Color {
        switch self {
        case 5: .green
        case 4: .mint
        case 3: .orange
        default: .red
        }
    }
}

extension Lesson {
    var details: String {
        [teacher, room.isEmpty ? "" : "каб. \(room)"]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }
}
