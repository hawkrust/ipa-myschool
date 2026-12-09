import SwiftUI

struct ScheduleView: View {
    @Environment(DiaryStore.self) private var store
    @State private var selected = Calendar.current.startOfDay(for: .now)
    @State private var lessons: [Lesson] = []

    private var days: [Date] {
        let today = Calendar.current.startOfDay(for: .now)
        return (-3...10).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    dayStrip
                    ForEach(lessons) { LessonCard(lesson: $0) }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .background(AuroraBackground())
            .navigationTitle("Расписание")
            .task(id: selected) { lessons = await store.lessons(on: selected) }
        }
    }

    private var dayStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(days, id: \.self) { day in
                    let isSel = Calendar.current.isDate(day, inSameDayAs: selected)
                    Button { withAnimation(.snappy) { selected = day } } label: {
                        VStack(spacing: 4) {
                            Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                                .font(.caption2.weight(.semibold)).opacity(0.7)
                            Text(day.formatted(.dateTime.day()))
                                .font(.title3.weight(.bold).monospacedDigit())
                        }
                        .frame(width: 54, height: 66)
                        .glass(cornerRadius: 20, tint: isSel ? .indigo : nil)
                        .opacity(isSel ? 1 : 0.75)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct LessonCard: View {
    let lesson: Lesson
    var body: some View {
        HStack(spacing: 14) {
            VStack(spacing: 2) {
                Text(lesson.start).font(.subheadline.weight(.semibold).monospacedDigit())
                Text(lesson.end).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            .frame(width: 52)

            VStack(alignment: .leading, spacing: 4) {
                Text(lesson.subject).font(.headline)
                Text("\(lesson.teacher) · каб. \(lesson.room)")
                    .font(.footnote).foregroundStyle(.secondary)
                if let hw = lesson.homework {
                    Label(hw, systemImage: "pencil.line")
                        .font(.footnote).foregroundStyle(.cyan).padding(.top, 2)
                }
            }
            Spacer(minLength: 0)
            if let m = lesson.mark { MarkBadge(value: m) }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glass()
    }
}
