import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: – Root (NavigationSplitView shell)

struct SettingsRootView: View {
    var tracker: ActivityTracker
    var onDataDeleted: () -> Void

    @State private var selection: SettingsPane = .general

    var body: some View {
        NavigationSplitView {
            List(SettingsPane.allCases, id: \.self, selection: $selection) { pane in
                Label(pane.title, systemImage: pane.icon)
                    .tag(pane)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 160, ideal: 180)
        } detail: {
            Group {
                switch selection {
                case .general:    GeneralPane(tracker: tracker)
                case .categories: CategoriesPane()
                case .data:       DataPane(onDataDeleted: onDataDeleted)
                case .about:      AboutPane()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .navigationTitle(selection.title)
    }
}

enum SettingsPane: String, CaseIterable {
    case general, categories, data, about

    var title: String {
        switch self {
        case .general:    return "General"
        case .categories: return "App Categories"
        case .data:       return "Data"
        case .about:      return "About"
        }
    }
    var icon: String {
        switch self {
        case .general:    return "gearshape"
        case .categories: return "square.grid.2x2"
        case .data:       return "externaldrive"
        case .about:      return "info.circle"
        }
    }
}

// MARK: – General pane

private struct GeneralPane: View {
    var tracker: ActivityTracker
    @State private var launchAtLogin = false
    @State private var interval: ActivityTracker.TrackingInterval = .thirtySeconds

    var body: some View {
        PaneScroll(title: "General") {
            SettingsSection(title: "System") {
                SettingsToggleRow(label: "Launch at Login",
                                  description: "Start Heatmap automatically when you log in",
                                  isOn: $launchAtLogin)
            }
            SettingsSection(title: "Tracking") {
                SettingsPickerRow(
                    label: "Sampling Interval",
                    description: "How often Heatmap records the active app",
                    selection: $interval,
                    options: ActivityTracker.TrackingInterval.allCases,
                    optionLabel: { $0.label }
                )
            }
        }
        .onAppear {
            launchAtLogin = tracker.launchAtLoginEnabled
            interval      = tracker.trackingInterval
        }
        .onChange(of: launchAtLogin) { _, v in tracker.setLaunchAtLogin(v) }
        .onChange(of: interval)      { _, v in tracker.trackingInterval = v }
    }
}

// MARK: – Data pane

private struct DataPane: View {
    var onDataDeleted: () -> Void
    @State private var exportStatus: ExportStatus = .idle
    @State private var showDeleteConfirm = false

    enum ExportStatus { case idle, exporting, done, noData }

    var body: some View {
        PaneScroll(title: "Data") {
            SettingsSection(title: "Export") {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Export as CSV")
                            .font(.system(size: 13))
                        Text("Saves a CSV of all tracked activity to your Downloads folder")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Button(action: exportCSV) {
                            if exportStatus == .exporting {
                                ProgressView().controlSize(.small)
                            } else {
                                Label("Export to Downloads", systemImage: "arrow.down.doc")
                            }
                        }
                        .disabled(exportStatus == .exporting)
                        if exportStatus == .done {
                            Text("Saved!")
                                .font(.system(size: 11))
                                .foregroundStyle(.green)
                        } else if exportStatus == .noData {
                            Text("No data to export")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            SettingsSection(title: "Danger Zone") {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Delete All Data")
                            .font(.system(size: 13))
                        Text("Permanently erases all activity history — this cannot be undone")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Delete All Data…", role: .destructive) {
                        showDeleteConfirm = true
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .alert("Delete All Data?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) { deleteData() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will permanently erase all your activity history. This cannot be undone.")
        }
    }

    @MainActor
    private func exportCSV() {
        exportStatus = .exporting
        Task { @MainActor in
            let csv = await DatabaseManager.shared.exportCSV()
            guard !csv.isEmpty else { exportStatus = .noData; return }

            let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
            let url = downloads.appendingPathComponent("heatmap-export-\(isoDate()).csv")
            do {
                try csv.write(to: url, atomically: true, encoding: .utf8)
                NSWorkspace.shared.activateFileViewerSelecting([url])
                exportStatus = .done
                try? await Task.sleep(for: .seconds(3))
                exportStatus = .idle
            } catch {
                exportStatus = .idle
            }
        }
    }

    private func deleteData() {
        Task {
            await DatabaseManager.shared.deleteAllData()
            await MainActor.run { onDataDeleted() }
        }
    }

    private func isoDate() -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: Date())
    }
}

// MARK: – Categories pane

private struct TrackedApp: Identifiable {
    let bundleID: String
    let appName: String
    var id: String { bundleID }
}

private struct CategoriesPane: View {
    @State private var apps: [TrackedApp] = []
    @State private var overrides: [String: AppCategory] = [:]
    @State private var searchText = ""
    @State private var loading = true

    private var filtered: [TrackedApp] {
        searchText.isEmpty ? apps : apps.filter {
            $0.appName.localizedCaseInsensitiveContains(searchText) ||
            $0.bundleID.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 13))
                TextField("Search apps…", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.background)

            Divider()

            if loading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if apps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 32))
                        .foregroundStyle(.tertiary)
                    Text("No apps tracked yet")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filtered) { app in
                    AppCategoryRow(
                        app: app,
                        category: overrides[app.bundleID] ?? AppCategory.from(bundleID: app.bundleID),
                        isOverridden: overrides[app.bundleID] != nil
                    ) { newCat in
                        AppCategoryOverrides.shared.set(newCat, for: app.bundleID)
                        overrides[app.bundleID] = newCat
                    } onReset: {
                        AppCategoryOverrides.shared.remove(for: app.bundleID)
                        overrides.removeValue(forKey: app.bundleID)
                    }
                }
                .listStyle(.inset)
            }
        }
        .task {
            let raw = await DatabaseManager.shared.allTrackedApps()
            apps = raw.map { TrackedApp(bundleID: $0.bundleID, appName: $0.appName) }
            // Load current overrides
            var map: [String: AppCategory] = [:]
            for a in apps {
                if let cat = AppCategoryOverrides.shared.category(for: a.bundleID) {
                    map[a.bundleID] = cat
                }
            }
            overrides = map
            loading = false
        }
    }
}

