/// How the Floating Glass shell is drawn (`docs/design/floating-glass/spec.md` §3, §15 Q2): pure, so the rules are
/// tested without a window.
enum ShellGlassStyle: Equatable {
    /// The vibrant material with the theme tint and the sky glow on top.
    case glass
    /// The flat `ShellBackground` with the same glow on top (Reduce Transparency, or the Transparency setting off).
    case flat
    /// High Contrast: the flat `ShellBackground` (its `SidebarTint`), no glow, no material.
    case highContrast

    /// The style for `theme`: High Contrast is never glass; otherwise the system's Reduce Transparency forces flat
    /// whatever the app's Transparency setting says, and the setting off gives flat too.
    static func resolve(theme: ThemeID, systemReducesTransparency: Bool, usesTransparency: Bool) -> Self {
        if theme == .highContrast {
            return .highContrast
        }
        return systemReducesTransparency || !usesTransparency ? .flat : .glass
    }

    /// Whether the material view exists at all.
    var usesMaterial: Bool {
        self == .glass
    }

    /// Whether the `ShellGlow` gradient is drawn over the shell.
    var drawsGlow: Bool {
        self != .highContrast
    }
}
