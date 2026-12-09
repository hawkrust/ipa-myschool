import SwiftUI

struct HomeworkView: View {
    @Environment(DiaryStore.self) private var store

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach($store.homework) { $item in
                        Button { withAnimation(.snappy) { item.done.toggle() } } label: {
                            HStack(spacing: 14) {
                                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                    .font(.title2).foregroundStyle(item.done ? .green : .secondary)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.subject).font(.headline)
                                    Text(item.text).font(.subheadline).foregroundStyle(.secondary)
                                }
                                .strikethrough(item.done)
                                Spacer()
                                Text(item.due).font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10).padding(.vertical, 5)
                                    .glass(cornerRadius: 12)
                            }
                            .padding(16)
                            .glass()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal).padding(.bottom, 24)
            }
            .background(AuroraBackground())
            .navigationTitle("Задания")
            .task { await store.reload() }
        }
    }
}

struct ProfileView: View {
    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Image(systemName: "person.fill").font(.system(size: 44))
                    .frame(width: 96, height: 96).glass(cornerRadius: 48, tint: .purple)
                Text("Ученик").font(.title2.weight(.semibold))
                Text("Демо-режим").foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AuroraBackground())
            .navigationTitle("Профиль")
        }
    }
}
