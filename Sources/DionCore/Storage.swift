import Foundation

public struct Storage: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    public func load() throws -> AppData {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return AppData() }
        return try Self.decode(Data(contentsOf: fileURL))
    }

    public func save(_ appData: AppData) throws {
        let data = try Self.encode(appData)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    /// Copies the current file next to itself (e.g. before an import replaces it). Returns the copy's URL.
    @discardableResult
    public func backUpCurrentFile(suffix: String) throws -> URL? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        let name = fileURL.deletingPathExtension().lastPathComponent + "-" + suffix + ".json"
        let copy = fileURL.deletingLastPathComponent().appending(path: name)
        try? FileManager.default.removeItem(at: copy)
        try FileManager.default.copyItem(at: fileURL, to: copy)
        return copy
    }

    public static func encode(_ appData: AppData) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(appData)
    }

    public static func decode(_ data: Data) throws -> AppData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(AppData.self, from: data)
    }
}
