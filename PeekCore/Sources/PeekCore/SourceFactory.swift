import Foundation

public enum SourceFactory {
    /// Matched on the last extension, so "x.tar.gz" counts as "gz".
    public static let archiveExtensions: Set<String> = [
        "zip", "zipx", "tar", "gz", "tgz", "xz", "txz", "bz2", "tbz", "tbz2", "7z", "rar", "iso",
    ]

    public static func source(for url: URL) -> ContentSource? {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        // Packages (.app, .pages, …) are folders on disk but documents to the
        // user — leave them to native Quick Look.
        if values?.isPackage == true { return nil }
        if values?.isDirectory == true {
            return FolderSource(url: url)
        }
        if archiveExtensions.contains(url.pathExtension.lowercased()) {
            return ArchiveSource(url: url)
        }
        return nil
    }
}
