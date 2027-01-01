import AppKit
import SwiftUI

extension SessionHistory {
    /// `$skill` and `/command`: only listed names are marked, and the text stays.
    @MainActor
    static func checkSkillMentions() {
        let before = SuggestionUpdates.shared.words
        defer { SuggestionUpdates.shared.words = before }
        SuggestionUpdates.shared.words = ["$review", "$plum:water", "/compact"]
        func found(_ text: String) -> [String] { Mentions.ranges(in: text).map { (text as NSString).substring(with: $0) } }
        precondition(found("$review, then ($plum:water). /compact") == ["$review", "$plum:water", "/compact"])
        precondition(found("$PATH $reviewer a$review /compact/x `$review`").isEmpty)

        let text = NSMutableAttributedString(string: "use $review now")
        Mentions.apply(to: text)
        precondition(text.attribute(.mention, at: 4, effectiveRange: nil) != nil && text.string == "use $review now")
        text.replaceCharacters(in: NSRange(location: 11, length: 0), with: "x")
        Mentions.apply(to: text)
        precondition(text.attribute(.mention, at: 4, effectiveRange: nil) == nil && text.attribute(.kern, at: 4, effectiveRange: nil) == nil)
    }
}

