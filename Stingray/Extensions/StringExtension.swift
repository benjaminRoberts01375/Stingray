//
//  StringExtension.swift
//  Stingray
//
//  Created by Ben Roberts on 12/3/25.
//

import Foundation

/// Extend the String type to create a neatly formatted string from Ticks
extension String {
    /// Creates a neatly formatted timecode from a time interval.
    /// The most significant component is never zero-padded, and the hours component is omitted entirely for durations under an
    /// hour. Any fractional seconds are truncated
    /// ```swift
    /// String(duration: 10)   // "0:10"  (10 seconds)
    /// String(duration: 70)   // "1:10"  (1 minute, 10 seconds)
    /// String(duration: 600)  // "10:00" (10 minutes)
    /// String(duration: 3900) // "1:05:00" (1 hour, 5 minutes)
    /// ```
    /// - Parameter duration: The length of time to format, in seconds. Negative values are prefixed with a minus sign ("-0:10").
    /// NaN and infinite values produce "0:00"
    public init(from interval: TimeInterval) {
        if !interval.isFinite { // Int(:) can't handle weird cases
            self = "0:00"
            return
        }
        let totalSeconds = Int(interval)
        let sign = totalSeconds < 0 ? "-" : "" // Handle negatives
        let seconds = abs(totalSeconds)
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = (seconds % 3600) % 60
        // Hours present: show every component, padding minutes and seconds to two digits
        if hours != .zero {
            self = sign + String(format: "%d:%02d:%02d", hours, minutes, secs)
            return
        }
        // Under ten minutes: leave the minutes component unpadded (0:10 rather than 00:10)
        if minutes < 10 {
            self = sign + String(format: "%d:%02d", minutes, secs)
            return
        }
        self = sign + String(format: "%02d:%02d", minutes, secs)
    }
}

/// Extend the `String` type to convert PascalCase to words separated by spaces. Ex. "MyName" -> "My Name"
/// Made by an LLM - modified by a person
extension String {
    /// Inserts a space at each word boundary, splitting PascalCase into separate words.
    /// Existing capitalization is preserved, so the first character is left exactly as it was found.
    /// Runs of capitals, like HTTP stay together.
    /// ```swift
    /// "MyCoolMovieTitle".pascalCaseToSpaces() // "My Cool Movie Title"
    /// "myCoolMovieTitle".pascalCaseToSpaces() // "my Cool Movie Title"
    /// "MyHTTPServer".pascalCaseToSpaces()     // "My HTTP Server"
    /// ```
    /// - Returns: The spaced-out string
    public func pascalCaseToSpaces() -> String {
        // Handle empty strings
        if self.isEmpty { return self }

        let characters = Array(self)
        var result = ""
        for (index, character) in characters.enumerated() {
            // Make sure we don't add a random space at the start of the string
            if character.isUppercase && index > 0 {
                let previousIsUppercase = characters[index - 1].isUppercase
                let nextIsLowercase = index + 1 < characters.count && characters[index + 1].isLowercase
                // Break after a non-capital, or where an acronym ends and a new word starts ("HTTPServer" -> "HTTP Server")
                let previousIsSpace = characters[index - 1].isWhitespace
                if !previousIsSpace && (!previousIsUppercase || nextIsLowercase) { result.append(" ") }
            }

            // Add to string. Shouldn't be *too* bad since arrays grow by doubling the capacity
            result.append(character)
        }

        return result
    }
}

/// Formats a `Duration` into a worded format
extension String {
    /// Formats a `Duration` into a worded format
    /// - Parameter duration: Duration to convert
    public init(from duration: Duration) {
        let totalSeconds = Int(abs(duration.components.seconds))
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        let sign = duration < .zero && (hours > 0 || minutes > 0) ? "-" : "" // Handle negatives
        if hours > 0 {
            self = "\(sign)\(hours)\(hours != 1 ? " hours" : " hour") \(minutes)\(minutes != 1 ? " minutes" : " minute")"
        }
        else { self = "\(sign)\(minutes)\(minutes != 1 ? " minutes" : " minute")" }
    }

    /// A wrapper around the init(duration:) to support nils. Formats a duration into a worded format
    /// - Parameter duration: Duration to convert
    public init?(from duration: Duration?) {
        guard let duration else { return nil }
        self.init(from: duration)
    }
}