private struct AppCategoryRow: View {
    let app: TrackedApp
    let category: AppCategory
    let isOverridden: Bool
    let onChange: (AppCategory) -> Void
    let onReset: () -> Void

    @State private var icon: NSImage?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let icon {
                    Image(nsImage: icon).resizable().scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.secondary.opacity(0.15))
                }
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.appName)
                        .font(.system(size: 13, weight: .medium))
                    if isOverridden {
                        Text("custom")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.8))
                            .clipShape(Capsule())
                    }
                }
                Text(app.bundleID)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Spacer()

            Menu {
                ForEach(AppCategory.allCases, id: \.self) { cat in
                    Button {
                        onChange(cat)
                    } label: {
                        Label(cat.displayName, systemImage: cat.icon)
                    }
                }
                if isOverridden {
                    Divider()
                    Button("Reset to Default", role: .destructive) { onReset() }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: category.icon)
                        .font(.system(size: 11))
                    Text(category.displayName)
                        .font(.system(size: 12))
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.background)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(.separator, lineWidth: 0.5))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
        .padding(.vertical, 4)
        .onAppear { loadIcon() }
    }

    private func loadIcon() {
        guard icon == nil else { return }
        let bid = app.bundleID
        DispatchQueue.global(qos: .utility).async {
            let img = NSWorkspace.shared
                .urlForApplication(withBundleIdentifier: bid)
                .map { NSWorkspace.shared.icon(forFile: $0.path) }
            DispatchQueue.main.async { icon = img }
        }
    }
}

// MARK: – About pane

private struct AboutPane: View {
    private var version: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        PaneScroll(title: "About") {
            VStack(spacing: 20) {
                Group {
                    if let icon = NSImage(named: "AppIcon") {
                        Image(nsImage: icon).resizable()
                    } else {
                        Image(systemName: "square.grid.3x3.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(.green)
                    }
                }
                .frame(width: 80, height: 80)

                VStack(spacing: 4) {
                    Text("Heatmap")
                        .font(.system(size: 20, weight: .semibold))
                    Text("Version \(version)")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)

            SettingsSection(title: "Details") {
                LabeledContent("Version", value: version)
                    .padding(.vertical, 2)
            }
        }
    }
}

// MARK: – Reusable layout components

private struct PaneScroll<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                content()
            }
            .padding(24)
        }
    }
}

private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.bottom, 8)

            VStack(spacing: 0) {
                content()
            }
            .padding(.horizontal, 16)
            .background(.background.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.separator, lineWidth: 0.5))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SettingsToggleRow: View {
    let label: String
    let description: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.system(size: 13))
                Text(description).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: $isOn).labelsHidden()
        }
        .padding(.vertical, 10)
        rowDivider()
    }
}

private struct SettingsPickerRow<T: Hashable>: View {
    let label: String
    let description: String
    @Binding var selection: T
    let options: [T]
    let optionLabel: (T) -> String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.system(size: 13))
                Text(description).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Picker("", selection: $selection) {
                ForEach(options, id: \.self) { opt in
                    Text(optionLabel(opt)).tag(opt)
                }
            }
            .labelsHidden()
            .fixedSize()
        }
        .padding(.vertical, 10)
    }
}

@ViewBuilder
private func rowDivider() -> some View {
    Divider().padding(.leading, 0).opacity(0.5)
}
