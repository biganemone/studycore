import Foundation

/// Latin normalisation, matching latin-tutor's pipeline/latin_text.py (and ancient-languages'
/// pipeline/latin.py): lookup keys ignore case, macrons and breves, æ/œ, i/j and u/v, and D'Ooge's
/// stress mark (´); answers are compared word by word on those keys, punctuation ignored.
public enum LatinText {
    /// "Cælum" → "caelum", "ejus" → "eius", "virumque" → "uirumque", "laudō" → "laudo", "dico#2" → "dico".
    public static func key(_ word: String) -> String {
        var w = stripMarks(clean(word)).lowercased()
        w.removeAll { $0 == "_" || $0 == "^" || $0 == "-" }
        if let r = w.range(of: #"#?\d+$"#, options: .regularExpression) { w.removeSubrange(r) }
        var out = ""
        for ch in w {
            switch ch {
            case "j": out.append("i")
            case "v": out.append("u")
            case "æ": out.append("ae")
            case "œ": out.append("oe")
            default: out.append(ch)
            }
        }
        return out
    }

    /// The normalised form of a typed answer: the keys of its Latin words, in order.
    /// "Fīliae, puellae!" and "filiae puellae" compare equal.
    public static func answerKey(_ text: String) -> String {
        words(clean(text)).map(key).joined(separator: " ")
    }

    /// Display form: the stress mark gone, whitespace collapsed, macrons kept.
    public static func clean(_ s: String) -> String {
        s.replacingOccurrences(of: "´", with: "")
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Marks removed: "ā" → "a", "ŭ" → "u" (ligatures kept: "æ").
    public static func stripMarks(_ s: String) -> String {
        let decomposed = s.decomposedStringWithCanonicalMapping
        let kept = decomposed.unicodeScalars.filter { !isCombining($0) }
        return String(String.UnicodeScalarView(kept)).precomposedStringWithCanonicalMapping
    }

    private static func isCombining(_ u: Unicode.Scalar) -> Bool {
        switch u.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark: return true
        default: return false
        }
    }

    // The pipeline's WORD pattern: letters (Latin-1, Latin Extended-A/B, macron/breve
    // vowels) and the stress mark, with an optional apostrophe suffix.
    private static let wordPattern = try! NSRegularExpression(
        pattern: "[A-Za-zÀ-ÖØ-öø-ÿĀ-žǢǣȲȳḗ-ỿ´]+(?:['’][A-Za-z]+)?")

    /// The Latin words of a text, in order.
    public static func words(_ text: String) -> [String] {
        let ns = text as NSString
        return wordPattern.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range) }
    }
}
