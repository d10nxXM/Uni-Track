import Foundation

/// The app group folder shared by the app and the widget. The app writes a copy of its data there.
public enum SharedContainer {
    /// The group in the entitlements files. xtool registers it as `group.XTL-<id>.com.dion.DionOS`.
    public static let baseGroupID = "group.com.dion.DionOS"
    public static let fileName = "widget.json"

    /// Group IDs to try, most likely first. When xtool signs the app it prefixes the bundle ID
    /// and the group with the same `XTL-<id>.`, so the group can be worked out from the bundle ID
    /// (works from the app and from the widget, whose bundle ID has the same prefix).
    public static func groupIDs(bundleID: String?) -> [String] {
        var ids: [String] = []
        if let first = bundleID?.split(separator: ".").first, first.hasPrefix("XTL-") {
            ids.append("group.\(first).\(baseGroupID.dropFirst("group.".count))")
        }
        ids.append(baseGroupID)
        return ids
    }

    #if canImport(Darwin)
    /// The shared file, or nil when the app group isn't available (e.g. entitlements missing).
    public static var fileURL: URL? {
        for id in groupIDs(bundleID: Bundle.main.bundleIdentifier) {
            if let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id) {
                return dir.appending(path: fileName)
            }
        }
        return nil
    }
    #endif
}
