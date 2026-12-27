import Foundation

/// One row in a preview listing — a child of a folder, or an entry in an archive.
public struct PreviewItem: Equatable, Identifiable, Sendable {
    /// Unique across a whole expanded tree, where two folders may both hold a
    /// "README.md".
    public var id: String { url?.path ?? path }
    public let name: String
    /// Unique within a listing: the entry's path inside an archive ("sub/b.txt"),
    /// or just the name for a folder's direct children.
    public let path: String
    public let isDirectory: Bool
    /// A directory Finder presents as a single file (.app, .pages, …).
    public let isPackage: Bool
    public let sizeBytes: Int64
    public let modified: Date?
    /// Full on-disk location, for items that exist as real files (folder children).
    /// `nil` for archive entries, which have no path on disk to fetch an icon from.
    public let url: URL?
    /// Nested entries of an archive folder, sorted. `nil` for files and for
    /// folder children (which are read from disk when expanded).
    public let children: [PreviewItem]?

    /// Whether the row can be opened in place to show what is inside.
    public var isExpandable: Bool {
        guard isDirectory, !isPackage else { return false }
        return url != nil || children?.isEmpty == false
    }

    public init(name: String, isDirectory: Bool, sizeBytes: Int64, modified: Date?,
                url: URL? = nil, path: String? = nil, children: [PreviewItem]? = nil,
                isPackage: Bool = false) {
        self.name = name
        self.path = path ?? name
        self.isDirectory = isDirectory
        self.isPackage = isPackage
        self.sizeBytes = sizeBytes
        self.modified = modified
        self.url = url
        self.children = children
    }
}

/// The result of reading a folder or archive.
public struct PreviewContents: Equatable, Sendable {
    /// Why a listing ends early.
    public enum StopReason: Equatable, Sendable {
        /// The archive is cut off or corrupt past this point.
        case damaged
        /// Reading on would have kept the user waiting too long.
        case timeLimit
    }

    public let items: [PreviewItem]
    public let totalSize: Int64
    /// `nil` when everything was listed.
    public let stopReason: StopReason?
    public var count: Int { items.count }

    public init(items: [PreviewItem], totalSize: Int64, stopReason: StopReason? = nil) {
        self.items = items
        self.totalSize = totalSize
        self.stopReason = stopReason
    }
}
