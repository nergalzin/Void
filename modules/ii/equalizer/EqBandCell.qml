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

// One band, built on the shell's own StyledSlider - the same real
// slider component the old vertical version used (there just rotated
// -90deg to stand upright). Kept flat/horizontal here since that's the
// layout that's staying: frequency label on the left, the slider filling
// the middle, live dB readout on the right.
RowLayout {
    // The EqualizerView this belongs to (colors, sizes, band state)
    required property Item view
    id: cell
    required property int index
    spacing: view.itemSpacing

    readonly property color accent: view.bandAccentColor(cell.index)

    StyledText {
        Layout.preferredWidth: 26
        font.pixelSize: Appearance.font.pixelSize.smallest
        font.features: { "tnum": 1 }
        color: view.blendedColors.colSubtext
        text: view.bandLabels[cell.index]
    }

    StyledSlider {
        id: bandSlider
        Layout.fillWidth: true
        Layout.fillHeight: true
        configuration: StyledSlider.Configuration.M
        from: -view.bandRange
        to: view.bandRange
        value: view.bands[cell.index] ?? 0
        highlightColor: cell.accent
        trackColor: ColorUtils.transparentize(cell.accent, 0.85)
        handleColor: cell.accent
        // The built-in stop-indicator dot (see StyledSlider's TrackDot)
        // defaults to marking value=1 - meaningful on a normal 0..1
        // slider, but this one's range is -bandRange..+bandRange, so
        // that default landed at a near-but-not-quite-center spot with
        // no relation to 0dB, and never moved when you dragged (it's a
        // fixed reference mark, not the handle). 0 is the actual center
        // of this range, i.e. true 0dB - and default dotColor/
        // dotColorHighlighted are also bumped for contrast, since the
        // 3px dot was easy to lose against these tinted fills.
        stopIndicatorValues: [0]
        dotColor: view.blendedColors.colOnLayer1
        dotColorHighlighted: view.blendedColors.colOnPrimary
        usePercentTooltip: false
        tooltipContent: `${Math.round(value) > 0 ? "+" : ""}${Math.round(value)} dB`
        onMoved: view.setBand(cell.index, value)

        Behavior on value {
            enabled: !bandSlider.pressed
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }
    }

    StyledText {
        Layout.preferredWidth: 28
        horizontalAlignment: Text.AlignRight
        font.pixelSize: Appearance.font.pixelSize.smallest
        font.features: { "tnum": 1 }
        color: cell.accent
        text: `${Math.round(view.bands[cell.index] ?? 0) > 0 ? "+" : ""}${Math.round(view.bands[cell.index] ?? 0)}`
    }
}
