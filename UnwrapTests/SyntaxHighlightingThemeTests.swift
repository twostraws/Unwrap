//
//  SyntaxHighlightingThemeTests.swift
//  UnwrapTests
//

import Foundation
import Testing
@testable import Unwrap

@Suite("Syntax highlighting themes")
struct SyntaxHighlightingThemeTests {
    @Test("Every built-in text color meets WCAG AA contrast for normal text", arguments: SyntaxTheme.builtIn, SyntaxThemeVariant.allCases)
    func textContrast(theme: SyntaxTheme, variant: SyntaxThemeVariant) {
        let palette = theme.palette(for: variant)
        let background = palette.backgroundColor
        let backgroundLuminance = luminance(background)
        #expect(background.alpha == 1)

        func check(_ color: SyntaxColor, name: String) {
            let foregroundLuminance = luminance(color)
            let lighter = max(foregroundLuminance, backgroundLuminance)
            let darker = min(foregroundLuminance, backgroundLuminance)
            let ratio = (lighter + 0.05) / (darker + 0.05)
            #expect(color.alpha == 1)
            #expect(ratio >= 4.5, "\(theme.id) \(variant.rawValue) \(name) on \(background.cssHex)")
        }

        check(palette.foregroundColor, name: "foreground")
        for kind in SyntaxTokenKind.allCases {
            check(palette.style(for: kind).foregroundColor, name: kind.rawValue)
        }
    }

    // WCAG 2.2 relative luminance for sRGB, without rounding the resulting ratio.
    private func luminance(_ color: SyntaxColor) -> Double {
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }

        return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
    }

    @Test("CSS includes an alpha byte for translucent and transparent colors", arguments: [
        (-1.0, "#0A141E00"), (0.0, "#0A141E00"), (0.25, "#0A141E40"), (0.5, "#0A141E80"),
        (0.75, "#0A141EBF"), (1.0, "#0A141E"), (2.0, "#0A141E")
    ])
    func cssOpacity(alpha: Double, expected: String) {
        #expect(SyntaxColor.rgb(10, 20, 30, alpha: alpha).cssHex == expected)
    }

    @Test("Invalid color components are bounded before CSS byte conversion")
    func invalidComponents() throws {
        let color = SyntaxColor(red: .nan, green: .infinity, blue: -.infinity, alpha: .nan)
        try #require(color.red == 0 && color.green == 1 && color.blue == 0 && color.alpha == 0)
        #expect(color.cssHex == "#00FF0000")
    }

    @Test("Xcode uses distinct light and dark syntax palettes")
    func xcodeTheme() {
        let light = SyntaxTheme.xcode.palette(for: .light)
        let dark = SyntaxTheme.xcode.palette(for: .dark)

        #expect(light.style(for: .comment).foregroundColor.cssHex == "#007400")
        #expect(light.style(for: .keyword).foregroundColor.cssHex == "#AA0D91")
        #expect(light.style(for: .number).foregroundColor.cssHex == "#1C00CF")
        #expect(light.style(for: .string).foregroundColor.cssHex == "#C41A16")
        #expect(dark.style(for: .comment).foregroundColor.cssHex == "#7C8996")
        #expect(dark.style(for: .keyword).foregroundColor.cssHex == "#FC5FA3")
        #expect(dark.style(for: .number).foregroundColor.cssHex == "#9686F5")
        #expect(dark.style(for: .string).foregroundColor.cssHex == "#FC6A5D")
    }

    @Test("Xcode draws punctuation and operators in black or white, leaving identifiers and types alone")
    func xcodePunctuation() {
        let light = SyntaxTheme.xcode.palette(for: .light)
        let dark = SyntaxTheme.xcode.palette(for: .dark)

        #expect(light.foregroundColor.cssHex == "#000000")
        #expect(light.style(for: .operator).foregroundColor.cssHex == "#000000")
        #expect(light.style(for: .identifier).foregroundColor.cssHex == "#3F6E74")
        #expect(light.style(for: .className).foregroundColor.cssHex == "#3F6E74")
        #expect(dark.foregroundColor.cssHex == "#FFFFFF")
        #expect(dark.style(for: .operator).foregroundColor.cssHex == "#FFFFFF")
        #expect(dark.style(for: .identifier).foregroundColor.cssHex == "#7AC8B6")
        #expect(dark.style(for: .className).foregroundColor.cssHex == "#7AC8B6")
    }

    @Test("GitHub uses distinct light and dark syntax palettes")
    func githubTheme() {
        let light = SyntaxTheme.github.palette(for: .light)
        let dark = SyntaxTheme.github.palette(for: .dark)

        #expect(light.style(for: .comment).foregroundColor.cssHex == "#68717B")
        #expect(light.style(for: .keyword).foregroundColor.cssHex == "#CF222E")
        #expect(light.style(for: .string).foregroundColor.cssHex == "#0A3069")
        #expect(dark.style(for: .comment).foregroundColor.cssHex == "#8B949E")
        #expect(dark.style(for: .keyword).foregroundColor.cssHex == "#FF7B72")
        #expect(dark.style(for: .string).foregroundColor.cssHex == "#A5D6FF")
        #expect(light.backgroundColor != dark.backgroundColor)
    }

    @Test("Every semantic token has a resolved style in every built-in variant")
    func completeThemes() {
        for theme in SyntaxTheme.builtIn {
            for variant in SyntaxThemeVariant.allCases {
                let palette = theme.palette(for: variant)

                for kind in SyntaxTokenKind.allCases {
                    #expect(palette.style(for: kind).foregroundColor.alpha > 0)
                }
            }
        }
    }

    @Test("Callers can define complete custom theme families")
    func customTheme() {
        let light = SyntaxThemePalette(
            backgroundColor: .rgb(255, 255, 255),
            foregroundColor: .rgb(10, 20, 30),
            styles: [.keyword: SyntaxTextStyle(foregroundColor: .rgb(200, 0, 0), isBold: true)]
        )
        let dark = SyntaxThemePalette(
            backgroundColor: .rgb(0, 0, 0),
            foregroundColor: .rgb(240, 240, 240),
            styles: [.keyword: SyntaxTextStyle(foregroundColor: .rgb(255, 100, 100), isBold: true)]
        )
        let theme = SyntaxTheme(id: "custom", name: "Custom", light: light, dark: dark)

        #expect(theme.palette(for: .light).style(for: .keyword).foregroundColor.cssHex == "#C80000")
        #expect(theme.palette(for: .dark).style(for: .keyword).foregroundColor.cssHex == "#FF6464")
        #expect(theme.palette(for: .light).style(for: .string).foregroundColor.cssHex == "#0A141E")
    }
}
