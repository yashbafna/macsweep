import Darwin
import Foundation

enum SweepCategory: String, CaseIterable, Identifiable, Sendable {
    case documents = "Documents"
    case downloads = "Downloads"
    case desktop = "Desktop"
    case media = "Media"
    case caches = "User caches"
    case developer = "Developer files"
    case aiModels = "AI models"
    case appData = "App data"
    case cloud = "Cloud files"
    case trash = "Trash"
    case other = "Other home files"

    var id: String { rawValue }
    var isCleanupCandidate: Bool { self == .caches || self == .developer || self == .aiModels }
    var allowsCleanup: Bool { self != .appData && self != .cloud && self != .trash && self != .other }
}

struct SweepItem: Identifiable, Sendable {
    let url: URL
    let bytes: Int64
    let category: SweepCategory
    let location: String
    let isSelectable: Bool
    var id: URL { url }
}

struct ScanIssue: Identifiable, Sendable {
    let path: String
    let message: String
    var id: String { path + message }
}

struct ScanResult: Sendable {
    var totals: [SweepCategory: Int64] = [:]
    var fileCounts: [SweepCategory: Int] = [:]
    var locationTotals: [String: Int64] = [:]
    var locationCounts: [String: Int] = [:]
    var locationItems: [String: [SweepItem]] = [:]
    var selectableItems: [SweepItem] = []
    var items: [SweepItem] = []
    var issues: [ScanIssue] = []
    var issueCount = 0
    var permissionCount = 0
    var protectedSkippedCount = 0
    var permissionIssues: [ScanIssue] = []
    var scannedFiles = 0
}

struct ScanProgress: Sendable {
    let filesChecked: Int
    let folder: String
}

struct SearchResult: Sendable {
    let items: [SweepItem]
    let filesChecked: Int
}

struct CleanupPolicy {
    static func isStillEligible(_ item: SweepItem,
                                home: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        guard item.isSelectable else { return false }
        let homePath = home.resolvingSymlinksInPath().standardizedFileURL.path
        let parentPath = item.url.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL.path
        guard parentPath == homePath || parentPath.hasPrefix(homePath + "/") else { return false }
        var current = stat()
        guard lstat(item.url.path, &current) == 0 else { return false }
        return (current.st_mode & S_IFMT) == S_IFREG && current.st_size == item.bytes
    }
}

struct StorageScanner: Sendable {
    let home: URL
    init(home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.home = home.resolvingSymlinksInPath().standardizedFileURL
    }

    func scan(progress: @escaping @Sendable (ScanProgress) -> Void = { _ in }) -> ScanResult {
        var result = ScanResult()
        var topItems: [SweepCategory: [SweepItem]] = [:]
        var topByLocation: [String: [SweepItem]] = [:]
        walk(home, into: &result, topItems: &topItems, topByLocation: &topByLocation, progress: progress)
        result.items = topItems.values.flatMap { $0 }.sorted { $0.bytes > $1.bytes }
        result.locationItems = topByLocation.mapValues { Array($0.reversed()) }
        return result
    }

