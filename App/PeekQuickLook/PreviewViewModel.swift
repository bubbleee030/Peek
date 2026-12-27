import Foundation
import PeekCore

@MainActor
final class PreviewViewModel: ObservableObject {
    enum State {
        case loading
        case loaded(PreviewContents)
        case failed(String)
    }

    /// One visible line of the tree.
    struct Row: Identifiable {
        enum Kind {
            case item(PreviewItem)
            /// Stands in for a folder's contents: "Empty", or why it can't be read.
            case note(String)
        }
        let id: String
        let kind: Kind
        let depth: Int
    }

    let url: URL
    @Published private(set) var state: State = .loading
    @Published private(set) var rows: [Row] = []

    private var expanded: Set<PreviewItem.ID> = []
    /// Subfolders are read from disk the first time they are opened.
    private var folderContents: [PreviewItem.ID: Result<[PreviewItem], ContentSourceError>] = [:]
    private var tasks: [Task<PreviewContents, any Error>] = []

    init(url: URL) { self.url = url }

    var title: String { url.lastPathComponent }

    func load() async {
        // Quick Look picks Peek by file type, so an archive with an unusual
        // extension still arrives here.
        let source = SourceFactory.source(for: url) ?? ArchiveSource(url: url)
        do {
            let contents = try await read(source)
            // A lone top-level folder (the usual shape of a zipped project) starts open.
            if contents.items.count == 1, let only = contents.items.first, only.children != nil {
                expanded.insert(only.id)
            }
            state = .loaded(contents)
            rebuildRows()
        } catch let error as ContentSourceError {
            state = .failed(error.message)
        } catch is CancellationError {
            // The preview is gone; nothing to show.
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func cancel() {
        tasks.forEach { $0.cancel() }
        tasks = []
    }

    func isExpanded(_ item: PreviewItem) -> Bool { expanded.contains(item.id) }

    func toggle(_ item: PreviewItem) {
        guard item.isExpandable else { return }
        if expanded.remove(item.id) == nil {
            expanded.insert(item.id)
            if item.children == nil, folderContents[item.id] == nil, let url = item.url {
                Task { await loadFolder(item.id, at: url) }
            }
        }
        rebuildRows()
    }

    private func loadFolder(_ id: PreviewItem.ID, at url: URL) async {
        do {
            folderContents[id] = .success(try await read(FolderSource(url: url)).items)
        } catch let error as ContentSourceError {
            folderContents[id] = .failure(error)
        } catch { return }
        rebuildRows()
    }

    private func read(_ source: any ContentSource) async throws -> PreviewContents {
        let task = Task.detached(priority: .userInitiated) { try source.read() }
        tasks.append(task)
        return try await task.value
    }

    /// Flattens the open parts of the tree, so the list stays lazy even for
    /// folders with thousands of items.
    private func rebuildRows() {
        guard case .loaded(let contents) = state else { return }
        var rows: [Row] = []
        func append(_ items: [PreviewItem], depth: Int) {
            for item in items {
                rows.append(Row(id: item.id, kind: .item(item), depth: depth))
                guard item.isExpandable, expanded.contains(item.id) else { continue }
                if let children = item.children {
                    append(children, depth: depth + 1)
                    continue
                }
                let note: String
                switch folderContents[item.id] {
                case .success(let children) where !children.isEmpty:
                    append(children, depth: depth + 1)
                    continue
                case .success: note = "Empty"
                case .failure(let error): note = error.message
                case nil: note = "Loading…"
                }
                rows.append(Row(id: item.id + "/\u{0}note", kind: .note(note), depth: depth + 1))
            }
        }
        append(contents.items, depth: 0)
        self.rows = rows
    }
}

private extension ContentSourceError {
    var message: String {
        switch self {
        case .cannotRead(let message), .unsupported(let message): return message
        }
    }
}
