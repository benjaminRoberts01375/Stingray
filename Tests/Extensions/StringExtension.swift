//
//  StingrayTVOSTests.swift
//  StingrayTVOSTests
//
//  Created by Ben Roberts on 11/9/26.
//

import Foundation
@testable import Stingray
import Testing

/// Tests for creating a timecode `String` from a `TimeInterval`
@Suite("String(from: TimeInterval)")
public struct StringTimeIntervalTests {
    /// Test conversion from duration to timecode with negative seconds
    /// - Parameters:
    ///   - seconds: Negative seconds to test
    ///   - expected: Negitive output
    @Test(arguments: [
        (-0.0, "0:00"),
        (-0.5, "0:00"),
        (-1.0, "-0:01"),
        (-1.1, "-0:01"),
        (-1.9, "-0:01"),
        (-25.0, "-0:25"),
        (-71.0, "-1:11"),
        (-610.0, "-10:10"),
        (-3934.0, "-1:05:34"),
        (-100005.0, "-27:46:45"),
        (-1000007.0, "-277:46:47")
        ])
    public func formatsNegative(seconds: TimeInterval, expected: String) {
        #expect(String(from: seconds) == expected)
    }

    /// Test conversion from duration to timecode with positive seconds
    /// - Parameters:
    ///   - seconds: Postive seconds to test
    ///   - expected: Postive output
    @Test(arguments: [
        (0.0, "0:00"),
        (0.5, "0:00"),
        (1.0, "0:01"),
        (1.1, "0:01"),
        (1.9, "0:01"),
        (25.0, "0:25"),
        (71.0, "1:11"),
        (610.0, "10:10"),
        (3934.0, "1:05:34"),
        (100005.0, "27:46:45"),
        (1000007.0, "277:46:47"),
    ])
    public func formatsPositive(seconds: TimeInterval, expected: String) {
        #expect(String(from: seconds) == expected)
    }
    
    /// Test against typically out-of-bounds inputs like infinity. Should result in "0:00".
    /// - Parameter seconds: Strange seconds to test
    @Test(arguments: [ Foundation.TimeInterval.nan, .infinity, -.infinity, ])
    public func formatsTimecode(seconds: TimeInterval) {
        #expect(String(from: seconds) == "0:00")
    }
}

/// Tests for creating a `String` from a `Duration`
@Suite("String(from: Duration)")
public struct StringDurationTests {
    /// Test formatting negative durations
    /// - Parameters:
    ///   - duration: Negative duration to test
    ///   - expected: Negative output
    @Test(arguments: [
        (Duration.milliseconds(-500), "0 minutes"),
        (.seconds(-59), "0 minutes"),
        (.seconds(-60), "-1 minute"),
        (.seconds(-61), "-1 minute"),
        (.seconds(-120), "-2 minutes"),
        (.seconds(-3599), "-59 minutes"),
        (.seconds(-3600), "-1 hour 0 minutes"),
        (.seconds(-3660), "-1 hour 1 minute"),
        (.seconds(-3720), "-1 hour 2 minutes"),
        (.seconds(-7260), "-2 hours 1 minute"),
        (.seconds(-90000), "-25 hours 0 minutes"),
    ])
    public func formatsNegative(duration: Duration, expected: String) {
        #expect(String(from: duration) == expected)
    }

    /// Test formatting durations under an hour
    /// - Parameters:
    ///   - duration: Duration under an hour to test
    ///   - expected: Minutes-only output
    @Test(arguments: [
        (Duration.zero, "0 minutes"),
        (.seconds(59), "0 minutes"),
        (.seconds(60), "1 minute"),
        (.seconds(61), "1 minute"),
        (.seconds(119), "1 minute"),
        (.seconds(120), "2 minutes"),
        (.seconds(1500), "25 minutes"),
        (.seconds(3599), "59 minutes"),
    ])
    public func formatsMinutes(duration: Duration, expected: String) {
        #expect(String(from: duration) == expected)
    }

