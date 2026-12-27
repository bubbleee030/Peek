import Foundation

/// Decodes archive entry names. Modern archives use UTF-8, but older Windows
/// tools store names in the system code page without saying which. One encoding
/// is chosen for the whole archive: the first that can decode every name.
struct NameDecoder {
    private let encoding: String.Encoding

    init(names: [Data], preferredLanguages: [String]) {
        let legacy = names.filter { String(data: $0, encoding: .utf8) == nil }
        encoding = Self.candidates(for: preferredLanguages).first { candidate in
            legacy.allSatisfy { String(data: $0, encoding: candidate) != nil }
        } ?? .isoLatin1
    }

    func decode(_ name: Data) -> String {
        String(data: name, encoding: .utf8)
            ?? String(data: name, encoding: encoding)
            ?? String(decoding: name, as: UTF8.self)
    }

    /// The byte ranges overlap heavily, so the user's own languages go first.
    private static func candidates(for languages: [String]) -> [String.Encoding] {
        let traditional = encoding(.big5_HKSCS_1999), simplified = encoding(.GB_18030_2000)
        let japanese = encoding(.dosJapanese), korean = encoding(.dosKorean)
        var ordered: [String.Encoding] = languages.compactMap { language in
            if language.hasPrefix("zh-Hans") || language.hasPrefix("zh-CN") { return simplified }
            if language.hasPrefix("zh") { return traditional }
            if language.hasPrefix("ja") { return japanese }
            if language.hasPrefix("ko") { return korean }
            return nil
        }
        for fallback in [traditional, japanese, korean, simplified] where !ordered.contains(fallback) {
            ordered.append(fallback)
        }
        return ordered
    }

    private static func encoding(_ value: CFStringEncodings) -> String.Encoding {
        String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(value.rawValue)))
    }
}
