//
//  SyntaxColor.swift
//  Unwrap
//

import Foundation
import SwiftUI

/// A renderer-independent sRGB color used by syntax themes.
nonisolated struct SyntaxColor: Equatable, Hashable, Sendable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red.clamped(to: 0...1)
        self.green = green.clamped(to: 0...1)
        self.blue = blue.clamped(to: 0...1)
        self.alpha = alpha.clamped(to: 0...1)
    }

    static func rgb(_ red: Int, _ green: Int, _ blue: Int, alpha: Double = 1) -> SyntaxColor {
        SyntaxColor(
            red: Double(red.clamped(to: 0...255)) / 255,
            green: Double(green.clamped(to: 0...255)) / 255,
            blue: Double(blue.clamped(to: 0...255)) / 255,
            alpha: alpha
        )
    }

    var cssHex: String {
        let rgb = "#\(Self.hexByte(red))\(Self.hexByte(green))\(Self.hexByte(blue))"
        return alpha == 1 ? rgb : rgb + Self.hexByte(alpha)
    }

    var swiftUIColor: Color {
        Color(red: red, green: green, blue: blue, opacity: alpha)
    }

    private static func hexByte(_ value: Double) -> String {
        let byte = Int((value * 255).rounded())
        let hex = String(byte, radix: 16, uppercase: true)
        return byte < 16 ? "0" + hex : hex
    }
}

private extension Comparable {
    nonisolated func clamped(to range: ClosedRange<Self>) -> Self {
        // Keep NaN from reaching the integer conversion for CSS colors.
        min(range.upperBound, max(range.lowerBound, self))
    }
}
