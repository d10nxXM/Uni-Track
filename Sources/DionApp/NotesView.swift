#if canImport(SwiftUI)
import SwiftUI
import DionCore

struct NotesView: View {
    @Environment(AppStore.self) private var store
    @State private var path: [UUID] = []
    @State private var query = ""

    private var notes: [Note] {
        let sorted = store.data.notes.sorted { $0.createdAt > $1.createdAt }
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return sorted }
        return sorted.filter { note in
            note.title.localizedCaseInsensitiveContains(q)
                || note.body.localizedCaseInsensitiveContains(q)
                || note.tags.contains { $0.localizedCaseInsensitiveContains(q) }
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                let notes = notes
                ForEach(notes) { note in
                    NavigationLink(value: note.id) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.title.isEmpty ? "Untitled" : note.title)
                            if let firstLine = note.body.split(separator: "\n").first {
                                Text(firstLine)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            if !note.tags.isEmpty {
                                Text(note.tags.map { "#\($0)" }.joined(separator: " "))
                                    .font(.caption2)
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                }
                .onDelete { offsets in store.deleteNotes(offsets.map { notes[$0].id }) }
            }
            .overlay {
                if store.data.notes.isEmpty {
                    ContentUnavailableView("No notes", systemImage: "note.text",
                                           description: Text("Tap + to write one."))
                }
            }
            .searchable(text: $query)
            .navigationTitle("Notes")
            .navigationDestination(for: UUID.self) { NoteEditorView(noteID: $0) }
            .toolbar {
                Button {
                    path.append(store.addNote())
                } label: {
                    Image(systemName: "square.and.pencil")
                }
            }
        }
    }
}

struct NoteEditorView: View {
    @Environment(AppStore.self) private var store
    let noteID: UUID
    @State private var tagsText = ""

    var body: some View {
        @Bindable var store = store
        if let i = store.data.notes.firstIndex(where: { $0.id == noteID }) {
            Form {
                TextField("Title", text: $store.data.notes[i].title)
                TextField("Tags, comma separated", text: $tagsText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextEditor(text: $store.data.notes[i].body)
                    .frame(minHeight: 300)
            }
            .navigationTitle("Note")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { tagsText = store.data.notes[i].tags.joined(separator: ", ") }
            .onChange(of: tagsText) {
                let tags = tagsText.split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                if let j = store.data.notes.firstIndex(where: { $0.id == noteID }),
                   store.data.notes[j].tags != tags {
                    store.data.notes[j].tags = tags
                }
            }
            .onDisappear {
                // Throw away notes that were opened but never written.
                if let note = store.data.notes.first(where: { $0.id == noteID }),
                   note.title.isEmpty, note.body.isEmpty, note.tags.isEmpty {
                    store.deleteNotes([noteID])
                }
            }
        } else {
            ContentUnavailableView("Note not found", systemImage: "questionmark")
        }
    }
}
#endif
