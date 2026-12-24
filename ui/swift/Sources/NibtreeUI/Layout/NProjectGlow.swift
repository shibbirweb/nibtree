import CoreGraphics
import NibtreeTokens

/// The project's glow: an ellipse from the window's top left corner, strongest there and gone at its edge, as
/// AppHeader.svelte and AppShell.svelte paint it.
enum NProjectGlow {
    /// Where the color changes along the ellipse's radius.
    static let stops: [CGFloat] = [0, 0.35, 0.65, 1]

    /// How much of the tint each stop has: a light theme needs less.
    static func shares(dark: Bool) -> [CGFloat] {
        dark ? [0.26, 0.13, 0.04, 0] : [0.12, 0.06, 0.02, 0]
    }

    /// Draws the glow over a box of `size` at the context's origin.
    static func draw(_ tint: NProjectTint, size: CGSize, palette: Palette, in cg: CGContext) {
        guard let token = tint.token, let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return
        }
        let color = palette.cgColor(token)
        let colors = shares(dark: palette.isDark).map { color.copy(alpha: color.alpha * $0) ?? color }
        guard let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: stops) else {
            return
        }
        let radius = GMAppShellTokens.tintWidth
        cg.saveGState()
        cg.clip(to: CGRect(origin: .zero, size: size))
        // A circle as wide as the ellipse, squeezed to its height.
        cg.scaleBy(x: 1, y: GMAppShellTokens.tintHeight / radius)
        cg.drawRadialGradient(
            gradient, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: radius, options: [])
        cg.restoreGState()
    }
}
