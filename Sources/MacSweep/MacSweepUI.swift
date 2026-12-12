import AppKit
import SwiftUI

private enum SweepPage: Hashable {
    case overview
    case analytics
    case category(SweepCategory)
    case issues
    case about
    case privacy
    case help
    case terms
}

private struct LocationDetail: Identifiable {
    let path: String
    var id: String { path }
}

struct MacSweepRootView: View {
    @ObservedObject var state: SweepState
    @State private var page: SweepPage = .overview
    @State private var locationDetail: LocationDetail?
    @State private var confirmingTrash = false
    @State private var showTechnicalDetails = false
    @State private var showingSearch = false
    @State private var searchRoot: String?
    @State private var searchCategory: SweepCategory?
    @State private var searchText = ""
    @State private var minimumSearchBytes: Int64 = 0
    @State private var sizeAscending = false

    private let ink = Color(red: 0.09, green: 0.16, blue: 0.29)
    private let teal = Color(red: 0.08, green: 0.66, blue: 0.62)

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 340)
        } detail: {
            VStack(spacing: 0) {
                if state.scanning { scanBanner }
                detailContent
                selectionBar
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 970, minHeight: 650)
        .tint(teal)
        .confirmationDialog("Move selected files to Trash?", isPresented: $confirmingTrash) {
            Button("Move \(state.selected.count) files to Trash", role: .destructive) { state.trashSelected() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("\(selectedBytes.formatted(.byteCount(style: .file))) across \(state.selected.count) files. A large batch can include files you have not inspected individually and may affect other apps. Review your selection first. Trash can be emptied later in Finder.")
        }
        .sheet(item: $locationDetail) { detail in
            locationSheet(detail.path)
        }
        .sheet(isPresented: $showingSearch) {
            searchSheet
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "externaldrive.fill.badge.checkmark")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(LinearGradient(colors: [teal, .blue], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Text("MacSweep").font(.headline)
                    Text("Storage review").font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 20)

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    sidebarButton("Overview", symbol: "square.grid.2x2.fill", color: .blue, target: .overview)
                    sidebarButton("Storage insights", symbol: "chart.bar.fill", color: teal, target: .analytics)
                    Text("CATEGORIES")
                        .font(.caption2.bold()).tracking(1.1).foregroundStyle(.secondary)
                        .padding(.leading, 15).padding(.top, 14)
                    ForEach(SweepCategory.allCases) { category in
                        sidebarButton(category.rawValue, symbol: category.symbol, color: category.color, target: .category(category), total: state.result.totals[category] ?? 0, locked: !category.allowsCleanup)
                    }
                    Text("SCAN DETAILS")
                        .font(.caption2.bold()).tracking(1.1).foregroundStyle(.secondary)
                        .padding(.leading, 15).padding(.top, 14)
                    sidebarButton("Scan coverage", symbol: "shield.lefthalf.filled", color: .orange, target: .issues, count: state.result.issueCount + state.result.permissionCount)
                    Text("MACSWEEP")
                        .font(.caption2.bold()).tracking(1.1).foregroundStyle(.secondary)
                        .padding(.leading, 15).padding(.top, 14)
                    sidebarButton("About", symbol: "info.circle.fill", color: .blue, target: .about)
                    sidebarButton("Privacy", symbol: "hand.raised.fill", color: teal, target: .privacy)
                    sidebarButton("Help", symbol: "questionmark.circle.fill", color: .purple, target: .help)
                    sidebarButton("Terms", symbol: "doc.text.fill", color: .gray, target: .terms)
                }
                .padding(.horizontal, 10)
            }
            Divider()
            Text("Read-only until you choose files and confirm Trash.")
                .font(.caption).foregroundStyle(.secondary)
                .padding(.horizontal, 15).padding(.bottom, 12)
        }
        .background(Color(red: 0.95, green: 0.97, blue: 0.99))
    }

    private func sidebarButton(_ title: String, symbol: String, color: Color, target: SweepPage,
                               total: Int64? = nil, count: Int? = nil, locked: Bool = false) -> some View {
        Button { page = target } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 19).foregroundStyle(color)
                Text(title).lineLimit(1)
                Spacer(minLength: 4)
                if locked {
                    Text("View only")
                        .font(.caption2.weight(.semibold)).foregroundStyle(.orange)
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Color.orange.opacity(0.11), in: Capsule())
                }
                if let total, total > 0 {
                    Text(total.formatted(.byteCount(style: .file)))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                if let count, count > 0 {
                    Text(count.formatted()).font(.caption).foregroundStyle(.orange)
                }
            }
            .font(.subheadline.weight(page == target ? .semibold : .regular))
            .foregroundStyle(ink)
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(page == target ? color.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var detailContent: some View {
        switch page {
        case .overview: overview
        case .analytics: analyticsView
        case .category(let category): categoryView(category)
        case .issues: issuesView
        case .about: aboutView
        case .privacy: privacyView
        case .help: helpView
        case .terms: termsView
        }
    }

    private var scanBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(teal)
                Text("Scanning your files…").font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(state.progress.filesChecked.formatted()) checked")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            ProgressView().progressViewStyle(.linear).tint(teal)
            Text(state.progress.folder).font(.caption).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle)
        }
        .padding(.horizontal, 24).padding(.vertical, 10)
        .background(teal.opacity(0.08))
    }

    private var overview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                pageHeader("Storage overview", subtitle: "Find large files and inspect where space is used.", symbol: "square.grid.2x2.fill", color: .blue)
                HStack(spacing: 12) {
                    metric("Files scanned", value: state.result.scannedFiles.formatted(), symbol: "doc.on.doc", color: .blue)
                    metric("Files found", value: totalBytes.formatted(.byteCount(style: .file)), symbol: "externaldrive", color: teal)
                    metric("Folders skipped", value: (state.result.permissionCount + state.result.protectedSkippedCount).formatted(), symbol: "shield.lefthalf.filled", color: .orange)
                }
                Text(state.status).font(.subheadline).foregroundStyle(.secondary)
                if state.scanning { ProgressView().controlSize(.small) }
                if state.result.scannedFiles == 0 && !state.scanning {
                    infoCard("Before your first scan", symbol: "hand.raised", color: .blue,
                             text: "macOS may ask separately about Documents, Desktop, and Downloads. Allow only folders you want included. You can still use MacSweep if you decline; skipped folders are explained in Scan coverage.")
                }
                HStack {
                    Text("Largest locations").font(.title3.bold()).foregroundStyle(ink)
                    Spacer()
                    Text("Top 20").font(.caption).foregroundStyle(.secondary)
                }
                VStack(spacing: 4) {
                    ForEach(Array(state.result.locationTotals.sorted { $0.value > $1.value }.prefix(20).enumerated()), id: \.element.key) { index, location in
                        HStack(spacing: 12) {
                            Image(systemName: "folder.fill").foregroundStyle(.blue).frame(width: 22)
                            Text("~/\(location.key)").lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                            Spacer(minLength: 8)
                            Text(location.value.formatted(.byteCount(style: .file)))
                                .font(.subheadline.monospacedDigit().weight(.semibold)).frame(width: 105, alignment: .trailing)
                            Button("Inspect") { locationDetail = .init(path: location.key) }
                            Button { openInFinder(location.key) } label: { Image(systemName: "arrow.up.right.square") }
                                .help("Open in Finder")
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(index.isMultiple(of: 2) ? Color.blue.opacity(0.055) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                    }
                    if state.result.locationTotals.isEmpty {
                        Text("Run a scan to see your largest folders.")
                            .frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(.secondary).padding(15)
                    }
                }
                Text("Sizes are estimates of files found. macOS Storage categories and reclaimable space may differ.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }

    private func categoryView(_ category: SweepCategory) -> some View {
        let items = sortedBySize(state.result.items.filter { $0.category == category })
        let eligible = state.result.selectableItems.filter { $0.category == category }
        let topTen = largestTen(eligible)
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                pageHeader(category.rawValue, subtitle: "\((state.result.fileCounts[category] ?? 0).formatted()) files found · showing up to 100 largest", symbol: category.symbol, color: category.color)
                HStack(spacing: 12) {
                    metric("Files in category", value: (state.result.totals[category] ?? 0).formatted(.byteCount(style: .file)), symbol: category.symbol, color: category.color)
                    metric("Shown for review", value: items.count.formatted(), symbol: "list.bullet.rectangle", color: .blue)
                    metric("Selected", value: items.filter { state.selected.contains($0.url) }.count.formatted(), symbol: "checkmark.circle", color: teal)
                }
                HStack {
                    Text(category.allowsCleanup ? "\(eligible.count.formatted()) files can be selected. Select all may include files beyond the 100 shown below." : "View only: these files cannot be selected for cleanup here.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    if !eligible.isEmpty {
                        Button("Select 10 largest") { select(topTen) }
                            .disabled(state.scanning || state.cleaning)
                        Button("Select all") { select(eligible) }
                            .disabled(state.scanning || state.cleaning)
                        Button("Clear category") {
                            var next = state.selected
                            for item in eligible { next.remove(item.url) }
                            state.selected = next
                        }
                        .disabled(state.scanning || state.cleaning)
                    }
                }
                if !items.isEmpty {
                    fileHeader
                    LazyVStack(spacing: 4) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            fileRow(item, index: index)
                        }
                    }
                }
                if items.isEmpty {
                    Text("No files found in this category.").foregroundStyle(.secondary).padding(12)
                }
                if (state.result.fileCounts[category] ?? 0) > items.count {
                    Text("\((state.result.fileCounts[category] ?? 0) - items.count) additional files are included in the category total.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(24)
        }
    }

    private var issuesView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                pageHeader("Scan coverage", subtitle: "What MacSweep could and could not inspect.", symbol: "shield.lefthalf.filled", color: .orange)
                if state.result.scannedFiles == 0 && !state.scanning {
                    infoCard("Run a scan first", symbol: "arrow.clockwise", color: .blue,
                             text: "After scanning, this page will explain any folders macOS skipped and what you can do. No additional permission is required just to use MacSweep.")
                } else {
                    infoCard("You can keep using MacSweep", symbol: "checkmark.shield", color: teal,
                             text: "\(state.result.permissionCount.formatted()) folders were denied by macOS and \(state.result.protectedSkippedCount.formatted()) known protected folders were skipped. This is expected. MacSweep did not change them, and the files it could read still appear in your results.")
                }
                if state.result.permissionCount > 0 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Want to include more folders?").font(.headline)
                        Text("For Documents, Desktop, or Downloads: open System Settings → Privacy & Security → Files & Folders → MacSweep and allow only the folders you want. Then quit and reopen MacSweep and scan again.")
                        Text("Full Disk Access is optional and gives MacSweep much broader access to personal data. Only you can grant it in System Settings; the app cannot turn it on for you.")
                            .foregroundStyle(.secondary)
                        Button("Open Privacy & Security settings") { openPrivacySettings() }
                    }
                    .font(.subheadline)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.blue.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                }
                if state.result.issueCount > 0 {
                    infoCard("Other scan errors", symbol: "exclamationmark.triangle", color: .orange,
                             text: "\(state.result.issueCount.formatted()) locations had a different read error. You can inspect their paths below.")
                }
                DisclosureGroup("Technical paths", isExpanded: $showTechnicalDetails) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(state.result.permissionIssues + state.result.issues) { issue in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(issue.path).font(.caption.weight(.semibold)).textSelection(.enabled)
                                Text(issue.message).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.gray.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                    .padding(.top, 8)
                }
                ForEach(state.cleanupErrors, id: \.self) { error in
                    Text(error).font(.caption).foregroundStyle(.red).textSelection(.enabled)
                }
            }
            .padding(24)
        }
    }

    private var analyticsView: some View {
        let disk = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        let capacity = (disk?[.systemSize] as? NSNumber)?.int64Value ?? 0
        let free = (disk?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        let used = max(capacity - free, 0)
        let otherUsed = max(used - totalBytes, 0)
        let categories = SweepCategory.allCases.filter { (state.result.totals[$0] ?? 0) > 0 }
            .sorted { (state.result.totals[$0] ?? 0) > (state.result.totals[$1] ?? 0) }
        let locations = Array(state.result.locationTotals.sorted { $0.value > $1.value }.prefix(10))
        return ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                pageHeader("Storage insights", subtitle: "A simple view of where the latest scan found files.", symbol: "chart.bar.fill", color: teal)
                if capacity > 0 {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Your Mac's storage").font(.title3.bold()).foregroundStyle(ink)
                        Text("\(used.formatted(.byteCount(style: .file))) used of \(capacity.formatted(.byteCount(style: .file)))")
                            .font(.headline.monospacedDigit())
                        GeometryReader { geometry in
                            HStack(spacing: 0) {
                                teal.frame(width: geometry.size.width * min(Double(totalBytes) / Double(capacity), 1))
                                Color.orange.frame(width: geometry.size.width * min(Double(otherUsed) / Double(capacity), 1))
                                Color.gray.opacity(0.2)
                            }
                            .clipShape(Capsule())
                        }
                        .frame(height: 18)
                        HStack {
                            Label("Found by MacSweep: \(totalBytes.formatted(.byteCount(style: .file)))", systemImage: "circle.fill").foregroundStyle(teal)
                            Spacer()
                            Label("Other used: about \(otherUsed.formatted(.byteCount(style: .file)))", systemImage: "circle.fill").foregroundStyle(.orange)
                            Spacer()
                            Text("Free: \(free.formatted(.byteCount(style: .file)))")
                        }
                        .font(.caption)
                        Text("Other used includes macOS, System Data, apps, and anything this scan could not account for. It is an estimate, not a separate System Data measurement. MacSweep cannot select this space for cleanup.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(16)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                }
                HStack(spacing: 12) {
                    metric("Files scanned", value: state.result.scannedFiles.formatted(), symbol: "doc.on.doc", color: .blue)
                    metric("Files found", value: totalBytes.formatted(.byteCount(style: .file)), symbol: "externaldrive", color: teal)
                    metric("Categories", value: categories.count.formatted(), symbol: "square.grid.2x2", color: .purple)
                }
                Text("Where your space is used").font(.title3.bold()).foregroundStyle(ink)
                if categories.isEmpty {
                    Text("Run a scan to see your largest categories and folders.").foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 14) {
                        ForEach(categories) { category in
                            Button { page = .category(category) } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Image(systemName: category.symbol).foregroundStyle(category.color)
                                        Text(category.rawValue).foregroundStyle(ink)
                                        Spacer()
                                        Text((state.result.totals[category] ?? 0).formatted(.byteCount(style: .file)))
                                            .monospacedDigit().foregroundStyle(ink)
                                    }
                                    ProgressView(value: Double(state.result.totals[category] ?? 0),
                                                 total: Double(max(state.result.totals[categories[0]] ?? 1, 1)))
                                        .tint(category.color)
                                }
                                .padding(12)
                                .background(category.color.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Text("Largest locations").font(.title3.bold()).foregroundStyle(ink)
                VStack(spacing: 8) {
                    ForEach(locations, id: \.key) { location in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text("~/\(location.key)").lineLimit(1).truncationMode(.middle)
                                Spacer()
                                Text(location.value.formatted(.byteCount(style: .file))).monospacedDigit()
                            }
                            GeometryReader { geometry in
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(teal.opacity(0.75))
                                    .frame(width: max(4, geometry.size.width * CGFloat(Double(location.value) / Double(max(locations.first?.value ?? 1, 1)))))
                            }
                            .frame(height: 7)
                        }
                        .padding(.vertical, 3)
                    }
                }
                Text("These are file-size totals, not guaranteed space that can be reclaimed. macOS may count shared blocks, snapshots, and system-managed data differently.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }

    private var aboutView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                pageHeader("About MacSweep", subtitle: "A local storage review app for macOS.", symbol: "info.circle.fill", color: .blue)
                HStack(spacing: 16) {
                    Image(systemName: "externaldrive.fill.badge.checkmark")
                        .font(.largeTitle).foregroundStyle(.white)
                        .frame(width: 72, height: 72)
                        .background(LinearGradient(colors: [teal, .blue], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 18))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("MacSweep").font(.title.bold())
                    Text("Version 0.1.0 · Created by Yash Bafna")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                infoCard("What it does", symbol: "externaldrive", color: .blue,
                         text: "MacSweep scans accessible files in your home folder, groups them by category and location, and shows the largest files. You choose individual files before any cleanup.")
                infoCard("What it does not do", symbol: "shield.lefthalf.filled", color: .orange,
                         text: "MacSweep does not clean protected macOS system folders, empty Trash, or promise that the displayed file sizes equal recoverable disk space.")
                VStack(alignment: .leading, spacing: 8) {
                    Text("Contact").font(.headline)
                    Link("yashbafna.com", destination: URL(string: "https://yashbafna.com")!)
                    Text("Opening the contact link uses your default browser.").font(.caption).foregroundStyle(.secondary)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.blue.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                Text("© 2026 Yash Bafna").font(.caption).foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }

    private var privacyView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                pageHeader("Privacy", subtitle: "Storage analysis stays on your Mac.", symbol: "hand.raised.fill", color: teal)
                infoCard("Local scanning", symbol: "magnifyingglass", color: .blue,
                         text: "When you scan or search, MacSweep reads file names, paths, sizes, and basic file properties in accessible home folders. It does not read file contents or scan protected macOS system folders.")
                infoCard("On-device analytics", symbol: "chart.bar.fill", color: teal,
                         text: "Storage insights are calculated on this Mac from the latest scan. MacSweep does not save scan results, collect usage telemetry, require an account, or send file information to a server.")
                infoCard("Cleanup control", symbol: "trash", color: .orange,
                         text: "Scanning and searching never move files. Only eligible files you select can be moved to Trash after confirmation. Large selections can include files not displayed individually. App data, cloud files, Trash, and other home files are view-only.")
                infoCard("Permissions and contact", symbol: "lock.shield", color: .purple,
                         text: "macOS controls folder permissions; MacSweep cannot grant itself access. The contact link opens your browser only when you choose it. Screenshots you share may reveal file names or paths.")
            }
            .padding(24)
        }
    }

    private var helpView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                pageHeader("Help", subtitle: "Review first, then choose what to move.", symbol: "questionmark.circle.fill", color: .purple)
                infoCard("1. Scan", symbol: "arrow.clockwise", color: .blue,
                         text: "Click Scan storage. MacSweep shows accessible files in your home folder and reports paths macOS would not let it read.")
                infoCard("2. Inspect", symbol: "folder", color: .purple,
                         text: "Use Overview for the largest locations. Click Inspect to see a folder's largest files, Open in Finder to view it directly, or Search files to find names above a chosen size.")
                infoCard("3. Select and confirm", symbol: "checkmark.circle", color: teal,
                         text: "Select individual files, the 10 largest eligible files, or all eligible files in a category. The Size heading reverses the displayed sort order. The 10 largest may include files beyond the 100 shown. The footer shows the count and estimated size. Confirm before moving anything to Trash.")
                infoCard("Use care with managed files", symbol: "exclamationmark.triangle", color: .orange,
                         text: "Git objects, app containers, cloud data, and active developer or model files may be needed by other software. MacSweep keeps several managed categories read-only; review any selectable cache carefully.")
                infoCard("Why sizes differ", symbol: "externaldrive", color: .gray,
                         text: "macOS Storage uses different categories and can include snapshots, shared blocks, and system-managed data. MacSweep shows file-size estimates, not guaranteed reclaimable space.")
            }
            .padding(24)
        }
    }

    private var termsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                pageHeader("Terms of use", subtitle: "Please review before using cleanup features.", symbol: "doc.text.fill", color: .gray)
                Text("Effective 12 December 2026 · MacSweep by Yash Bafna")
                    .font(.subheadline).foregroundStyle(.secondary)
                infoCard("Your choices", symbol: "checkmark.circle", color: .blue,
                         text: "You decide which files to select and move to Trash. Review names, paths, and app ownership first. Keep independent backups of important data. Moving a file may affect software that uses it.")
                infoCard("Storage estimates", symbol: "externaldrive", color: teal,
                         text: "Displayed sizes are estimates of accessible files, not a promise of recoverable disk space or a complete inventory. macOS permissions, snapshots, clones, and system-managed data can make results differ.")
                infoCard("No warranty", symbol: "exclamationmark.triangle", color: .orange,
                         text: "To the extent permitted by applicable law, MacSweep is provided as is, without warranties of accuracy, uninterrupted operation, fitness for a particular purpose, or recovery of files.")
                infoCard("Limitation of liability", symbol: "shield.lefthalf.filled", color: .purple,
                         text: "To the extent permitted by applicable law, Yash Bafna is not liable for data loss, software disruption, lost profits, or other indirect or consequential loss arising from use of MacSweep. This does not limit rights or liability that cannot legally be excluded.")
                infoCard("Privacy and contact", symbol: "hand.raised", color: teal,
                         text: "See Privacy in the sidebar for how local scanning works. For questions, visit yashbafna.com. Any future terms changes should be shown with an updated version and date.")
                Text("The full Terms document is included with the source project. Have a qualified professional review it before public distribution.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }

    private func infoCard(_ title: String, symbol: String, color: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).font(.title3).foregroundStyle(color)
                .frame(width: 38, height: 38).background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline).foregroundStyle(ink)
                Text(text).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.16)))
    }

    private func pageHeader(_ title: String, subtitle: String, symbol: String, color: Color) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.title2).foregroundStyle(color)
                .frame(width: 44, height: 44).background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.largeTitle.bold()).foregroundStyle(ink)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button { openSearch(rootPath: nil, category: currentCategory) } label: {
                Label("Search files", systemImage: "magnifyingglass")
            }
            .disabled(state.scanning || state.cleaning)
            Button { state.scan() } label: { Label(state.scanning ? "Scanning…" : "Scan storage", systemImage: "arrow.clockwise") }
                .buttonStyle(.borderedProminent).disabled(state.scanning || state.cleaning)
        }
    }

    private func metric(_ title: String, value: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 11) {
            Image(systemName: symbol).font(.title3).foregroundStyle(color)
                .frame(width: 34, height: 34).background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 3) {
                Text(value).font(.title3.bold()).monospacedDigit().foregroundStyle(ink)
                Text(title).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.18)))
    }

    private var fileHeader: some View {
        HStack(spacing: 10) {
            Text("FILE").frame(maxWidth: .infinity, alignment: .leading)
            Button {
                sizeAscending.toggle()
            } label: {
                HStack(spacing: 3) {
                    Text("SIZE")
                    Image(systemName: sizeAscending ? "chevron.up" : "chevron.down")
                }
                .frame(width: 100, alignment: .trailing)
            }
            .buttonStyle(.plain)
            .help("Sort by size: \(sizeAscending ? "smallest first" : "largest first"). Click to reverse.")
            Text("SAFETY").frame(width: 100, alignment: .leading)
            Text("FINDER").frame(width: 88, alignment: .trailing)
        }
        .font(.caption2.bold()).tracking(1).foregroundStyle(.secondary)
        .padding(.horizontal, 12)
    }

    private func fileRow(_ item: SweepItem, index: Int) -> some View {
        let selected = state.selected.contains(item.url)
        return HStack(spacing: 10) {
            Toggle("Select \(item.url.lastPathComponent)", isOn: Binding(
                get: { state.selected.contains(item.url) },
                set: { checked in
                    if checked { state.selected.insert(item.url) }
                    else { state.selected.remove(item.url) }
                }))
                .labelsHidden()
                .disabled(!item.isSelectable || state.scanning || state.cleaning)
            Image(systemName: item.category.symbol).foregroundStyle(item.category.color).frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.url.lastPathComponent).font(.subheadline.weight(.medium)).lineLimit(1)
                Text(item.url.deletingLastPathComponent().path)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(item.bytes.formatted(.byteCount(style: .file)))
                .font(.subheadline.monospacedDigit()).frame(width: 100, alignment: .trailing)
            Text(item.isSelectable ? "Caution" : "View only")
                .font(.caption.weight(.semibold))
                .foregroundStyle(item.isSelectable ? teal : Color.orange)
                .frame(width: 100, alignment: .leading)
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            } label: {
                Label("Show", systemImage: "folder")
            }
            .buttonStyle(.borderless)
            .frame(width: 88, alignment: .trailing)
            .help("Show this file in Finder")
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(selected ? teal.opacity(0.17) : (index.isMultiple(of: 2) ? Color.blue.opacity(0.055) : Color.clear), in: RoundedRectangle(cornerRadius: 8))
    }

    private func sortedBySize(_ items: [SweepItem]) -> [SweepItem] {
        items.sorted {
            if $0.bytes != $1.bytes { return sizeAscending ? $0.bytes < $1.bytes : $0.bytes > $1.bytes }
            return $0.url.path < $1.url.path
        }
    }

    private func largestTen(_ items: [SweepItem]) -> [SweepItem] {
        Array(items.sorted {
            if $0.bytes != $1.bytes { return $0.bytes > $1.bytes }
            return $0.url.path < $1.url.path
        }.prefix(10))
    }

    private var selectionBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(teal)
            Text("\(state.selected.count) selected")
                .font(.subheadline.weight(.semibold))
            Text(selectedBytes.formatted(.byteCount(style: .file)))
                .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            if state.cleaning {
                ProgressView(value: Double(state.cleanupProcessed), total: Double(max(state.cleanupTotal, 1)))
                    .frame(width: 120)
                Text("\(state.cleanupProcessed.formatted()) / \(state.cleanupTotal.formatted())")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Stop") { state.stopCleanup() }
            }
            Spacer()
            Button("Move selected to Trash") { confirmingTrash = true }
                .buttonStyle(.borderedProminent)
                .disabled(state.selected.isEmpty || state.scanning || state.cleaning)
        }
        .padding(.horizontal, 24).padding(.vertical, 14)
        .background(Color(nsColor: .controlBackgroundColor))
        .overlay(alignment: .top) { Divider() }
    }

    private var totalBytes: Int64 { state.result.totals.values.reduce(0, +) }

    private var selectedBytes: Int64 {
        state.result.selectableItems.filter { state.selected.contains($0.url) }
            .reduce(0) { $0 + $1.bytes }
    }

    private func select(_ items: [SweepItem]) {
        var next = state.selected
        for item in items where item.isSelectable { next.insert(item.url) }
        state.selected = next
    }

    private func openInFinder(_ relativePath: String) {
        let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(relativePath)
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: folder.path)
    }

    private func openPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy") else { return }
        NSWorkspace.shared.open(url)
    }

    private var currentCategory: SweepCategory? {
        if case .category(let category) = page { return category }
        return nil
    }

    private func openSearch(rootPath: String?, category: SweepCategory?) {
        searchRoot = rootPath
        searchCategory = category
        searchText = ""
        minimumSearchBytes = 0
        state.searchResults = []
        state.searchStatus = "Enter a name or minimum size, then search."
        showingSearch = true
    }

    private var searchSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Search files").font(.title2.bold())
                    Text(searchRoot.map { "Inside ~/" + $0 } ?? searchCategory.map { "In " + $0.rawValue } ?? "Across accessible home folders")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { showingSearch = false }
            }
            HStack {
                TextField("File name contains (optional)", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                Picker("Minimum size", selection: $minimumSearchBytes) {
                    Text("Any size").tag(Int64(0))
                    Text("10 MB").tag(Int64(10_000_000))
                    Text("100 MB").tag(Int64(100_000_000))
                    Text("1 GB").tag(Int64(1_000_000_000))
                }
                .frame(width: 185)
                Button("Search") {
                    state.search(name: searchText, minimumBytes: minimumSearchBytes,
                                 rootPath: searchRoot, category: searchCategory)
                }
                .buttonStyle(.borderedProminent)
                .disabled(state.searching || state.scanning || state.cleaning)
            }
            if state.searching {
                ProgressView().progressViewStyle(.linear)
                Text("\(state.searchProgress.filesChecked.formatted()) files checked · \(state.searchProgress.folder)")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            } else {
                Text(state.searchStatus).font(.caption).foregroundStyle(.secondary)
            }
            if !state.searchResults.isEmpty { fileHeader }
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(Array(sortedBySize(state.searchResults).enumerated()), id: \.element.id) { index, item in
                        fileRow(item, index: index)
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 860, minHeight: 560)
    }

    private func locationSheet(_ path: String) -> some View {
        let items = sortedBySize(state.result.locationItems[path] ?? [])
        let selectable = state.result.selectableItems.filter { $0.location == path }
        let topTen = largestTen(selectable)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("~/\(path)").font(.title2.bold()).textSelection(.enabled)
                    Text("\((state.result.locationTotals[path] ?? 0).formatted(.byteCount(style: .file))) · \((state.result.locationCounts[path] ?? 0).formatted()) files · \(selectable.count.formatted()) selectable")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Search this folder") {
                    locationDetail = nil
                    openSearch(rootPath: path, category: nil)
                }
                .disabled(state.scanning || state.cleaning)
                Button("Open in Finder") { openInFinder(path) }
                Button("Done") { locationDetail = nil }
            }
            if selectable.isEmpty {
                Text("View only: moving files here could damage a repository, app, or synced data.")
                    .font(.subheadline).foregroundStyle(.orange)
            } else {
                HStack {
                    Text("Choose files to move to Trash after reviewing their paths.").font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Button("Select 10 largest") { select(topTen) }
                        .disabled(state.scanning || state.cleaning)
                    Button("Select all") { select(selectable) }
                        .disabled(state.scanning || state.cleaning)
                }
            }
            if items.isEmpty {
                Text("No files found in this location.").foregroundStyle(.secondary).padding(12)
            } else {
                fileHeader
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in fileRow(item, index: index) }
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 760, minHeight: 540)
    }
}

private extension SweepCategory {
    var symbol: String {
        switch self {
        case .documents: "doc.text.fill"
        case .downloads: "arrow.down.circle.fill"
        case .desktop: "desktopcomputer"
        case .media: "photo.on.rectangle.angled"
        case .caches: "archivebox.fill"
        case .developer: "hammer.fill"
        case .aiModels: "cpu.fill"
        case .appData: "square.stack.3d.up.fill"
        case .cloud: "cloud.fill"
        case .trash: "trash.fill"
        case .other: "folder.fill"
        }
    }

    var color: Color {
        switch self {
        case .documents: .blue
        case .downloads: .indigo
        case .desktop: .cyan
        case .media: .purple
        case .caches: .orange
        case .developer: .pink
        case .aiModels: .mint
        case .appData: .gray
        case .cloud: .teal
        case .trash: .red
        case .other: .brown
        }
    }
}