    /// Test formatting durations of an hour or more
    /// - Parameters:
    ///   - duration: Duration of at least an hour to test
    ///   - expected: Hours and minutes output
    @Test(arguments: [
        (Duration.seconds(3600), "1 hour 0 minutes"),
        (.seconds(3660), "1 hour 1 minute"),
        (.seconds(3720), "1 hour 2 minutes"),
        (.seconds(7200), "2 hours 0 minutes"),
        (.seconds(7260), "2 hours 1 minute"),
        (.seconds(9000), "2 hours 30 minutes"),
        (.seconds(90000), "25 hours 0 minutes"),
    ])
    public func formatsHours(duration: Duration, expected: String) {
        #expect(String(from: duration) == expected)
    }

    /// Test that sub-minute remainders are truncated rather than rounded
    /// - Parameters:
    ///   - duration: Duration with a sub-minute remainder
    ///   - expected: Truncated output
    @Test(arguments: [
        (Duration.milliseconds(500), "0 minutes"),
        (.milliseconds(59_999), "0 minutes"),
        (.milliseconds(60_001), "1 minute"),
        (.seconds(3659), "1 hour 0 minutes"),
        (.milliseconds(3_719_999), "1 hour 1 minute"),
    ])
    public func truncatesSeconds(duration: Duration, expected: String) {
        #expect(String(from: duration) == expected)
    }
    
    /// Test that passing nil as a duration returns nil
    @Test
    public func returnNil() {
        let duration: Duration? = nil
        #expect(String(from: duration) == nil)
    }
}

/// Tests for creating a `String` from a bitrate
@Suite("String(bits: Int?)")
public struct StringBitsTests {
    /// Tests converting a postive `Int` bitrate (bits per second) to a `String` (megabits per second)
    /// - Parameters:
    ///   - bitrate: Postive bitrate in bits per second
    ///   - expected: Megabits per second as a `String`
    @Test(arguments: [
        (Int(0), "0 Mbps"),
        (1, "0.000001 Mbps"),
        (10, "0.00001 Mbps"),
        (301, "0.000301 Mbps"),
        (5_000, "0.005 Mbps"),
        (91_531, "0.091531 Mbps"),
        (100_000, "0.1 Mbps"),
        (2_000_000, "2 Mbps"),
        (10_000_000, "10 Mbps"),
        (100_000_000, "100 Mbps"),
        (1_000_000_000, "1000 Mbps"),
    ])
    public func positive(bitrate: Int, expected: String) {
        #expect(String(bitrate: bitrate) == expected)
    }

    /// Tests converting a negative `Int` bitrate (bits per second) to a `String` (megabits per second)
    /// - Parameters:
    ///   - bitrate: Negative bitrate in bits per second
    ///   - expected: Megabits per second as a `String`
    @Test(arguments: [
        (Int(-0), "0 Mbps"),
        (-1, "-0.000001 Mbps"),
        (-10, "-0.00001 Mbps"),
        (-301, "-0.000301 Mbps"),
        (-5_000, "-0.005 Mbps"),
        (-91_531, "-0.091531 Mbps"),
        (-100_000, "-0.1 Mbps"),
        (-2_000_000, "-2 Mbps"),
        (-10_000_000, "-10 Mbps"),
        (-100_000_000, "-100 Mbps"),
        (-1_000_000_000, "-1000 Mbps"),
    ])
    public func negative(bitrate: Int, expected: String) {
        #expect(String(bitrate: bitrate) == expected)
    }
    
    /// Checks the nil case for converting an `Int?` to Megabits per second (Mbps)
    @Test
    public func returnNil() {
        #expect(String(bitrate: nil) == nil)
    }
}

