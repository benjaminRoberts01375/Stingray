//
//  SequenceExtension.swift
//  StingrayTVOSTests
//
//  Created by Ben Roberts on 12/2/26.
//

import Foundation
import Testing
@testable import Stingray

/// Tests for splitting a sequence into matching and failed arrays
@Suite("Sequence.splitFilter(_:)")
struct SequenceSplitFilterTests {
    /// Error used to verify that errors thrown by the predicate are rethrown
    private struct PredicateError: Error, Equatable {}

    /// Test splitting arrays where some elements match and some don't
    /// - Parameters:
    ///   - array: Array to split
    ///   - matching: Expected elements that pass the predicate
    ///   - failed: Expected elements that fail the predicate
    @Test(arguments: [
        ([1, 2, 3, 4], [2, 4], [1, 3]),
        ([1, 2, 3, 4, 5, 6, 7], [2, 4, 6], [1, 3, 5, 7]),
        ([2, 1], [2], [1]),
        ([1, 1, 2, 2], [2, 2], [1, 1]),
    ] as [([Int], [Int], [Int])])
    func splitsMixed(array: [Int], matching: [Int], failed: [Int]) {
        let result = array.splitFilter { $0.isMultiple(of: 2) }
        #expect(result.matching == matching)
        #expect(result.failed == failed)
    }

    /// Test that the relative order of elements is preserved in both outputs
    @Test func preservesOrder() {
        let result = [9, 2, 7, 4, 5, 8, 1, 6].splitFilter { $0 > 5 }
        #expect(result.matching == [9, 7, 8, 6])
        #expect(result.failed == [2, 4, 5, 1])
    }

    /// Test a predicate that every element passes. Should result in an empty failed array.
    @Test func allMatch() {
        let result = [1, 2, 3].splitFilter { _ in true }
        #expect(result.matching == [1, 2, 3])
        #expect(result.failed.isEmpty)
    }

    /// Test a predicate that every element fails. Should result in an empty matching array.
    @Test func noneMatch() {
        let result = [1, 2, 3].splitFilter { _ in false }
        #expect(result.matching.isEmpty)
        #expect(result.failed == [1, 2, 3])
    }

    /// Test splitting an empty sequence. Should result in two empty arrays and never call the predicate.
    @Test func splitsEmpty() {
        var calls = 0
        let result = [Int]().splitFilter { _ in
            calls += 1
            return true
        }
        #expect(result.matching.isEmpty)
        #expect(result.failed.isEmpty)
        #expect(calls == 0)
    }

    /// Test that every element ends up in exactly one output and the predicate is evaluated once per element
    @Test func evaluatesEachElementOnce() {
        let array = Array(0..<100)
        var calls = 0
        let result = array.splitFilter {
            calls += 1
            return $0.isMultiple(of: 3)
        }
        #expect(calls == array.count)
        #expect(result.matching.count + result.failed.count == array.count)
        #expect((result.matching + result.failed).sorted() == array)
    }

    /// Test that the output matches the standard library's `filter` for both halves
    /// - Parameter threshold: Value elements must be below to match
    @Test(arguments: [-1, 0, 5, 10, 11])
    func matchesStandardFilter(threshold: Int) {
        let array = [3, 10, 0, 7, 5, 1, 9, 2]
        let result = array.splitFilter { $0 < threshold }
        #expect(result.matching == array.filter { $0 < threshold })
        #expect(result.failed == array.filter { !($0 < threshold) })
    }

    /// Test splitting a non-array sequence, like a range
    @Test func splitsRange() {
        let result = (1...10).splitFilter { $0 <= 3 }
        #expect(result.matching == [1, 2, 3])
        #expect(result.failed == [4, 5, 6, 7, 8, 9, 10])
    }

    /// Test splitting a sequence of strings
    @Test func splitsStrings() {
        let result = ["apple", "Banana", "cherry", "Date"].splitFilter { $0.first?.isUppercase == true }
        #expect(result.matching == ["Banana", "Date"])
        #expect(result.failed == ["apple", "cherry"])
    }

    /// Test that an error thrown by the predicate is rethrown to the caller
    @Test func rethrowsPredicateError() {
        #expect(throws: PredicateError()) {
            try [1, 2, 3].splitFilter { element in
                if element == 2 { throw PredicateError() }
                return true
            }
        }
    }

    /// Test that the predicate stops being evaluated after it throws
    @Test func stopsAfterThrow() {
        var evaluated: [Int] = []
        _ = try? [1, 2, 3, 4].splitFilter { element in
            evaluated.append(element)
            if element == 2 { throw PredicateError() }
            return true
        }
        #expect(evaluated == [1, 2])
    }
}
