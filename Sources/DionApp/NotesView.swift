#if canImport(SwiftUI)
import SwiftUI
import DionCore
import DionTheme

/// Navigation value for opening a note (distinct from a subject's UUID).
struct NoteRoute: Hashable {
    let id: UUID
}

struct NotesView: View {
    @Environment(AppStore.self) private var store
    @State private var path: [NoteRoute] = []
    @State private var query = ""
    @State private var filter: NoteFilter = .all

    /// Falls back to all notes if the filtered subject was deleted.
    private var activeFilter: NoteFilter {
        if case .subject(let id) = filter, !store.data.subjects.contains(where: { $0.id == id }) {
            return .all
        }
        return filter
    }

    /// Teal→lime for all notes; a subject's own color when filtered to it.
    private var activeFilterColors: [Color] {
        if case .subject(let id) = activeFilter { return Theme.subjectWash(subjectColor(store.colorIndex(for: id))) }
        return Theme.notesWash
    }

    private var title: String {
        switch activeFilter {
        case .all: "Notes"
        case .unfiled: "Other notes"
        case .subject(let id): store.subjectName(for: id) ?? "Notes"
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            let notes = store.data.notes(matching: query, filter: activeFilter)
            List {
                ForEach(notes) { note in
                    let color = note.subjectID.map { subjectColor(store.colorIndex(for: $0)) }
                    NavigationLink(value: NoteRoute(id: note.id)) {
                        NoteRow(note: note, subjectName: store.subjectName(for: note.subjectID), color: color)
                    }
                    .tintedRow(color ?? Theme.notesWash[0])
                }
                .onDelete { offsets in store.deleteNotes(offsets.map { notes[$0].id }) }
            }
            .overlay {
                if notes.isEmpty {
                    if store.data.notes.isEmpty {
                        ContentUnavailableView("No notes", systemImage: "note.text",
                                               description: Text("Tap the pencil to write one."))
                    } else if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                        ContentUnavailableView.search(text: query)
                    } else {
                        ContentUnavailableView("No notes here", systemImage: "note.text",
                                               description: Text("Tap the pencil to write one."))
                    }
                }
            }
            .washBackground(activeFilterColors)
            .searchable(text: $query)
            .navigationTitle(title)
            .navigationDestination(for: NoteRoute.self) { NoteEditorView(noteID: $0.id) }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Show", selection: $filter) {
                            Text("All notes").tag(NoteFilter.all)
                            Text("Without subject").tag(NoteFilter.unfiled)
                            ForEach(store.data.subjects) { subject in
                                Text(subject.name).tag(NoteFilter.subject(subject.id))
                            }
                        }
                    } label: {
                        Image(systemName: activeFilter == .all
                              ? "line.3.horizontal.decrease.circle"
                              : "line.3.horizontal.decrease.circle.fill")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        // A new note goes to the subject being shown.
                        var subjectID: UUID?
                        if case .subject(let id) = activeFilter { subjectID = id }
                        path.append(NoteRoute(id: store.addNote(subjectID: subjectID)))
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
        }
    }
}

struct NoteRow: View {
    let note: Note
    var subjectName: String?
    /// The linked subject's color, shown as a bar on the left.
    var color: Color?

    /// First line with text, without Markdown markers.
    private var preview: String? {
        note.body.split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("```") }
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "#>-*+ ")) }
            .map { $0.replacingOccurrences(of: "[ ] ", with: "").replacingOccurrences(of: "[x] ", with: "") }
    }

    var body: some View {
        HStack(spacing: 10) {
            if let color {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 4)
            }
            details
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(note.title.isEmpty ? "Untitled" : note.title)
            if let preview, !preview.isEmpty {
                Text(preview)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text([subjectName, note.sortDate.dateLabel].compactMap { $0 }.joined(separator: " · "))
                .font(.caption2)
                .foregroundStyle(.secondary)
            if !note.tags.isEmpty {
                HStack(spacing: 4) {
                    ForEach(note.tags.prefix(4), id: \.self) { tag in
                        Text("#\(tag)")
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .foregroundStyle(color ?? Theme.teal)
                            .background((color ?? Theme.teal).opacity(0.15), in: Capsule())
                    }
                }
            }
        }
    }
}

struct NoteEditorView: View {
    @Environment(AppStore.self) private var store
    let noteID: UUID
    @State private var tagsText = ""
    @State private var isPreviewing = false
    @State private var didChooseMode = false

    var body: some View {
        @Bindable var store = store
        if let i = store.data.notes.firstIndex(where: { $0.id == noteID }) {
            let note = store.data.notes[i]
            Group {
                if isPreviewing {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(note.title.isEmpty ? "Untitled" : note.title)
                                .font(.title.bold())
                            Text(([store.subjectName(for: note.subjectID), note.sortDate.dateLabel]
                                  + note.tags.map { "#\($0)" }).compactMap { $0 }.joined(separator: " · "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if note.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Text("Empty note. Tap Edit to write.").foregroundStyle(.secondary)
                            } else {
                                MarkdownView(text: note.body) { line in
                                    store.toggleTask(inNote: noteID, line: line)
                                }
                            }
                        }
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .background {
                        WashBackground(colors: note.subjectID.map { Theme.subjectWash(subjectColor(store.colorIndex(for: $0))) }
                                       ?? Theme.notesWash)
                    }
                } else {
                    Form {
                        TextField("Title", text: $store.data.notes[i].title)
                        Picker("Subject", selection: $store.data.notes[i].subjectID) {
                            Text("None").tag(UUID?.none)
                            ForEach(store.data.subjects) { subject in
                                Text(subject.name).tag(Optional(subject.id))
                            }
                        }
                        TextField("Tags, comma separated", text: $tagsText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Section {
                            TextEditor(text: $store.data.notes[i].body)
                                .frame(minHeight: 300)
                        } footer: {
                            Text("Markdown: # Heading, - list, 1. list, - [ ] checklist, **bold**, *italic*, `code`, ``` code block, > quote")
                        }
                    }
                    .onAppear { tagsText = store.data.notes[i].tags.joined(separator: ", ") }
                }
            }
            .navigationTitle(isPreviewing ? "" : "Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button(isPreviewing ? "Edit" : "Preview") { isPreviewing.toggle() }
            }
            .task {
                // Existing notes open ready to read, new ones ready to write.
                guard !didChooseMode else { return }
                didChooseMode = true
                isPreviewing = !note.body.isEmpty
            }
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
                   note.body.isEmpty, note.tags.isEmpty, note.title.isEmpty || note.isClassNote {
                    // Class notes come with a title, so an untouched one is empty too.
                    store.deleteNotes([noteID])
                }
            }
        } else {
            ContentUnavailableView("Note not found", systemImage: "questionmark")
        }
    }
}

/// A note opened as a sheet (from a class in Today).
struct NoteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let noteID: UUID

    var body: some View {
        NavigationStack {
            NoteEditorView(noteID: noteID)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}
#endif
