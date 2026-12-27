import SwiftUI
import AppKit
import PeekCore

struct PreviewView: View {
    @ObservedObject var model: PreviewViewModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: model.url.path))
                .resizable().frame(width: 40, height: 40)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title).font(.headline).lineLimit(1).truncationMode(.middle)
                Text(summary).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var summary: String {
        guard case .loaded(let contents) = model.state else { return " " }
        let count = "\(contents.count.formatted()) item\(contents.count == 1 ? "" : "s")"
        let size = Formatting.size(contents.totalSize)
        // A folder's total covers the files directly inside it. Measuring every
        // subfolder could take minutes, so say what is left out instead.
        let skipsSubfolders = contents.items.contains { $0.isDirectory && $0.url != nil }
        return "\(count) • \(size)" + (skipsSubfolders ? ", not counting folders" : "")
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            VStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(.secondary)
                Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).padding()
        case .loaded(let contents):
            if let reason = contents.stopReason { StopBanner(reason: reason) }
            if contents.items.isEmpty {
                Text("Empty").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ListingView(model: model)
            }
        }
    }
}

/// Says that the list is incomplete, and why.
private struct StopBanner: View {
    let reason: PreviewContents.StopReason

    var body: some View {
        Label(text, systemImage: reason == .damaged ? "exclamationmark.triangle" : "clock")
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.quaternary.opacity(0.5))
    }

    private var text: String {
        switch reason {
        case .damaged: return "This archive is damaged. Showing what could be read."
        case .timeLimit: return "This archive is large. Showing the first part of it."
        }
    }
}

private struct ListingView: View {
    @ObservedObject var model: PreviewViewModel
    @State private var selection: PreviewViewModel.Row.ID?

    var body: some View {
        List(model.rows, selection: $selection) { row in
            switch row.kind {
            case .item(let item):
                ItemRow(item: item, depth: row.depth, isExpanded: model.isExpanded(item)) { model.toggle(item) }
            case .note(let text):
                Text(text)
                    .foregroundStyle(.secondary)
                    .padding(.leading, ItemRow.indent(row.depth) + 48)
            }
        }
        .listStyle(.inset)
    }
}

private struct ItemRow: View {
    let item: PreviewItem
    let depth: Int
    let isExpanded: Bool
    let toggle: () -> Void

    static func indent(_ depth: Int) -> CGFloat { CGFloat(depth) * 18 }

    var body: some View {
        HStack(spacing: 6) {
            chevron
            Image(nsImage: FileIcon.image(for: item))
                .resizable()
                .interpolation(.high)
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
            Text(item.name)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 12)
            if let modified = item.modified {
                Text(Formatting.date(modified))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .layoutPriority(-1)
            }
            Text(item.isDirectory ? "—" : Formatting.size(item.sizeBytes))
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .trailing)
        }
        .padding(.leading, Self.indent(depth))
        .padding(.vertical, 1)
    }

    @ViewBuilder private var chevron: some View {
        if item.isExpandable {
            Button(action: toggle) {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isExpanded ? "Collapse \(item.name)" : "Expand \(item.name)")
        } else {
            Color.clear.frame(width: 18, height: 18)
        }
    }
}

private enum Formatting {
    static func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func date(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }
}
