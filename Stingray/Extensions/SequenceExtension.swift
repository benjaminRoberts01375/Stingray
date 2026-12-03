//
//  SequenceExtension.swift
//  Stingray
//
//  Created by Ben Roberts on 10/20/26.
//

import Foundation

/// Simple creation of an AppendableIterator from any sequence, like an array
extension Sequence {
    /// Creates an `AppendableIterator` with this sequence's elements.
    /// - Returns: An iterator that more elements can be appended to as it's consumed.
    public func makeAppendableIterator() -> AppendableIterator<Element> {
        return AppendableIterator(self)
    }
    
    /// Based on the filter function, this creates two new arrays from one based on some condition
    /// - Parameter isIncluded: Condition where objects are included in the matching array
    /// - Returns: Matching and failedMatches array
    public func splitFilter(_ isIncluded: (Element) throws -> Bool) rethrows -> (matching: [Element], failed: [Element]) {
        var matching: [Element] = []
        var failed: [Element] = []

        for element in self {
            if try isIncluded(element) { matching.append(element) }
            else { failed.append(element) }
        }

        return (matching, failed)
    }
}