/// Tests for inserting spaces into Pascal case strings
@Suite("String Pascal to Spaces")
public struct StringPascalCase {
    /// Ensures that CamelCase can be have spaces inserted between words
    /// - Parameters:
    ///   - pascal: PascalCase example
    ///   - expected: Corrected output
    @Test(arguments: [
        ("", ""),
        ("PascalWorks", "Pascal Works"),
        ("camel'sBetter", "camel's Better"),
        ("all-lower", "all-lower"),
        ("MyHTTPServer", "My HTTP Server"),
        ("My SpaceyText", "My Spacey Text"),
        (" LeadingSpace", " Leading Space"),
        ("MarkiplierÉ", "Markiplier É")
    ])
    public func pascalToSpacesTest(pascal: String, expected: String) {
        #expect(pascal.pascalCaseToSpaces() == expected)
    }
}

/// Tests for the search helpers in `StringExtension.swift`
@Suite("String Extension - Search")
public struct StringExtensionSearchTests {
    // MARK: normalizedForSearch

    /// Capitalization is ignored
    @Test
    public func normalizedIgnoresCase() {
        #expect("THE MATRIX".normalizeForSearch() == "the matrix")
        #expect("The MaTrIx".normalizeForSearch() == "the matrix")
    }

    /// Accents are stripped
    @Test
    public func normalizedStripsDiacritics() {
        #expect("Amélie".normalizeForSearch() == "amelie")
        #expect("Pokémon".normalizeForSearch() == "pokemon")
        #expect("Léon: The Professional".normalizeForSearch() == "leon the professional")
    }

    /// Ampersands are dropped like any other punctuation, never rewritten into a (language-specific) word
    @Test
    public func normalizedDropsAmpersands() {
        #expect("Tom & Jerry".normalizeForSearch() == "tom jerry")
        #expect("Tom&Jerry".normalizeForSearch() == "tom jerry")
        #expect("R&D".normalizeForSearch() == "r d")
    }

    /// The user's word for "and" is ignored, so it matches a title written with "&"
    @Test
    public func normalizedDropsConnectorWord() {
        #expect("Tom and Jerry".normalizeForSearch(ignoring: "and") == "tom jerry")
        #expect("Tom und Jerry".normalizeForSearch(ignoring: "und") == "tom jerry")
        #expect("Tom and Jerry".normalizeForSearch(ignoring: "and") == "Tom & Jerry".normalizeForSearch(ignoring: "and"))
    }

    /// Only the user's own word is ignored, since a title could be in any language
    @Test
    public func normalizedKeepsOtherLanguagesConnector() {
        #expect("Tom and Jerry".normalizeForSearch(ignoring: "und") == "tom and jerry")
    }

    /// Only whole words are ignored
    @Test
    public func normalizedConnectorOnlyMatchesWholeWords() {
        #expect("Andromeda Strain".normalizeForSearch(ignoring: "and") == "andromeda strain")
    }

    /// A search that is only the connector word is kept, so it can still find titles like "Andromeda"
    @Test
    public func normalizedKeepsLoneConnectorWord() {
        #expect("and".normalizeForSearch(ignoring: "and") == "and")
        #expect("And And".normalizeForSearch(ignoring: "and") == "and and")
    }

    /// Straight and curly apostrophes are removed without splitting the word
    @Test
    public func normalizedRemovesApostrophes() {
        #expect("Ocean's Eleven".normalizeForSearch() == "oceans eleven")
        #expect("Ocean’s Eleven".normalizeForSearch() == "oceans eleven")
        #expect("Don't".normalizeForSearch() == "dont")
    }

    /// Other punctuation acts as a word break
    @Test
    public func normalizedTreatsPunctuationAsWordBreak() {
        #expect("Spider-Man: Homecoming".normalizeForSearch() == "spider man homecoming")
        #expect("Mission: Impossible - Fallout".normalizeForSearch() == "mission impossible fallout")
        #expect("a.b,c".normalizeForSearch() == "a b c")
    }

    /// Runs of whitespace collapse, and leading/trailing whitespace is dropped
    @Test
    public func normalizedCollapsesWhitespace() {
        #expect("  a   b  ".normalizeForSearch() == "a b")
        #expect("a\tb\nc".normalizeForSearch() == "a b c")
    }

