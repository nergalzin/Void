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

// A section label in the same style everywhere it's used ("Presets",
// "Custom", "Bands") - one place to keep those consistent instead of
// re-typing the font size/weight/color on every StyledText.
StyledText {
    // The EqualizerView this belongs to (colors, sizes, band state)
    required property Item view
    Layout.fillWidth: true
    font.pixelSize: Appearance.font.pixelSize.small
    font.bold: true
    color: view.blendedColors.colSubtext
}