/// Convert bits to megabits per second (printed as Mbps)
extension String {
    /// Convert bits to megabits per second (printed as Mbps)
    /// - Parameter bitrate: Individual bits. Not megabits
    public init(bitrate: Int) {
        let mbps = Double(bitrate) / 1_000_000
        let formatted = mbps.formatted(.number.precision(.fractionLength(0...6)).grouping(.never)) // Avoids scientific notation
        self = "\(formatted) Mbps"
    }

    /// A wrapper around the init(bitrate:) to support nils. Convert bits to megabits per second (printed as Mbps)
    /// - Parameter bitrate: Individual bits. Not megabits
    public init?(bitrate: Int?) {
        guard let bitrate else { return nil }
        self.init(bitrate: bitrate)
    }
}

/// Extend the `String` type with the text processing used by search
extension String {
    /// Simplifies a string so that small differences don't stop two strings from matching
    ///
    /// "&" is dropped like other punctuation. Titles can be in any language, so it's never rewritten into a word like "and".
    /// Instead, the word for "and" in the user's language can be ignored too, so "Tom & Jerry" and "Tom and Jerry" both become
    /// "tom jerry". If the connector is the only word, it's kept so typing "and" on the way to "Andromeda" still works.
    /// - Parameter connectorWord: The user's word for "and", already run through this function. Ignored when `nil`
    public func normalizeForSearch(ignoring connectorWord: String? = nil) -> String {
        let words = self.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .filter { $0 != "'" && $0 != "’" } // Makes sure words with an apostrophe don't become two words: hello's -> hellos
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }) // Remove all other non alpha-numeric chars, "&" included

        // Ignore the connector, unless it's all that was typed
        guard let connectorWord
        else { return words.joined(separator: " ") }
        // Drop the connector word ("and") all together
        let wordsWithoutConnector = words.filter { $0 != connectorWord }
        let wordsToKeep = wordsWithoutConnector.isEmpty ? words : wordsWithoutConnector
        return wordsToKeep.joined(separator: " ") // Create words
    }

    /// Finds the fewest typos needed for this string to appear somewhere inside a longer one.
    ///
    /// This is a Levenshtein distance calculator, except the match is allowed to start and end anywhere in `text`.
    /// Leading and trailing characters in `text` are free, so "matrx" is only 1 typo away from "the matrix".
    /// Each row of the grid is a character of `text`, and each column is how much of this string has been matched so far.
    /// Each cell is the fewest typos needed to match that much of this string, ending at that character of `text`.
    /// Searching for "matrx" within "matrix":
    /// ```
    ///     - m a t r x
    ///   - 0 1 2 3 4 5
    ///   m 0 0 1 2 3 4
    ///   a 0 1 0 1 2 3
    ///   t 0 1 1 0 1 2
    ///   r 0 1 2 1 0 1
    ///   i 0 1 2 2 1 1
    ///   x 0 1 2 3 2 1
    /// ```
    /// - The first row is before any of `text` is used, so each column costs its number of missing characters.
    /// - The first column is always 0, since matching can start at any character.
    /// - The smallest value in the last column is the answer (1 here, from the "i" and "x" rows).
    ///
    /// Each cell is the cheapest of:
    /// - The diagonal, plus 1 if the characters differ (match or substitution)
    /// - The cell above, plus 1 (text has an extra character)
    /// - The cell to the left, plus 1 (this string has an extra character)
    ///
    /// Only the previous row is kept in memory.
    /// - Parameter text: Text to search within
    /// - Returns: The fewest typos. `0` means this string appears in `text` exactly
    public func calculateTypos(whenFoundIn text: String) -> Int {
        let searched = Array(self)
        if searched.isEmpty { return abs(text.count - self.count) } // Comparing an empty string to full returns the difference

        var previousRow = Array(0...searched.count)
        var fewest = previousRow[searched.count] // Matching against nothing

        for textCharacter in text {
            var currentRow = [0] // Matching can start at any character for free

            for column in 1...searched.count {
                let diagonalCost = searched[column - 1] == textCharacter ? 0 : 1
                currentRow.append(Swift.min(
                    previousRow[column - 1] + diagonalCost,
                    previousRow[column] + 1,
                    currentRow[column - 1] + 1
                ))
            }

            fewest = Swift.min(fewest, currentRow[searched.count])
            previousRow = currentRow
        }

        return fewest
    }
}
