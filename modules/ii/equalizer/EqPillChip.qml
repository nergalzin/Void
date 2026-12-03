import qs.modules.common
import qs.modules.common.widgets
import qs.services
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Qt5Compat.GraphicalEffects

// A fully-rounded, translucent chip - used for the header's icon
// buttons and the rail's preset list. colLayer1Hover/Active aren't part
// of the blended (art-tinted) color set, so the hover/active tones are
// derived locally the same way Appearance.colors itself derives them.
RippleButton {
    // The EqualizerView this belongs to (colors, sizes, band state)
    required property Item view
    id: chip
    property bool chipToggled: false
    buttonRadius: Appearance.rounding.full
    colBackground: ColorUtils.transparentize(view.blendedColors.colLayer1, chipToggled ? 1 : 0.35)
    colBackgroundHover: ColorUtils.mix(view.blendedColors.colLayer1, view.blendedColors.colOnLayer1, 0.92)
    colBackgroundToggled: view.blendedColors.colPrimary
    colBackgroundToggledHover: view.blendedColors.colPrimaryHover
    colRipple: ColorUtils.mix(view.blendedColors.colLayer1, view.blendedColors.colOnLayer1, 0.85)
    colRippleToggled: view.blendedColors.colPrimaryActive
    toggled: chipToggled
}
