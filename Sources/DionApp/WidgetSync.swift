#if canImport(SwiftUI)
import Foundation
import WidgetKit
import DionCore

/// Keeps a copy of the data in the app group folder for the home-screen widget and tells it to refresh.
@MainActor
final class WidgetSync {
    private var pending: Task<Void, Never>?

    /// Debounced like notifications, so typing a note doesn't rewrite the file on every keystroke.
    func update(_ data: AppData) {
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await Self.write(data)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private nonisolated static func write(_ data: AppData) async {
        // Without the app group (e.g. entitlements missing) the widget just shows "Open DionOS".
        guard let url = SharedContainer.fileURL else { return }
        try? Storage(fileURL: url).save(data)
    }
}
#endif
