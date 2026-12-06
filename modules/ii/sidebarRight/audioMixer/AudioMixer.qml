pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.sidebarRight.volumeMixer
import QtQuick
import QtQuick.Layouts

/**
 * Sidebar audio mixer: pick the output / input device and see the apps that are playing.
 * Picking a device also points Easy Effects at it when it is installed (see Audio.selectDevice).
 */
Rectangle {
    id: root

    // Which block is open: "", "output", "input" or "apps" (one at a time)
    property string expanded: ""

    readonly property real padding: 6

    implicitHeight: content.implicitHeight + root.padding * 2
    implicitWidth: content.implicitWidth + root.padding * 2
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer1

    function toggleBlock(key) {
        root.expanded = root.expanded === key ? "" : key;
    }

    function deviceIcon(node, isSink) {
        const text = `${node?.name ?? ""} ${node?.description ?? ""}`.toLowerCase();
        if (text.includes("bluez") || text.includes("bluetooth")) return isSink ? "headphones" : "headset_mic";
        if (text.includes("hdmi") || text.includes("displayport")) return "tv";
        if (text.includes("usb")) return isSink ? "speaker" : "mic_external_on";
        return isSink ? "speaker" : "mic";
    }

    ColumnLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: root.padding
        }
        spacing: 0

        DeviceBlock { isSink: true }
        DeviceBlock { isSink: false }
        AppsBlock {
            visible: Config.options.sidebar.audioMixer.showApps
        }
    }

    // Round icon on the left of a header (same look as the quick toggles' icon discs)
    component IconDisc: Rectangle {
        id: disc
        property string icon: ""
        property bool highlighted: false
        implicitWidth: 36
        implicitHeight: 36
        radius: Appearance.rounding.full
        color: disc.highlighted ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2

        MaterialSymbol {
            anchors.centerIn: parent
            iconSize: 20
            text: disc.icon
            color: disc.highlighted ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer2
        }
    }

    // Header row of a block: icon, title + subtitle, optional badge, chevron
    component BlockHeader: RippleButton {
        id: header
        property string symbol: ""
        property string title: ""
        property string subtitle: ""
        property bool open: false
        property bool effects: false // sound passes through Easy Effects
        property bool busy: false

        Layout.fillWidth: true
        implicitHeight: 52
        buttonRadius: Appearance.rounding.small

        contentItem: RowLayout {
            spacing: 10

            IconDisc {
                Layout.leftMargin: 6
                Layout.alignment: Qt.AlignVCenter
                icon: header.symbol
                highlighted: header.open
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: -2

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                    text: header.title
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer1
                    text: header.subtitle
                    animateChange: true
                }
            }

            // Easy Effects is in the path: the choice is applied there too
            Rectangle {
                visible: header.effects
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 26
                implicitHeight: 26
                radius: Appearance.rounding.full
                color: Appearance.colors.colSecondaryContainer

                MaterialSymbol {
                    anchors.centerIn: parent
                    iconSize: 16
                    text: "instant_mix"
                    color: Appearance.colors.colOnSecondaryContainer
                }
            }

            MaterialSymbol {
                Layout.rightMargin: 8
                Layout.alignment: Qt.AlignVCenter
                iconSize: 22
                text: "expand_more"
                color: Appearance.colors.colSubtext
                rotation: header.open ? 180 : 0
                Behavior on rotation {
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }
            }
        }
    }

    // Animated drawer that shows its content when `open`
    component Drawer: Item {
        id: drawer
        property bool open: false
        default property alias contentData: inner.data

        Layout.fillWidth: true
        implicitHeight: drawer.open ? inner.implicitHeight : 0
        clip: true
        visible: implicitHeight > 0.5

        Behavior on implicitHeight {
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }

        ColumnLayout {
            id: inner
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            spacing: 2
        }
    }

    component DeviceBlock: ColumnLayout {
        id: block
        required property bool isSink
        readonly property string key: block.isSink ? "output" : "input"
        readonly property bool open: root.expanded === block.key
        readonly property list<var> devices: Audio.realDevices(block.isSink)
        readonly property var active: Audio.activeDevice(block.isSink)

        Layout.fillWidth: true
        spacing: 0

        BlockHeader {
            symbol: root.deviceIcon(block.active, block.isSink)
            title: block.isSink ? Translation.tr("Output") : Translation.tr("Input")
            subtitle: Audio.switchingDevice ? Translation.tr("Applying…")
                : (block.active ? Audio.friendlyDeviceName(block.active) : Translation.tr("No device"))
            open: block.open
            effects: Audio.viaEffects(block.isSink)
            onClicked: root.toggleBlock(block.key)
        }

        Drawer {
            open: block.open

            Repeater {
                model: block.devices

                delegate: RippleButton {
                    id: item
                    required property var modelData
                    readonly property bool current: item.modelData.id === block.active?.id

                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    implicitHeight: 40
                    buttonRadius: Appearance.rounding.small
                    enabled: !Audio.switchingDevice
                    toggled: item.current
                    colBackgroundToggled: Appearance.colors.colSecondaryContainer
                    colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                    colRippleToggled: Appearance.colors.colSecondaryContainerActive
                    onClicked: Audio.selectDevice(block.isSink, item.modelData)

                    contentItem: RowLayout {
                        spacing: 10

                        MaterialSymbol {
                            Layout.leftMargin: 10
                            iconSize: 20
                            text: root.deviceIcon(item.modelData, block.isSink)
                            color: item.current ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                        }
                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.font.pixelSize.small
                            color: item.current ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                            text: Audio.friendlyDeviceName(item.modelData)
                        }
                        MaterialSymbol {
                            Layout.rightMargin: 10
                            visible: item.current
                            iconSize: 20
                            text: "check"
                            color: Appearance.colors.colOnSecondaryContainer
                        }
                    }
                }
            }

            StyledText {
                visible: block.devices.length === 0
                Layout.fillWidth: true
                Layout.margins: 10
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                text: Translation.tr("No devices found")
            }
        }
    }

    component AppsBlock: ColumnLayout {
        id: apps
        readonly property bool open: root.expanded === "apps"
        readonly property int count: Audio.outputAppGroupKeys.length

        Layout.fillWidth: true
        spacing: 0

        BlockHeader {
            symbol: "graphic_eq"
            title: Translation.tr("Apps")
            subtitle: apps.count === 0 ? Translation.tr("No apps")
                : Translation.tr("%1 apps").arg(apps.count)
            open: apps.open
            onClicked: root.toggleBlock("apps")
        }

        Drawer {
            open: apps.open

            StyledFlickable {
                id: appsFlick
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(appsColumn.implicitHeight, 190)
                contentHeight: appsColumn.implicitHeight
                clip: true

                ColumnLayout {
                    id: appsColumn
                    width: appsFlick.width
                    spacing: 6

                    Repeater {
                        model: Audio.outputAppGroupKeys

                        delegate: VolumeMixerEntry {
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.leftMargin: 8
                            Layout.rightMargin: 8
                            isSink: true
                            groupKey: modelData
                        }
                    }

                    StyledText {
                        visible: apps.count === 0
                        Layout.fillWidth: true
                        Layout.margins: 10
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.colors.colSubtext
                        text: Translation.tr("Apps that play sound will show up here")
                    }
                }
            }
        }
    }
}
