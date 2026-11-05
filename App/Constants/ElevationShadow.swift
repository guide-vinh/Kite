import CoreGraphics

/// One shadow of an elevation level, as the spec gives it: a downward offset and a blur (`Elevation`). Its colour and
/// alpha are a token (`ChipShadow`, `PanelShadow`, `OverlayShadow`).
struct ElevationShadow: Equatable {
    /// Downward offset, in points.
    let offsetY: CGFloat
    /// The design blur (CSS / Pen `blur`), in points.
    let blur: CGFloat

    /// The `CALayer.shadowRadius` that draws `blur`: a design blur is twice the layer's radius.
    var layerRadius: CGFloat {
        blur * Elevation.layerRadiusPerBlur
    }
}
