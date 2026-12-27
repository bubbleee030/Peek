import Foundation
import CLibArchive

public struct ArchiveSource: ContentSource {
    public let url: URL
    private let preferredLanguages: [String]
    private let timeLimit: TimeInterval

    /// - Parameters:
    ///   - preferredLanguages: Decides which legacy encoding to try first for
    ///     names that aren't Unicode.
    ///   - timeLimit: Listing a compressed tarball means decompressing all of
    ///     it, so reading stops here and returns what it has.
    public init(url: URL, preferredLanguages: [String] = Locale.preferredLanguages, timeLimit: TimeInterval = 3) {
        self.url = url
        self.preferredLanguages = preferredLanguages
        self.timeLimit = timeLimit
    }

    private static let OK: Int32 = 0          // ARCHIVE_OK
    private static let EOF: Int32 = 1         // ARCHIVE_EOF
    private static let WARN: Int32 = -20      // ARCHIVE_WARN: entry is usable
    private static let filterNone: Int32 = 0  // ARCHIVE_FILTER_NONE
    private static let AE_IFMT: UInt16 = 0o170000
    private static let AE_IFDIR: UInt16 = 0o040000

    private struct Entry {
        let name: Data
        let isDirectory: Bool
        let size: Int64
        let modified: Date?
    }

    /// How draining one entry's data ended.
    private enum Drain { case finished(Int64), damaged(Int64), timeLimit(Int64) }

    public func read() throws -> PreviewContents {
        guard let archive = archive_read_new() else {
            throw ContentSourceError.cannotRead("Could not allocate archive reader")
        }
        defer { archive_read_free(archive) }
        archive_read_support_filter_all(archive)
        if isSingleCompressedFile {
            // Every-format detection lets weak bidders (e.g. mtree) misclaim a
            // gzipped text file. A gzipped tar still wins the tar bid; anything
            // else falls to `raw`, which yields the single decompressed file.
            archive_read_support_format_tar(archive)
            archive_read_support_format_raw(archive)
        } else {
            archive_read_support_format_all(archive)
        }

        let openResult = url.path.withCString { archive_read_open_filename(archive, $0, 64 * 1024) }
        guard openResult == Self.OK else {
            throw ContentSourceError.cannotRead(Self.errorString(archive) ?? "Could not open archive")
        }

        let deadline = Date().addingTimeInterval(timeLimit)
        var entries: [Entry] = []
        var stopReason: PreviewContents.StopReason?

        while stopReason == nil {
            try Task.checkCancellation()
            if Date() >= deadline { stopReason = .timeLimit; break }

            var next: OpaquePointer?
            let result = archive_read_next_header(archive, &next)
            if result == Self.EOF { break }
            guard result == Self.OK || result == Self.WARN, let entry = next else {
                // Show what was readable; only an archive with nothing to show is an error.
                guard !entries.isEmpty else {
                    throw ContentSourceError.cannotRead(Self.errorString(archive) ?? "This archive is damaged")
                }
                stopReason = .damaged
                break
            }
            guard let rawName = archive_entry_pathname(entry) else { continue }

            var name = Data(bytes: rawName, count: strlen(rawName))
            let filetype = archive_entry_filetype(entry)
            let isDirectory = (filetype & Self.AE_IFMT) == Self.AE_IFDIR || name.last == UInt8(ascii: "/")
            var size = Int64(archive_entry_size(entry))
            let mtime = archive_entry_mtime(entry)
            // Raw entries (a bare .gz) carry no name or size: tar always sets one.
            let isRaw = isSingleCompressedFile && archive_entry_size_is_set(entry) == 0

            // Uncompressed containers seek past data. Compressed ones must be
            // decompressed to reach the next header, so do that in steps that
            // can be cancelled.
            if isRaw || archive_filter_code(archive, 0) != Self.filterNone {
                let measured: Int64
                switch try Self.drain(archive, until: deadline) {
                case .finished(let bytes): measured = bytes
                case .damaged(let bytes): measured = bytes; stopReason = .damaged
                case .timeLimit(let bytes): measured = bytes; stopReason = .timeLimit
                }
                if isRaw {
                    name = Data((url.lastPathComponent as NSString).deletingPathExtension.utf8)
                    size = measured
                }
            }
            entries.append(Entry(name: name, isDirectory: isDirectory, size: size,
                                 modified: mtime > 0 ? Date(timeIntervalSince1970: TimeInterval(mtime)) : nil))
        }

        let decoder = NameDecoder(names: entries.map(\.name), preferredLanguages: preferredLanguages)
        let tree = TreeBuilder()
        for entry in entries {
            tree.add(path: decoder.decode(entry.name), isDirectory: entry.isDirectory,
                     size: entry.size, modified: entry.modified)
        }
        return PreviewContents(items: tree.items(), totalSize: tree.totalSize, stopReason: stopReason)
    }

