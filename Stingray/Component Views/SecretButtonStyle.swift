//
//  SecretButtonStyle.swift
//  Stingray
//
//  Created by Ben Roberts on 11/29/26.
//

import SwiftUI

/// Shows only the label at rest, and a highlight platter when focused.
/// The platter extends outside the label so the text stays aligned with its surroundings.
public struct SecretButtonStyle: ButtonStyle {
    @Environment(\.isFocused) private var isFocused
    
    /// Basic SwiftUI button styling
    public let shapeStyle: AnyShapeStyle

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(self.isFocused ? AnyShapeStyle(Color.black) : self.shapeStyle)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.white)
                    .opacity(self.isFocused ? 1 : 0)
            }
    }
}
