pragma ComponentBehavior: Bound
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// The frozen screen with the selected region lit up and the translated text drawn over the original.
PanelWindow {
    id: root

    required property var request
    property var blocks: []
    property bool busy: false
    property string errorText: ""
    property string sourceLanguage: ""
    property string targetLanguage: ""
    signal dismiss()
    signal copyAll()

    color: "transparent"
    WlrLayershell.namespace: "quickshell:screenTranslator"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; right: true; top: true; bottom: true }

    readonly property real regionX: request.x
    readonly property real regionY: request.y
    readonly property real regionW: request.w
    readonly property real regionH: request.h
    readonly property real scale: request.scale

    contentItem {
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.dismiss();
                event.accepted = true;
            }
        }
    }

    Item {
        id: frame
        anchors.fill: parent

        Image {
            id: shot
            anchors.fill: parent
            source: `file://${root.request.path}`
            fillMode: Image.Stretch
            cache: false
        }
        Rectangle {
            anchors.fill: parent
            color: ColorUtils.transparentize("#000000", 0.55)
        }

        // Click outside the region closes
        MouseArea {
            anchors.fill: parent
            onClicked: root.dismiss()
        }

        // The region, lit up
        Item {
            id: region
            x: root.regionX
            y: root.regionY
            width: root.regionW
            height: root.regionH
            clip: true

            Image {
                x: -root.regionX
                y: -root.regionY
                width: frame.width
                height: frame.height
                source: shot.source
                fillMode: Image.Stretch
                cache: false
            }

            MouseArea { anchors.fill: parent }  // clicks inside do not close

            Repeater {
                model: root.blocks
                delegate: Rectangle {
                    id: block
                    required property var modelData
                    readonly property real bx: modelData.x / root.scale
                    readonly property real by: modelData.y / root.scale
                    readonly property real bw: modelData.w / root.scale
                    readonly property real bh: modelData.h / root.scale
                    x: Math.max(0, bx - 4)
                    y: Math.max(0, by - 3)
                    width: Math.min(region.width - x, Math.max(bw + 8, 40))
                    height: Math.max(bh + 6, 18)
                    radius: 5
                    color: modelData.bg
                    border.width: 1
                    border.color: ColorUtils.transparentize(modelData.fg, 0.75)

                    Text {
                        anchors.fill: parent
                        anchors.margins: 3
                        text: block.modelData.translated
                        color: block.modelData.fg
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                        fontSizeMode: Text.Fit
                        minimumPixelSize: 8
                        font.pixelSize: Math.max(10, Math.min(28, block.bh * 0.72))
                        font.family: Appearance.font.family.main
                    }
                }
            }
        }
        Rectangle {
            x: region.x - 1; y: region.y - 1
            width: region.width + 2; height: region.height + 2
            color: "transparent"
            radius: 3
            border.width: 2
            border.color: Appearance.colors.colPrimary
        }

        // Status / actions
        Rectangle {
            id: chip
            readonly property real wanted: chipRow.implicitWidth + 24
            width: wanted
            height: 44
            radius: height / 2
            color: Appearance.m3colors.m3surfaceContainerHigh
            x: Math.max(8, Math.min(frame.width - width - 8, region.x + region.width / 2 - width / 2))
            y: region.y > height + 14 ? region.y - height - 8 : Math.min(frame.height - height - 8, region.y + region.height + 8)

            RowLayout {
                id: chipRow
                anchors.centerIn: parent
                spacing: 10

                MaterialSymbol {
                    text: root.errorText !== "" ? "error" : "translate"
                    iconSize: Appearance.font.pixelSize.larger
                    color: root.errorText !== "" ? Appearance.colors.colError : Appearance.colors.colPrimary
                }
                StyledText {
                    Layout.maximumWidth: Math.min(560, frame.width - 200)
                    elide: Text.ElideRight
                    color: Appearance.colors.colOnLayer1
                    text: root.busy ? Translation.tr("Reading and translating...")
                        : root.errorText !== "" ? root.errorText
                        : `${root.sourceLanguage} → ${root.targetLanguage}`
                }
                RippleButtonWithIcon {
                    visible: !root.busy && root.errorText === ""
                    materialIcon: "content_copy"
                    mainText: Translation.tr("Copy")
                    onClicked: root.copyAll()
                }
                RippleButtonWithIcon {
                    materialIcon: "close"
                    mainText: Translation.tr("Close")
                    onClicked: root.dismiss()
                }
            }
        }
    }
}
