import SwiftUI

struct GradesView: View {
    @Environment(DiaryStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 4) {
                        Text("Средний балл").font(.subheadline).foregroundStyle(.secondary)
                        Text(store.overallAverage.formatted(.number.precision(.fractionLength(2))))
                            .font(.system(size: 56, weight: .bold))
                            .contentTransition(.numericText())
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 24)
                    .surface(radius: 32, emphasized: true)

                    if let e = store.errorMessage { ErrorBanner(text: e) }
                    ForEach(store.subjects) { SubjectRow(subject: $0) }
                }
                .padding(.horizontal).padding(.bottom, 24)
            }
            .background(AppBackground())
            .navigationTitle("Оценки")
            .task { await store.reload() }
            .refreshable { await store.reload() }
        }
    }
}

struct SubjectRow: View {
    let subject: SubjectMarks
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: subject.icon).font(.title3).frame(width: 28)
                Text(subject.subject).font(.headline)
                Spacer()
                Text(subject.average.formatted(.number.precision(.fractionLength(2))))
                    .font(.title3.weight(.bold).monospacedDigit())
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(subject.marks) { m in
                        VStack(spacing: 4) {
                            MarkBadge(value: m.value, size: 40)
                            Text(m.date).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .padding(16)
        .surface()
    }
}