    /// A lone compressed file ("notes.txt.gz") rather than a compressed tarball.
    private var isSingleCompressedFile: Bool {
        let name = url.lastPathComponent.lowercased() as NSString
        return ["gz", "xz", "bz2"].contains(name.pathExtension)
            && (name.deletingPathExtension as NSString).pathExtension != "tar"
    }

    /// Reads through the current entry's data, counting it.
    private static func drain(_ archive: OpaquePointer, until deadline: Date) throws -> Drain {
        var total: Int64 = 0
        while true {
            try Task.checkCancellation()
            if Date() >= deadline { return .timeLimit(total) }
            var buffer: UnsafeRawPointer?
            var size = 0
            var offset: Int64 = 0
            let result = archive_read_data_block(archive, &buffer, &size, &offset)
            if result == EOF { return .finished(total) }
            guard result == OK || result == WARN else { return .damaged(total) }
            total += Int64(size)
        }
    }

    private static func errorString(_ archive: OpaquePointer) -> String? {
        guard let c = archive_error_string(archive) else { return nil }
        let s = String(cString: c)
        return s.isEmpty ? nil : s
    }
}

/// Assembles flat archive paths into a folder tree. Archives often omit
/// directory entries ("sub/b.txt" with no "sub/"), so parents are created on
/// demand; macOS metadata that Finder's Archive Utility also hides is dropped.
private final class TreeBuilder {
    private final class Node {
        var isDirectory = false
        var size: Int64 = 0
        var modified: Date?
        var children: [String: Node] = [:]
    }

    private static let junk: Set<String> = ["__MACOSX", ".DS_Store"]
    private let root = Node()
    private(set) var totalSize: Int64 = 0

    func add(path: String, isDirectory: Bool, size: Int64, modified: Date?) {
        let parts = path.split(separator: "/").map(String.init).filter { $0 != "." && !$0.isEmpty }
        guard !parts.isEmpty, !parts.contains(where: Self.junk.contains) else { return }

        var node = root
        for (i, part) in parts.enumerated() {
            let child = node.children[part] ?? Node()
            node.children[part] = child
            node = child
            if i < parts.count - 1 { child.isDirectory = true }
        }
        if isDirectory {
            node.isDirectory = true
        } else {
            totalSize += size - node.size // a duplicate entry replaces the earlier one
            node.size = size
        }
        node.modified = modified ?? node.modified
    }

    func items() -> [PreviewItem] { Self.items(of: root, prefix: "") }

    private static func items(of node: Node, prefix: String) -> [PreviewItem] {
        node.children.map { name, child in
            let path = prefix + name
            return PreviewItem(
                name: name,
                isDirectory: child.isDirectory,
                sizeBytes: child.isDirectory ? 0 : child.size,
                modified: child.modified,
                path: path,
                children: child.isDirectory ? items(of: child, prefix: path + "/") : nil
            )
        }
        .sorted(by: FolderSource.order)
    }
}
