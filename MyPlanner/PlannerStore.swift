import Foundation
import Observation
import WebKit
import WidgetKit

/// Stands between the planner page and the files: answers the page, watches iCloud, and tells
/// every open window when something changed.
@MainActor @Observable
final class PlannerStore {
    var isImporting = false
    var message: String?

    @ObservationIgnored private let disk = PlannerDisk()
    @ObservationIgnored private var docs: PlannerDocs = [:]
    @ObservationIgnored private var opening: Task<Void, Error>?
    @ObservationIgnored private var writes = 0
    @ObservationIgnored private var reload: Task<Void, Never>?
    @ObservationIgnored private let query = NSMetadataQuery()
    @ObservationIgnored private let pages = NSHashTable<WKWebView>.weakObjects()

    func add(_ page: WKWebView) { pages.add(page) }

    // MARK: Answering the page

    private struct Request: Decodable {
        var op: String
        var collection, id, text, from: String?
        var data: JSON?
        var replace: Bool?
    }

    private struct Reply: Encodable {
        var docs: PlannerDocs?
        var cloud, health: Bool?
        var miles: [String: Double]?
        var doc: JSON?
        var error: String?
    }

    func answer(_ text: String) async -> String {
        var reply = Reply()
        do {
            let request = try JSONDecoder().decode(Request.self, from: Data(text.utf8))
            switch request.op {
            case "start":
                try await open()
                reply.docs = docs
                reply.cloud = await disk.isCloud
                reply.health = Walking.isAvailable
            case "miles":
                reply.miles = try await Walking.miles(from: request.from ?? "")
            case "write":
                guard let collection = request.collection, let id = request.id, let data = request.data else { throw CocoaError(.coderReadCorrupt) }
                reply.doc = try await write(collection, id, data, replace: request.replace ?? false)
            case "delete":
                guard let collection = request.collection, let id = request.id else { throw CocoaError(.coderReadCorrupt) }
                writes += 1
                try await disk.delete(collection, id)
                writes += 1
                docs[collection]?[id] = nil
                tell([collection])
            case "copy":
                Clipboard.copy(request.text ?? "")
            case "import":
                isImporting = true
            default:
                throw CocoaError(.featureUnsupported)
            }
        } catch {
            reply.error = error.localizedDescription
        }
        return (try? String(decoding: JSONEncoder().encode(reply), as: UTF8.self)) ?? #"{"error":"Could not reply"}"#
    }

    private func write(_ collection: String, _ id: String, _ data: JSON, replace: Bool) async throws -> JSON {
        writes += 1
        let doc = try await disk.write(collection, id, data, replace: replace)
        writes += 1
        docs[collection, default: [:]][id] = doc
        tell([collection])
        return doc
    }

    // MARK: Opening and watching

    private func open() async throws {
        let task = opening ?? Task {
            try await disk.open()
            docs = await disk.readAll(known: [:])
            shareWord()
            if await disk.isCloud { watch() }
        }
        opening = task
        do { try await task.value } catch { opening = nil; throw error }
    }

    private func watch() {
        query.searchScopes = [NSMetadataQueryUbiquitousDocumentsScope]
        query.predicate = NSPredicate(format: "%K LIKE '*.json'", NSMetadataItemFSNameKey)
        for name in [Notification.Name.NSMetadataQueryDidFinishGathering, .NSMetadataQueryDidUpdate] {
            NotificationCenter.default.addObserver(forName: name, object: query, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.cloudChanged() }
            }
        }
        query.start()
    }

    /// iCloud often reports many files in a row, so this waits for a short pause and reads once.
    private func cloudChanged() {
        reload?.cancel()
        reload = Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            query.disableUpdates()
            var missing: [URL] = [], clashing: [URL] = []
            for case let item as NSMetadataItem in query.results {
                guard let url = item.value(forAttribute: NSMetadataItemURLKey) as? URL else { continue }
                if item.value(forAttribute: NSMetadataUbiquitousItemDownloadingStatusKey) as? String != NSMetadataUbiquitousItemDownloadingStatusCurrent { missing.append(url) }
                if item.value(forAttribute: NSMetadataUbiquitousItemHasUnresolvedConflictsKey) as? Bool == true { clashing.append(url) }
            }
            query.enableUpdates()
            await disk.download(missing)
            await disk.settleConflicts(clashing)
            let before = writes
            let new = await disk.readAll(known: docs)
            // Something was saved while reading, so this picture is already old: look again.
            guard before == writes else { return cloudChanged() }
            let changed = PlannerFiles.changes(from: docs, to: new)
            docs = new
            tell(changed)
        }
    }

    /// Passes the changed collections to every open window, and the word to the widget.
    private func tell(_ collections: Set<String>) {
        guard !collections.isEmpty else { return }
        let part = Dictionary(uniqueKeysWithValues: collections.map { ($0, docs[$0] ?? [:]) })
        guard let text = try? String(decoding: JSONEncoder().encode(part), as: UTF8.self) else { return }
        for page in pages.allObjects {
            page.callAsyncJavaScript("window.plannerChanged?.(text)", arguments: ["text": text], in: nil, in: .page) { _ in }
        }
        if collections.contains("settings") { shareWord() }
    }

    private func shareWord() {
        let word = docs["settings"]?["main"]?["word"]?.text ?? ""
        guard word != SharedWord.current else { return }
        SharedWord.current = word
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Saves a journal line that is still being typed, just before the app goes to the background.
    func flush() {
        for page in pages.allObjects {
            page.callAsyncJavaScript("dispatchEvent(new Event('plannerflush'))", in: nil, in: .page) { _ in }
        }
    }

    // MARK: Bringing data in

    func bringIn(_ result: Result<URL, Error>) {
        Task {
            do {
                let url = try result.get()
                let isOutside = url.startAccessingSecurityScopedResource()
                defer { if isOutside { url.stopAccessingSecurityScopedResource() } }
                let new = try PlannerFiles.parseImport(Data(contentsOf: url))
                try await open()
                var count = 0
                for (collection, items) in new {
                    for (id, doc) in items {
                        _ = try await write(collection, id, doc, replace: true)
                        count += 1
                    }
                }
                message = "\(count) items brought in."
            } catch is CancellationError {
            } catch CocoaError.userCancelled {
            } catch is PlannerFiles.BadImport, is DecodingError {
                message = "That file isn't a planner export, so nothing was changed."
            } catch {
                message = "Bringing in your data stopped early: \(error.localizedDescription) You can safely try again."
            }
        }
    }
}
