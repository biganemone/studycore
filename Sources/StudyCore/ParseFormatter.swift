import Foundation

/// Turns a 9-position AGDT postag (e.g. "v2spma---") into readable grammar.
public enum ParseFormatter {
    private static let partOfSpeech: [Character: String] = [
        "n": "noun", "v": "verb", "t": "participle", "a": "adjective", "d": "adverb",
        "l": "article", "g": "particle", "c": "conjunction", "r": "preposition",
        "p": "pronoun", "m": "numeral", "i": "interjection", "e": "exclamation",
        "x": "irregular",
    ]
    private static let fields: [[Character: String]] = [
        [:],
        ["1": "1st person", "2": "2nd person", "3": "3rd person"],
        ["s": "singular", "p": "plural", "d": "dual"],
        ["p": "present", "i": "imperfect", "r": "perfect", "l": "pluperfect",
         "t": "future perfect", "f": "future", "a": "aorist", "e": "past"],
        ["i": "indicative", "s": "subjunctive", "o": "optative", "n": "infinitive",
         "m": "imperative", "p": "participle", "d": "gerund", "g": "gerundive", "u": "supine"],
        ["a": "active", "p": "passive", "m": "middle", "e": "middle-passive"],
        ["m": "masculine", "f": "feminine", "n": "neuter", "c": "common"],
        ["n": "nominative", "g": "genitive", "d": "dative", "a": "accusative",
         "v": "vocative", "l": "locative", "b": "ablative", "i": "instrumental"],
        ["c": "comparative", "s": "superlative"],
    ]

    /// Coptic SCRIPTORIUM tags (e.g. "N", "APST", "ACOND_PPERS").
    private static let copticTags: [String: String] = [
        "N": "noun", "NPROP": "proper noun", "V": "verb", "VBD": "verb (with object)",
        "VSTAT": "stative verb", "VIMP": "imperative", "ADV": "adverb", "NUM": "numeral",
        "ART": "article", "PPOS": "possessive article", "PDEM": "demonstrative",
        "PINT": "interrogative pronoun", "PPERS": "personal pronoun (subject)",
        "PPERO": "personal pronoun (object)", "PPERI": "independent personal pronoun",
        "PREP": "preposition", "CONJ": "conjunction", "PTC": "particle", "NEG": "negation",
        "COP": "copula", "EXIST": "existential", "IMOD": "interrogative modifier",
        "FUT": "future auxiliary", "CREL": "relative converter", "CCIRC": "circumstantial converter",
        "CFOC": "focalising converter", "CPRET": "preterite converter",
        "APST": "past auxiliary", "AAOR": "aorist auxiliary", "ACONJ": "conjunctive",
        "ACOND": "conditional", "AJUS": "jussive", "ACAUS": "causative infinitive",
        "AOPT": "optative", "APREC": "precursive", "ALIM": "limitative", "ANY": "'not yet'",
        "ANEGPST": "negative past", "ANEGAOR": "negative aorist", "ANEGOPT": "negative optative",
        "ANEGJUS": "negative jussive", "AFUTCONJ": "future conjunctive", "FM": "foreign word",
        "UNKNOWN": "unknown",
    ]

    public static func coptic(_ tag: String?) -> String {
        (tag ?? "").split(separator: "_").map { copticTags[String($0)] ?? String($0) }.joined(separator: " + ")
    }

    public static func describe(_ postag: String?) -> String {
        guard let tag = postag, tag.count >= 9 else { return "" }
        let chars = Array(tag)
        var parts: [String] = []
        if let pos = partOfSpeech[chars[0]] { parts.append(pos) }
        for i in 1..<9 {
            if let value = fields[i][chars[i]], !(chars[0] == "t" && i == 4) {
                parts.append(value)
            }
        }
        return parts.joined(separator: " · ")
    }

    private static let morpheusWords: [String: String] = [
        "nom": "nominative", "gen": "genitive", "dat": "dative", "acc": "accusative", "abl": "ablative",
        "voc": "vocative", "loc": "locative", "sg": "singular", "pl": "plural", "dual": "dual",
        "masc": "masculine", "fem": "feminine", "neut": "neuter",
        "pres": "present", "imperf": "imperfect", "fut": "future", "perf": "perfect", "plup": "pluperfect",
        "futperf": "future perfect", "aor": "aorist",
        "ind": "indicative", "subj": "subjunctive", "imperat": "imperative", "inf": "infinitive",
        "part": "participle", "gerundive": "gerundive", "supine": "supine", "opt": "optative",
        "act": "active", "pass": "passive", "mid": "middle", "mp": "middle-passive", "dep": "deponent",
        "1st": "1st person", "2nd": "2nd person", "3rd": "3rd person",
        "comp": "comparative", "superl": "superlative", "adverbial": "adverb",
    ]

    /// Morpheus's feature words ("fem nom/voc pl", "imperf ind act 2nd pl") → readable grammar
    /// ("feminine · nominative/vocative · plural").
    public static func morpheus(_ features: String?) -> String {
        (features ?? "").split(separator: " ").map { word in
            word.split(separator: "/").map { morpheusWords[String($0)] ?? String($0) }.joined(separator: "/")
        }.joined(separator: " · ")
    }

    /// The short form a learner sees beside a word: "gen. sing.", "imperf. ind. act. 2nd pl.".
    public static func morpheusShort(_ features: String?) -> String {
        let short: [String: String] = [
            "sg": "sing.", "pl": "plur.", "masc": "masc.", "fem": "fem.", "neut": "neut.",
            "pres": "pres.", "imperf": "imperf.", "fut": "fut.", "perf": "perf.", "plup": "plupf.",
            "futperf": "fut. perf.", "ind": "ind.", "subj": "subj.", "imperat": "imper.", "inf": "inf.",
            "part": "part.", "act": "act.", "pass": "pass.", "dep": "dep.", "comp": "comp.", "superl": "superl.",
            "1st": "1st", "2nd": "2nd", "3rd": "3rd",
        ]
        return (features ?? "").split(separator: " ").map { word in
            word.split(separator: "/").map { w -> String in
                let s = String(w)
                if let x = short[s] { return x }
                return ["nom", "gen", "dat", "acc", "abl", "voc", "loc"].contains(s) ? s + "." : s
            }.joined(separator: "/")
        }.joined(separator: " ")
    }
}
