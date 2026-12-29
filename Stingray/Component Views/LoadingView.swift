//
//  LoadingView.swift
//  Stingray
//
//  Created by Ben Roberts on 12/2/26.
//

import SwiftUI

/// A spinner with some text next to it. A wrapper around ProgressView
public struct LoadingView: View {
    /// What to display next to the spinner
    public let text: LocalizedStringKey?

    /// A spinner with some text next to it. A wrapper around ProgressView
    public init(_ text: LocalizedStringKey? = nil) { self.text = text }

    public var body: some View {
        if let text {
            HStack(spacing: 10) {
                ProgressView()
                Text(text)
            }
        }
        else { ProgressView() }
    }
}

#Preview {
    VStack {
        LoadingView("Loading Stuff...")
        LoadingView()
    }
}
