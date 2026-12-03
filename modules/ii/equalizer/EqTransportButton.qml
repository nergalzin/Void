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

// Compact transport icon button for the rail's prev/next controls.
RippleButton {
    // The EqualizerView this belongs to (colors, sizes, band state)
    required property Item view
    implicitWidth: 24
    implicitHeight: 24
    property var iconName
    colBackground: ColorUtils.transparentize(view.blendedColors.colSecondaryContainer, 1)
    colBackgroundHover: view.blendedColors.colSecondaryContainerHover
    colRipple: view.blendedColors.colSecondaryContainerActive
    contentItem: MaterialSymbol {
        iconSize: Appearance.font.pixelSize.huge
        fill: 1
        horizontalAlignment: Text.AlignHCenter
        color: view.blendedColors.colOnSecondaryContainer
        text: iconName
        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
    }
}
