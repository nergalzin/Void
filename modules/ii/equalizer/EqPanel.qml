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

// The one container every major panel is built from - same radius,
// padding, tint and border everywhere (see panelRadius/panelPadding/
// panelColor/panelBorderColor above) so the rail and the band cluster
// read as the same kind of surface instead of two one-off rectangles.
// Fixed-size by design: panels get their height from the layout around
// them (Layout.fillHeight in bodyRow), never from their own content, so
// opening a dialog or saving a tenth custom preset scrolls inside the
// panel instead of resizing it.
Rectangle {
    // The EqualizerView this belongs to (colors, sizes, band state)
    required property Item view
    radius: view.panelRadius
    color: view.panelColor
    border.width: 1
    border.color: view.panelBorderColor

    // view.panelColor/panelBorderColor derive from view.blendedColors,
    // which settles onto new album art in place rather than ever being
    // swapped for a new object - see the curve graph's colorSignature
    // fix. Both panels retint here too, so they ease into it right
    // along with the graph instead of hard-cutting.
    Behavior on color {
        ColorAnimation { duration: 420; easing.type: Easing.OutCubic }
    }
    Behavior on border.color {
        ColorAnimation { duration: 420; easing.type: Easing.OutCubic }
    }
}
