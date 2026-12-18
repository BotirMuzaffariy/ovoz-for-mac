/// A dictation language: the tinyasr model that knows it, its code in that model, and how it is written.
public struct Language: Equatable, Sendable {
    public let id: String
    public let code: String
    public let model: String
    public let title: String
    /// The model writes Uzbek Latin in the new alphabet (ş, ç, ö, ğ).
    let keepsNewUzbekLetters: Bool

    private init(id: String? = nil, code: String, model: String, title: String, keepsNewUzbekLetters: Bool = false) {
        self.id = id ?? code
        self.code = code
        self.model = model
        self.title = title
        self.keepsNewUzbekLetters = keepsNewUzbekLetters
    }

    /// Adapts the model's text to the chosen alphabet.
    func written(_ text: String) -> String {
        code.hasPrefix("uz-Lat") && !keepsNewUzbekLetters ? commonUzbekLatin(text) : text
    }

    public static let all = [
        Language(code: "uz-Latn", model: "uz", title: "O'zbekcha (o' g' sh ch)"),
        Language(id: "uz-Latn-new", code: "uz-Latn", model: "uz", title: "Özbekça (ö ğ ş ç)", keepsNewUzbekLetters: true),
        Language(code: "uz-Latin-Russian", model: "uz", title: "O'zbekcha + ruscha aralash"),
        Language(code: "uz-Cyrl", model: "uz", title: "Ўзбекча (кирилл)"),
        Language(code: "ru", model: "en-ru-uk", title: "Русский"),
        Language(code: "en", model: "en-ru-uk", title: "English"),
    ]
}

/// Rewrites ş, ç, ö, ğ as the commonly used sh, ch, o', g'.
public func commonUzbekLatin(_ text: String) -> String {
    let chars = Array(text)
    var out = ""
    for (i, c) in chars.enumerated() {
        let nextIsUpper = i + 1 < chars.count && chars[i + 1].isUppercase
        switch c {
        case "ş": out += "sh"
        case "ç": out += "ch"
        case "ö": out += "o'"
        case "ğ": out += "g'"
        case "Ş": out += nextIsUpper ? "SH" : "Sh"
        case "Ç": out += nextIsUpper ? "CH" : "Ch"
        case "Ö": out += "O'"
        case "Ğ": out += "G'"
        case "ʼ", "ʻ", "’", "‘": out += "'"
        default: out.append(c)
        }
    }
    return out
}
