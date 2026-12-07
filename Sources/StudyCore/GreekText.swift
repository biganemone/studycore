import Foundation

/// Greek normalisation, matching the pipelines' greek.py (ancient-languages `pipeline/greek.py`,
/// and greek-tutor `pipeline/scripts/greek.py`, which adds `answer_key`). Three levels:
///
/// - `lexKey`: the dictionary lookup key. Accents and breathings kept, grave → acute, macrons and
///   breves dropped, elision marks dropped, lower case, final sigma folded: "Λῡ́ω" → "λύω", "τὸν" → "τόν".
/// - `bare`: no diacritics at all, final sigma folded; the fallback lookup key. "Ἀθήνῃσι" → "αθηνησι".
/// - `answerKey`: for grading typed Greek against an answer. Like `lexKey` (grave = acute, macrons
///   ignored, case and final sigma folded) but elision kept as ’ and punctuation turned into spaces;
///   accents, breathings and iota subscripts still count.
public enum GreekText {
    static let grave: Unicode.Scalar = "\u{0300}"
    static let acute: Unicode.Scalar = "\u{0301}"
    static let quantity: Set<Unicode.Scalar> = ["\u{0304}", "\u{0306}"]  // macron, breve
    /// Modifier apostrophe, right single quote, apostrophe, koronis.
    static let elision: Set<Unicode.Scalar> = ["\u{02BC}", "\u{2019}", "'", "\u{1FBD}"]

    /// The lexicon lookup key (greek.py `lex_key`).
    public static func lexKey(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in s.decomposedStringWithCanonicalMapping.unicodeScalars {
            if quantity.contains(u) || elision.contains(u) { continue }
            let ch = u == grave ? acute : u
            if isLetterOrMark(ch) { out.append(ch) }
        }
        return foldSigma(String(out).precomposedStringWithCanonicalMapping.lowercased())
    }

    /// No diacritics, final sigma folded (greek.py `bare`).
    public static func bare(_ s: String) -> String {
        let kept = s.decomposedStringWithCanonicalMapping.unicodeScalars.filter { u in
            if elision.contains(u) { return false }
            switch u.properties.generalCategory {
            case .uppercaseLetter, .lowercaseLetter, .otherLetter: return true
            default: return false
            }
        }
        return foldSigma(String(String.UnicodeScalarView(kept)).lowercased())
    }

    /// The normalised form of typed Greek, for comparing with an answer (greek.py `answer_key`).
    /// "Ὁ Κῦρος ὀλίγους τῶν λοχαγῶν μετεπέμψατο." and "ὁ κῦρος ὀλίγους τῶν λοχαγῶν μετεπέμψατο"
    /// compare equal; "λόγος" and "λογος" don't.
    public static func answerKey(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in s.decomposedStringWithCanonicalMapping.unicodeScalars where !quantity.contains(u) {
            out.append(elision.contains(u) ? "\u{2019}" : (u == grave ? acute : u))
        }
        var t = foldSigma(String(out).precomposedStringWithCanonicalMapping.lowercased())
        t = punctuation.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: " ")
        return t.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// The Greek words of a text, in order, each with its elision mark if it has one (greek.py `WORD_RE`).
    public static func words(_ text: String) -> [String] {
        let ns = text as NSString
        return wordPattern.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range) }
    }

    // MARK: -

    private static func foldSigma(_ s: String) -> String { s.replacingOccurrences(of: "ς", with: "σ") }

    /// Python: unicodedata category starting with L or M, except Lm.
    private static func isLetterOrMark(_ u: Unicode.Scalar) -> Bool {
        switch u.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .otherLetter,
             .nonspacingMark, .spacingMark, .enclosingMark: return true
        default: return false
        }
    }

    // greek.py answer_key: [.,;:·;!?··"“”‘()\[\]—–-]+ → " "
    private static let punctuation = try! NSRegularExpression(
        pattern: "[.,;:\u{00B7}\u{037E}!?\u{0387}\"\u{201C}\u{201D}\u{2018}()\\[\\]\u{2014}\u{2013}-]+")

    private static let wordPattern = try! NSRegularExpression(
        pattern: "[\u{0370}-\u{03FF}\u{1F00}-\u{1FFF}\u{0300}-\u{036F}]+[\u{02BC}\u{2019}'\u{1FBD}]?")
}