    /// Digits are kept
    @Test
    public func normalizedKeepsNumbers() {
        #expect("Se7en".normalizeForSearch() == "se7en")
        #expect("2001: A Space Odyssey".normalizeForSearch() == "2001 a space odyssey")
    }

    /// Empty and punctuation-only strings normalize to empty
    @Test
    public func normalizedEmptyResults() {
        #expect("".normalizeForSearch() == "")
        #expect("   ".normalizeForSearch() == "")
        #expect("!!! ---".normalizeForSearch() == "")
    }

    /// Normalizing twice gives the same result as normalizing once
    @Test
    public func normalizedIsIdempotent() {
        let inputs = ["Amélie", "Tom & Jerry", "Ocean's Eleven", "Spider-Man: Homecoming", "  a   b  "]
        for input in inputs {
            let once = input.normalizeForSearch()
            #expect(once.normalizeForSearch() == once)
        }
    }

    // MARK: fewestTypos

    /// An empty search string
    @Test
    public func typosEmptySearchIsZero() {
        #expect("".calculateTypos(whenFoundIn: "anything") == 8)
        #expect("".calculateTypos(whenFoundIn: "") == 0)
    }

    /// Searching within empty text costs one typo per character
    @Test
    public func typosEmptyTextCostsFullLength() {
        #expect("abc".calculateTypos(whenFoundIn: "") == 3)
    }

    /// A substring anywhere in the text is an exact match
    @Test
    public func typosExactSubstringIsZero() {
        #expect("matrix".calculateTypos(whenFoundIn: "matrix") == 0)
        #expect("matrix".calculateTypos(whenFoundIn: "the matrix") == 0)
        #expect("matrix".calculateTypos(whenFoundIn: "the matrix reloaded") == 0)
        #expect("ab".calculateTypos(whenFoundIn: "xxxabxxx") == 0)
    }

    /// A missing character in the search string costs one typo
    @Test
    public func typosMissingCharacter() {
        #expect("matrx".calculateTypos(whenFoundIn: "matrix") == 1)
        #expect("matrx".calculateTypos(whenFoundIn: "the matrix") == 1)
        #expect("mtrix".calculateTypos(whenFoundIn: "matrix") == 1)
    }

    /// An extra character in the search string costs one typo
    @Test
    public func typosExtraCharacter() {
        #expect("maatrix".calculateTypos(whenFoundIn: "matrix") == 1)
    }

    /// A wrong character costs one typo
    @Test
    public func typosSubstitution() {
        #expect("cat".calculateTypos(whenFoundIn: "cut") == 1)
        #expect("cat".calculateTypos(whenFoundIn: "a cut above") == 1)
    }

    /// Matching is case sensitive. Callers are expected to normalize first
    @Test
    public func typosIsCaseSensitive() {
        #expect("Matrix".calculateTypos(whenFoundIn: "matrix") == 1)
        #expect("Matrix".normalizeForSearch().calculateTypos(whenFoundIn: "matrix") == 0)
    }

    /// A search string longer than the text pays for the characters that can't be matched
    @Test
    public func typosSearchLongerThanText() {
        #expect("matrix".calculateTypos(whenFoundIn: "matr") == 2)
    }

    /// Nothing in common costs the full length of the search string
    @Test
    public func typosNothingInCommon() {
        #expect("xyz".calculateTypos(whenFoundIn: "abc") == 3)
    }

    /// The result never exceeds the length of the search string
    @Test
    public func typosNeverExceedsSearchLength() {
        let searches = ["a", "abc", "matrix", "completely different"]
        let texts = ["", "z", "the matrix", "unrelated text here"]
        for search in searches {
            for text in texts {
                let typos = search.calculateTypos(whenFoundIn: text)
                #expect(typos >= 0)
                #expect(typos <= search.count)
            }
        }
    }
}
