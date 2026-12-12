import AppKit
import SwiftUI

private struct InspectedLocation: Identifiable {
    let path: String
    var id: String { path }
}

@MainActor final class SweepState: ObservableObject {
    @Published var result = ScanResult()
    @Published var selected = Set<URL>()
    @Published var scanning = false
    @Published var cleaning = false
    @Published var cleanupProcessed = 0
    @Published var cleanupTotal = 0
    @Published var status = "Ready to scan your files."
    @Published var progress = ScanProgress(filesChecked: 0, folder: "Home")
    @Published var cleanupErrors: [String] = []
    @Published var searchResults: [SweepItem] = []
    @Published var searching = false
    @Published var searchProgress = ScanProgress(filesChecked: 0, folder: "Home")
    @Published var searchStatus = "Enter a name or minimum size, then search."
    private var cleanupTask: Task<Void, Never>?

    func scan() {
        guard !scanning && !cleaning else { return }
        scanning = true
        status = "Scanning your home folders…"
        progress = .init(filesChecked: 0, folder: "Home")
        selected.removeAll()
        Task.detached {
            let found = StorageScanner().scan { update in
                Task { @MainActor in self.progress = update }
            }
            await MainActor.run {
                self.result = found
                self.scanning = false
                self.status = "Scanned \(found.scannedFiles.formatted()) files. Sizes are estimates of files found, not guaranteed reclaimable space."
            }
        }
    }

    func trashSelected() {
        guard !scanning && !cleaning else { return }
        let items = result.selectableItems.filter { selected.contains($0.url) }
        guard !items.isEmpty else { return }
        cleaning = true
        cleanupProcessed = 0
        cleanupTotal = items.count
        cleanupErrors.removeAll()
        status = "Moving selected files to Trash…"
        cleanupTask = Task.detached {
            var moved = Set<URL>()
            var errors: [String] = []
            var errorCount = 0
            for (index, item) in items.enumerated() {
                if Task.isCancelled { break }
                if CleanupPolicy.isStillEligible(item) {
                    do {
                        var trashed: NSURL?
                        try FileManager.default.trashItem(at: item.url, resultingItemURL: &trashed)
                        moved.insert(item.url)
                    } catch {
                        errorCount += 1
                        if errors.count < 30 { errors.append("\(item.url.path): \(error.localizedDescription)") }
                    }
                } else {
                    errorCount += 1
                    if errors.count < 30 { errors.append("\(item.url.path): file changed or is no longer eligible") }
                }
                if (index + 1).isMultiple(of: 100) || index + 1 == items.count {
                    let processed = index + 1
                    await MainActor.run { self.cleanupProcessed = processed }
                }
            }
            let wasCancelled = Task.isCancelled
            await MainActor.run {
                self.result.items.removeAll { moved.contains($0.url) }
                self.result.selectableItems.removeAll { moved.contains($0.url) }
                for location in self.result.locationItems.keys {
                    self.result.locationItems[location]?.removeAll { moved.contains($0.url) }
                }
                self.selected.subtract(moved)
                self.cleanupErrors = errors
                self.cleaning = false
                self.cleanupTask = nil
                self.status = wasCancelled
                    ? "Stopped cleanup. Moved \(moved.count.formatted()) files to Trash before stopping. Scan again to refresh totals."
                    : errorCount == 0
                    ? "Moved \(moved.count.formatted()) files to Trash. Scan again to refresh totals."
                    : "Moved \(moved.count.formatted()) files; \(errorCount.formatted()) could not be moved. Review details in Scan coverage."
            }
        }
    }

    func stopCleanup() { cleanupTask?.cancel() }

    func search(name: String, minimumBytes: Int64, rootPath: String?, category: SweepCategory?) {
        guard !searching && !scanning && !cleaning else { return }
        searching = true
        searchResults = []
        searchProgress = .init(filesChecked: 0, folder: rootPath.map { "~/" + $0 } ?? "Home")
        searchStatus = "Searching accessible files…"
        Task.detached {
            let found = StorageScanner().search(name: name, minimumBytes: minimumBytes,
                                                rootPath: rootPath, categoryFilter: category) { update in
                Task { @MainActor in self.searchProgress = update }
            }
            await MainActor.run {
                self.searchResults = found.items
                var known = Set(self.result.selectableItems.map(\.url))
                for item in found.items where item.isSelectable && known.insert(item.url).inserted {
                    self.result.selectableItems.append(item)
                }
                self.searching = false
                self.searchStatus = "Found \(found.items.count.formatted()) matching files after checking \(found.filesChecked.formatted()). Showing up to 500 largest matches."
            }
        }
    }
}

@main struct MacSweepApp: App {
    @StateObject private var state = SweepState()

    var body: some Scene {
        WindowGroup("MacSweep") {
            MacSweepRootView(state: state)
        }
    }
}
