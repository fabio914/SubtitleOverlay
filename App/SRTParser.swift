import Foundation

struct Cue: Equatable {
    var start: TimeInterval
    var end: TimeInterval
    var text: String
}

enum SRTError: LocalizedError {
    case noCues

    var errorDescription: String? { "No subtitles were found in this file." }
}

enum SRTParser {
    static func parse(_ data: Data) throws -> [Cue] {
        let cues = parse(decode(data))
        guard !cues.isEmpty else { throw SRTError.noCues }
        return cues
    }

    /// Anchors on the "-->" lines instead of on blank lines, so blank lines inside a subtitle,
    /// missing blank lines between subtitles and missing index numbers are all tolerated.
    static func parse(_ string: String) -> [Cue] {
        let lines = string
            .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let timings = lines.indices.compactMap { index in
            timing(lines[index]).map { (line: index, start: $0.0, end: $0.1) }
        }

        var cues: [Cue] = []
        for (n, timing) in timings.enumerated() {
            var textEnd = lines.count
            if n + 1 < timings.count {
                textEnd = timings[n + 1].line
                // The number right above the next timing line is that subtitle's index.
                if textEnd - 1 > timing.line, Int(lines[textEnd - 1]) != nil { textEnd -= 1 }
            }
            let text = lines[(timing.line + 1)..<textEnd]
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty, timing.end > timing.start {
                cues.append(Cue(start: timing.start, end: timing.end, text: text))
            }
        }
        return cues.sorted { $0.start < $1.start }
    }

    /// Old subtitle files are often not UTF-8, so fall back to detecting the encoding.
    static func decode(_ data: Data) -> String {
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
           let string = String(data: data, encoding: .utf16) {
            return string
        }
        if let string = String(data: data, encoding: .utf8) {
            return string.hasPrefix("\u{FEFF}") ? String(string.dropFirst()) : string
        }
        var converted: NSString?
        let encoding = NSString.stringEncoding(
            for: data,
            encodingOptions: [.allowLossyKey: false],
            convertedString: &converted,
            usedLossyConversion: nil
        )
        if encoding != 0, let converted { return converted as String }
        return String(data: data, encoding: .isoLatin1) ?? ""
    }

    private static func timing(_ line: String) -> (TimeInterval, TimeInterval)? {
        guard let arrow = line.range(of: "-->"),
              let start = timestamp(line[..<arrow.lowerBound]),
              let end = timestamp(line[arrow.upperBound...]) else { return nil }
        return (start, end)
    }

    /// Parses "HH:MM:SS,mmm". The hours are optional and "." works as the decimal separator.
    private static func timestamp(_ string: Substring) -> TimeInterval? {
        // Anything after the first space is positioning, such as "X1:100 X2:200".
        guard let token = string.split(separator: " ").first else { return nil }
        let parts = token.replacingOccurrences(of: ",", with: ".").split(separator: ":")
        guard (2...3).contains(parts.count) else { return nil }
        var seconds: TimeInterval = 0
        for part in parts {
            guard let value = TimeInterval(part), value >= 0, value.isFinite else { return nil }
            seconds = seconds * 60 + value
        }
        return seconds
    }
}

extension Cue {
    /// The text with <i>, <b> and <u> applied, and any other markup removed. <font color> is
    /// dropped on purpose: the app's own colour setting decides the colour.
    var attributedText: AttributedString {
        var result = AttributedString()
        var italic = 0, bold = 0, underline = 0
        var rest = text.replacing(/\{\\[^}]*\}/, with: "")[...]

        func append(_ string: Substring) {
            var run = AttributedString(string)
            var intent: InlinePresentationIntent = []
            if italic > 0 { intent.insert(.emphasized) }
            if bold > 0 { intent.insert(.stronglyEmphasized) }
            if !intent.isEmpty { run.inlinePresentationIntent = intent }
            if underline > 0 { run.underlineStyle = .single }
            result += run
        }

        while let match = rest.firstMatch(of: /<(\/?)([A-Za-z]+)[^<>]*>/) {
            append(rest[..<match.range.lowerBound])
            let change = match.1.isEmpty ? 1 : -1
            switch match.2.lowercased() {
            case "i": italic = max(0, italic + change)
            case "b": bold = max(0, bold + change)
            case "u": underline = max(0, underline + change)
            default: break
            }
            rest = rest[match.range.upperBound...]
        }
        append(rest)
        return result
    }
}
