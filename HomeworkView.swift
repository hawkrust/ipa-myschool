import SwiftUI

struct HomeworkView: View {
    @Environment(DiaryStore.self) private var store

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if let e = store.errorMessage { ErrorBanner(text: e) }
                    ForEach($store.homework) { $item in
                        Button { withAnimation(.snappy) { item.done.toggle() } } label: {
                            HStack(spacing: 14) {
                                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                    .font(.title2).foregroundStyle(item.done ? Color.green : Color.secondary)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.subject).font(.headline)
                                    Text(item.text).font(.subheadline).foregroundStyle(.secondary)
                                }
                                .strikethrough(item.done)
                                Spacer()
                                Text(item.due).font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .surface(radius: 12)
                            }
                            .padding(16)
                            .surface()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal).padding(.bottom, 24)
            }
            .background(AppBackground())
            .navigationTitle("Задания")
            .task { await store.reload() }
        }
    }
}
