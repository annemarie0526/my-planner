import Foundation

/// Reads and writes the planner folder, off the main thread and one job at a time.
/// `NSFileCoordinator` keeps the app and iCloud from touching the same file at once.
actor PlannerDisk {
    private var files: PlannerFiles?
    private(set) var isCloud = false

    /// Finds the folder: "My Planner" in iCloud Drive or, with iCloud off, a folder on this device.
    func open() throws {
        let manager = FileManager.default
        let local = URL.documentsDirectory.appending(path: "Planner")
        guard let cloud = manager.url(forUbiquityContainerIdentifier: nil)?.appending(path: "Documents") else {
            try manager.createDirectory(at: local, withIntermediateDirectories: true)
            files = PlannerFiles(root: local)
            return
        }
        try manager.createDirectory(at: cloud, withIntermediateDirectories: true)
        files = PlannerFiles(root: cloud)
        isCloud = true
        try moveIntoCloud(from: PlannerFiles(root: local))
    }

    /// Anything saved while iCloud was off joins the iCloud folder. Where both have an item, iCloud's fields win.
    private func moveIntoCloud(from local: PlannerFiles) throws {
        for (collection, docs) in local.readAll() {
            for (id, doc) in docs {
                try change(collection, id) { doc.merged(with: $0 ?? .object([:])) }
                try FileManager.default.removeItem(at: local.url(collection, id))
            }
        }
    }

    func readAll(known: PlannerDocs) -> PlannerDocs {
        files?.readAll(known: known) ?? [:]
    }

    /// Saves an item and returns what is now on disk.
    func write(_ collection: String, _ id: String, _ data: JSON, replace: Bool) throws -> JSON {
        try change(collection, id) { old in replace ? data : (old ?? .object([:])).merged(with: data) }
    }

    @discardableResult
    private func change(_ collection: String, _ id: String, _ edit: (JSON?) -> JSON) throws -> JSON {
        guard let url = try files?.url(collection, id) else { throw CocoaError(.fileNoSuchFile) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var result: Result<JSON, Error> = .failure(CocoaError(.fileWriteUnknown))
        var problem: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forMerging, error: &problem) { place in
            result = Result {
                // A file that exists but cannot be read must not be mistaken for an empty one.
                let old = FileManager.default.fileExists(atPath: place.path) ? try PlannerFiles.read(place) : nil
                let new = edit(old)
                try PlannerFiles.write(new, to: place)
                return new
            }
        }
        if let problem { throw problem }
        return try result.get()
    }

    func delete(_ collection: String, _ id: String) throws {
        guard let url = try files?.url(collection, id) else { throw CocoaError(.fileNoSuchFile) }
        var failure: Error?
        var problem: NSError?
        NSFileCoordinator().coordinate(writingItemAt: url, options: .forDeleting, error: &problem) { place in
            do { try FileManager.default.removeItem(at: place) }
            catch CocoaError.fileNoSuchFile {}
            catch { failure = error }
        }
        if let error = problem ?? failure { throw error }
    }

    func download(_ urls: [URL]) {
        for url in urls { try? FileManager.default.startDownloadingUbiquitousItem(at: url) }
    }

    /// Two devices changed the same item while apart. Their fields are combined, oldest first,
    /// so the newest change wins only where both changed the same field.
    func settleConflicts(_ urls: [URL]) {
        for url in urls {
            guard let others = NSFileVersion.unresolvedConflictVersionsOfItem(at: url), !others.isEmpty,
                  let current = NSFileVersion.currentVersionOfItem(at: url) else { continue }
            let versions = (others + [current]).sorted { ($0.modificationDate ?? .distantPast) < ($1.modificationDate ?? .distantPast) }
            var problem: NSError?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &problem) { place in
                let docs = versions.compactMap { try? PlannerFiles.read($0 === current ? place : $0.url) }
                // Not all copies are here yet: leave the conflict for the next look.
                guard docs.count == versions.count, let first = docs.first else { return }
                do {
                    try PlannerFiles.write(docs.dropFirst().reduce(first) { $0.merged(with: $1) }, to: place)
                    others.forEach { $0.isResolved = true }
                    try NSFileVersion.removeOtherVersionsOfItem(at: place)
                } catch {}
            }
        }
    }
}