    func search(name: String, minimumBytes: Int64, rootPath: String? = nil,
                categoryFilter: SweepCategory? = nil,
                progress: @escaping @Sendable (ScanProgress) -> Void = { _ in }) -> SearchResult {
        let manager = FileManager.default
        let requestedRoot = rootPath.map { home.appendingPathComponent($0) } ?? home
        let root: URL
        let basePath: String
        var isDirectory: ObjCBool = false
        if manager.fileExists(atPath: requestedRoot.path, isDirectory: &isDirectory), !isDirectory.boolValue {
            root = requestedRoot.deletingLastPathComponent()
            basePath = (rootPath as NSString?)?.deletingLastPathComponent ?? ""
        } else {
            root = requestedRoot
            basePath = rootPath ?? ""
        }
        var stack: [(URL, String)] = [(root, basePath)]
        var top: [SweepItem] = []
        var checked = 0
        let needle = name.trimmingCharacters(in: .whitespacesAndNewlines)
        while let (directory, directoryPath) = stack.popLast() {
            guard let children = try? manager.contentsOfDirectory(at: directory,
                includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]) else { continue }
            for child in children {
                let relativePath = directoryPath.isEmpty ? child.lastPathComponent : directoryPath + "/" + child.lastPathComponent
                guard let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
                      values.isSymbolicLink != true else { continue }
                if values.isDirectory == true {
                    if !shouldSkip(relativePath) { stack.append((child, relativePath)) }
                } else if values.isRegularFile == true {
                    checked += 1
                    if checked.isMultiple(of: 2_000) {
                        progress(.init(filesChecked: checked, folder: directoryPath.isEmpty ? "Home" : "~/" + directoryPath))
                    }
                    let bytes = Int64(values.fileSize ?? 0)
                    let category = category(for: relativePath)
                    guard bytes >= minimumBytes,
                          categoryFilter == nil || category == categoryFilter,
                          needle.isEmpty || child.lastPathComponent.localizedCaseInsensitiveContains(needle) else { continue }
                    let item = SweepItem(url: child, bytes: bytes, category: category,
                                         location: location(for: relativePath),
                                         isSelectable: category.allowsCleanup && !isManagedPackage(relativePath))
                    if top.count < 500 || bytes > (top.first?.bytes ?? 0) {
                        let index = top.firstIndex { $0.bytes > bytes } ?? top.endIndex
                        top.insert(item, at: index)
                        if top.count > 500 { top.removeFirst() }
                    }
                }
            }
        }
        return .init(items: Array(top.reversed()), filesChecked: checked)
    }

    private func walk(_ root: URL, into result: inout ScanResult,
                      topItems: inout [SweepCategory: [SweepItem]],
                      topByLocation: inout [String: [SweepItem]],
                      progress: @escaping @Sendable (ScanProgress) -> Void) {
        let manager = FileManager.default
        var stack: [(url: URL, relativePath: String)] = [(root, "")]
        while let (directory, directoryPath) = stack.popLast() {
            let children: [URL]
            do {
                children = try manager.contentsOfDirectory(at: directory,
                    includingPropertiesForKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey],
                    options: [])
            } catch {
                recordIssue(directory, error, into: &result)
                continue
            }
            for child in children {
                let relativePath = directoryPath.isEmpty ? child.lastPathComponent : directoryPath + "/" + child.lastPathComponent
                do {
                    let values = try child.resourceValues(forKeys: [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                    if values.isSymbolicLink == true { continue }
                    if values.isDirectory == true {
                        if shouldSkip(relativePath) { result.protectedSkippedCount += 1 }
                        else { stack.append((child, relativePath)) }
                    } else if values.isRegularFile == true {
                        let category = category(for: relativePath)
                        let location = location(for: relativePath)
                        let bytes = Int64(values.fileSize ?? 0)
                        let item = SweepItem(url: child, bytes: bytes, category: category, location: location,
                                             isSelectable: category.allowsCleanup && !isManagedPackage(relativePath))
                        if item.isSelectable { result.selectableItems.append(item) }
                        result.scannedFiles += 1
                        if result.scannedFiles.isMultiple(of: 2_000) {
                            progress(.init(filesChecked: result.scannedFiles,
                                           folder: directoryPath.isEmpty ? "Home" : "~/" + directoryPath))
                        }
                        result.fileCounts[category, default: 0] += 1
                        result.locationCounts[location, default: 0] += 1
                        result.totals[category, default: 0] += bytes
                        result.locationTotals[location, default: 0] += bytes
                        add(item, to: &topItems, key: category)
                        add(item, to: &topByLocation, key: location)
                    }
                } catch {
                    recordIssue(child, error, into: &result)
                }
            }
        }
    }

    private func add<Key: Hashable>(_ item: SweepItem, to groups: inout [Key: [SweepItem]], key: Key) {
        var top = groups[key, default: []]
        guard top.count < 100 || item.bytes > (top.first?.bytes ?? 0) else { return }
        let index = top.firstIndex { $0.bytes > item.bytes } ?? top.endIndex
        top.insert(item, at: index)
        if top.count > 100 { top.removeFirst() }
        groups[key] = top
    }

    private func category(for path: String) -> SweepCategory {
        if path.hasPrefix(".ollama/models/") || path.hasPrefix(".cache/huggingface/hub/") ||
            path.hasPrefix("Library/Application Support/LM Studio/models/") { return .aiModels }
        if path.hasPrefix("Library/Caches/") || path.hasPrefix(".cache/") { return .caches }
        if path.hasPrefix("Library/Developer/") { return .developer }
        if path.hasPrefix("Library/CloudStorage/") || path.hasPrefix("Library/Mobile Documents/") { return .cloud }
        if path.hasPrefix("Library/") { return .appData }
        if path.hasPrefix(".Trash/") { return .trash }
        if path.hasPrefix("Documents/") { return .documents }
        if path.hasPrefix("Downloads/") { return .downloads }
        if path.hasPrefix("Desktop/") { return .desktop }
        if path.hasPrefix("Movies/") || path.hasPrefix("Pictures/") || path.hasPrefix("Music/") { return .media }
        return .other
    }

    private func shouldSkip(_ path: String) -> Bool {
        path == ".Trash" || path.hasPrefix(".Trash/") ||
        path.hasPrefix("Library/Caches/com.apple.") ||
        path == "Library/Caches/FamilyCircle"
    }

    private func isManagedPackage(_ path: String) -> Bool {
        path.split(separator: "/").contains { part in
            let name = part.lowercased()
            return name == ".git" || [".app", ".framework", ".bundle", ".appex",
                ".photoslibrary", ".xcarchive", ".xcodeproj", ".xcworkspace",
                ".playground", ".mlmodelc", ".modelbundle", ".dsym", ".pkg"]
                .contains { name.hasSuffix($0) }
        }
    }

    private func location(for path: String) -> String {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false)
        if parts.count >= 3 { return parts.prefix(2).joined(separator: "/") }
        return parts.first.map(String.init) ?? path
    }

    private func recordIssue(_ url: URL, _ error: Error, into result: inout ScanResult) {
        let nsError = error as NSError
        let permissionDenied = (nsError.domain == NSCocoaErrorDomain && nsError.code == NSFileReadNoPermissionError) ||
            (nsError.domain == NSPOSIXErrorDomain && (nsError.code == 1 || nsError.code == 13))
        if permissionDenied {
            result.permissionCount += 1
            if result.permissionIssues.count < 30 {
                result.permissionIssues.append(.init(path: url.path, message: error.localizedDescription))
            }
        } else {
            result.issueCount += 1
            if result.issues.count < 30 {
                result.issues.append(.init(path: url.path, message: error.localizedDescription))
            }
        }
    }
}
