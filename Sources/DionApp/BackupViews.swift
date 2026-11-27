#if canImport(SwiftUI)
import SwiftUI
import UniformTypeIdentifiers
import DionCore
import DionTheme

/// A DionOS backup as a JSON file for the system file exporter.
struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Export and import of all data, at the bottom of the Uni tab.
struct BackupSection: View {
    @Environment(AppStore.self) private var store
    @AppStorage("lastBackupExport") private var lastExport: Double = 0

    @State private var exportDocument: BackupDocument?
    @State private var showingImporter = false
    @State private var pendingImport: AppData?
    @State private var message: String?

    private var lastExportText: String {
        lastExport == 0 ? "never" : Date(timeIntervalSince1970: lastExport).dateLabel
    }

    var body: some View {
        Section {
            Button("Export backup", systemImage: "square.and.arrow.up") {
                do {
                    exportDocument = BackupDocument(data: try store.exportBackup())
                } catch {
                    message = "Couldn't create the backup: \(error.localizedDescription)"
                }
            }
            Button("Import backup", systemImage: "square.and.arrow.down") { showingImporter = true }
        } header: {
            SectionTitle("Backup", symbol: "externaldrive.fill", color: .blue)
        } footer: {
            Text("Saves everything (subjects, notes, plans, habits…) to one file in Files or iCloud Drive. Last export: \(lastExportText).")
        }
        .fileExporter(isPresented: Binding(get: { exportDocument != nil }, set: { if !$0 { exportDocument = nil } }),
                      document: exportDocument, contentType: .json,
                      defaultFilename: Backup.fileName()) { result in
            switch result {
            case .success:
                lastExport = Date().timeIntervalSince1970
                Haptics.success()
                message = "Backup saved."
            case .failure(let error):
                message = "Couldn't save the backup: \(error.localizedDescription)"
            }
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                pendingImport = try Backup.read(Data(contentsOf: url))
            } catch {
                message = "Couldn't read the backup: \(error.localizedDescription)"
            }
        }
        .confirmationDialog("Replace all data with this backup?",
                            isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } }),
                            titleVisibility: .visible,
                            presenting: pendingImport) { imported in
            Button("Replace", role: .destructive) {
                store.importBackup(imported)
                Haptics.success()
                message = "Backup imported."
            }
        } message: { imported in
            Text("Backup contains: \(Backup.summary(of: imported)).\nYour current data is replaced, a copy is kept on the phone.")
        }
        .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        }
    }
}
#endif
