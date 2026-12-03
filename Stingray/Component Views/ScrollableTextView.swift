//
//  ScrollableTextView.swift
//  Stingray
//
//  Created by Ben Roberts on 11/29/26.
//

import SwiftUI
import UIKit

/// A read-only block of long text, scrollable with the Siri Remote.
public struct ScrollableTextView: UIViewRepresentable {
    /// Text to display in the scrollable block
    public let text: String

    public func makeUIView(context: Context) -> RemoteScrollTextView {
        let view = RemoteScrollTextView()
        view.isSelectable = true // Needed for focus on tvOS
        view.isScrollEnabled = true
        view.isUserInteractionEnabled = true
        // Let swipes on the remote's touch surface drive scrolling
        view.panGestureRecognizer.allowedTouchTypes = [
            NSNumber(value: UITouch.TouchType.indirect.rawValue)
        ]
        view.font = .preferredFont(forTextStyle: .body)
        view.textColor = .label
        view.backgroundColor = .clear
        view.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        return view
    }

    public func updateUIView(_ view: RemoteScrollTextView, context: Context) {
        // Only update on change to avoid jumping text
        if view.text != self.text { view.text = self.text }
    }
}

public final class RemoteScrollTextView: UITextView {
    override public var canBecomeFocused: Bool { true }

    // Visual feedback so the user knows the text is focused
    override public func didUpdateFocus(
        in context: UIFocusUpdateContext,
        with coordinator: UIFocusAnimationCoordinator
    ) {
        super.didUpdateFocus(in: context, with: coordinator)
        let focused = context.nextFocusedView === self
        coordinator.addCoordinatedAnimations {
            self.backgroundColor = focused ? UIColor.gray.withAlphaComponent(0.2) : .clear
        }
    }

    // Handle up/down clicks, in addition to swipes
    override public func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        let direction: CGFloat
        switch presses.first?.type {
        case .upArrow, .leftArrow: direction = -1
        case .downArrow, .rightArrow: direction = 1
        default:
            super.pressesBegan(presses, with: event)
            return
        }

        let minY = -adjustedContentInset.top
        let maxY = max(minY, contentSize.height - bounds.height + adjustedContentInset.bottom)
        let target = min(max(contentOffset.y + direction * bounds.height * 0.5, minY), maxY)

        // Already at the edge
        if abs(target - contentOffset.y) <= 0.5 {
            super.pressesBegan(presses, with: event)
            return
        }
        setContentOffset(CGPoint(x: contentOffset.x, y: target), animated: true)
    }
}
