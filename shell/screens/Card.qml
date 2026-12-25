import QtQuick

// Card: filled (surface container highest), outlined, or a coloured
// container (primary / secondary / tertiary). Corners: extra large by
// default for the large expressive cards of this prototype.
Rectangle {
    property string variant: "filled"
    radius: Md.cornerXL
    color: variant === "filled" ? Md.surfaceContainerHighest
         : variant === "low" ? Md.surfaceContainerLow
         : variant === "primary" ? Md.primaryContainer
         : variant === "secondary" ? Md.secondaryContainer
         : variant === "tertiary" ? Md.tertiaryContainer : Md.surface
    border.width: variant === "outlined" ? 1 : 0
    border.color: Md.outlineVariant
    readonly property color ink: variant === "primary" ? Md.primaryContainerInk
         : variant === "secondary" ? Md.secondaryContainerInk
         : variant === "tertiary" ? Md.tertiaryContainerInk : Md.surfaceInk
}
