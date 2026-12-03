import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

/**
 * Privacy chip: a small capsule that only exists while an app uses the
 * microphone, the camera or shares the screen. Red when the screen is shared,
 * tertiary colour otherwise. Hover lists the apps, click mutes/unmutes the mic.
 */
MouseArea {
    id: root
    property bool vertical: Config.options.bar.vertical

    readonly property bool sharing: Privacy.screenSharing
    readonly property bool micMuted: Audio.source?.audio?.muted ?? false
    // Light pills (Material bar look) get the dark "container" tones, dark bars the bright ones,
    // so the chip always stands out from what is behind it.
    readonly property bool onLightPill: Appearance.barMaterialLook
    readonly property color chipColor: root.sharing
        ? (root.onLightPill ? Appearance.colors.colErrorContainer : Appearance.colors.colError)
        : (root.onLightPill ? Appearance.colors.colTertiaryContainer : Appearance.colors.colTertiary)
    readonly property color glyphColor: root.sharing
        ? (root.onLightPill ? Appearance.colors.colOnErrorContainer : Appearance.colors.colOnError)
        : (root.onLightPill ? Appearance.colors.colOnTertiaryContainer : Appearance.colors.colOnTertiary)

    implicitWidth: root.vertical ? chip.implicitHeight : chip.implicitWidth
    implicitHeight: root.vertical ? chip.implicitWidth : chip.implicitHeight

    hoverEnabled: !Config.options.bar.tooltips.clickToShow
    acceptedButtons: Qt.LeftButton
    cursorShape: Privacy.micActive ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: if (Privacy.micActive) Audio.toggleMicMute()

    Rectangle {
        id: chip
        anchors.centerIn: parent
        rotation: root.vertical ? 90 : 0
        implicitHeight: 22
        implicitWidth: glyphs.implicitWidth + 14
        radius: height / 2
        color: root.chipColor
        Behavior on color { ColorAnimation { duration: 250 } }

        // Pops in when it appears
        scale: Privacy.anyActive ? 1 : 0.6
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }

        RowLayout {
            id: glyphs
            anchors.centerIn: parent
            spacing: 3

            // Breathing dot, like a "recording" light
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 6
                implicitHeight: 6
                radius: 3
                color: root.glyphColor
                SequentialAnimation on opacity {
                    running: Privacy.anyActive
                    loops: Animation.Infinite
                    NumberAnimation { from: 1; to: 0.25; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.25; to: 1; duration: 900; easing.type: Easing.InOutSine }
                }
            }

            MaterialSymbol {
                visible: Privacy.screenSharing
                rotation: root.vertical ? -90 : 0
                text: "screen_share"
                iconSize: Appearance.font.pixelSize.normal
                fill: 1
                color: root.glyphColor
            }
            MaterialSymbol {
                visible: Privacy.cameraActive
                rotation: root.vertical ? -90 : 0
                text: "videocam"
                iconSize: Appearance.font.pixelSize.normal
                fill: 1
                color: root.glyphColor
            }
            MaterialSymbol {
                visible: Privacy.micActive
                rotation: root.vertical ? -90 : 0
                text: root.micMuted ? "mic_off" : "mic"
                iconSize: Appearance.font.pixelSize.normal
                fill: 1
                color: root.glyphColor
            }
        }
    }

    PrivacyPopup {
        hoverTarget: root
    }
}
