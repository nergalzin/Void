pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarRight.volumeMixer
import QtQuick
import QtQuick.Layouts

/**
 * Sidebar audio mixer: pick the output / input device and see the apps that are playing.
 * Picking a device also points Easy Effects at it when it is installed (see Audio.selectDevice).
 */
Rectangle {
    id: root

    // Which block is open: "", "output", "input" or "apps" (one at a time). Its list opens as a
    // floating panel next to the card, so the card keeps its height and never pushes the rest of
    // the sidebar around.
    property string expanded: ""
    property bool opensUp: true
    // Item that hosts the floating list. It has to be an ancestor that covers the whole sidebar:
    // Qt Quick does not deliver pointer events to an item drawn outside the bounds of its parent,
    // so a list parented to this card (which is only 168 px tall) is visible but not clickable.
    property Item overlayParent: null

    readonly property real padding: 6

    implicitHeight: content.implicitHeight + root.padding * 2
    implicitWidth: content.implicitWidth + root.padding * 2
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer1

    function toggleBlock(key) {
        if (root.expanded === key) {
            root.expanded = "";
            return;
        }
        // The list opens towards the middle of the window: up when the card is in the lower half
        let top = root;
        while (top.parent) top = top.parent;
        root.opensUp = root.mapToItem(null, 0, root.height / 2).y > top.height / 2;
        root.expanded = key;
    }

    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) root.expanded = "";
        }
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

    // The open list: floats above (or below) the card, over the rest of the sidebar
    Item {
        id: floating
        readonly property bool shown: root.expanded !== ""
        // Where the card is, in the coordinates of the item hosting the list
        property point origin: Qt.point(0, 0)
        function updateOrigin() {
            if (floating.parent) floating.origin = root.mapToItem(floating.parent, 0, 0);
        }
        parent: root.overlayParent ?? root
        onShownChanged: if (shown) floating.updateOrigin()
        Timer {
            interval: 100
            repeat: true
            running: floating.shown
            onTriggered: floating.updateOrigin()
        }
        width: root.width
        height: panel.height
        x: floating.origin.x
        y: floating.origin.y + (root.opensUp ? -panel.height - 6 : root.height + 6)
        z: 50
        visible: opacity > 0.01
        opacity: floating.shown ? 1 : 0

        Behavior on opacity {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }

        StyledRectangularShadow {
            target: panel
        }

        Rectangle {
            id: panel
            width: parent.width
            height: panelContent.implicitHeight + root.padding * 2
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer3Base
            border.width: 1
            border.color: ColorUtils.transparentize(Appearance.colors.colOutlineVariant, 0.4)

            ColumnLayout {
                id: panelContent
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: root.padding
                }
                spacing: 2

                // Keep the last list while the panel fades out
                property string shownKey: ""
                Connections {
                    target: root
                    function onExpandedChanged() {
                        if (root.expanded !== "") panelContent.shownKey = root.expanded;
                    }
                }

                DeviceList {
                    visible: panelContent.shownKey === "output"
                    isSink: true
                }
                DeviceList {
                    visible: panelContent.shownKey === "input"
                    isSink: false
                }
                AppsList {
                    visible: panelContent.shownKey === "apps"
                }
            }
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

    // Output / Input row of the card
    component DeviceBlock: BlockHeader {
        id: block
        required property bool isSink
        readonly property string key: block.isSink ? "output" : "input"
        readonly property var active: Audio.activeDevice(block.isSink)

        symbol: root.deviceIcon(block.active, block.isSink)
        title: block.isSink ? Translation.tr("Output") : Translation.tr("Input")
        subtitle: Audio.switchingDevice ? Translation.tr("Applying…")
            : (block.active ? Audio.friendlyDeviceName(block.active) : Translation.tr("No device"))
        open: root.expanded === block.key
        effects: Audio.viaEffects(block.isSink)
        onClicked: root.toggleBlock(block.key)
    }

    // Apps row of the card
    component AppsBlock: BlockHeader {
        id: apps
        readonly property int count: Audio.outputAppGroupKeys.length

        symbol: "graphic_eq"
        title: Translation.tr("Apps")
        subtitle: apps.count === 0 ? Translation.tr("No apps")
            : Translation.tr("%1 apps").arg(apps.count)
        open: root.expanded === "apps"
        onClicked: root.toggleBlock("apps")
    }

    // The devices of the floating panel
    component DeviceList: ColumnLayout {
        id: list
        required property bool isSink
        readonly property list<var> devices: Audio.realDevices(list.isSink)
        readonly property var active: Audio.activeDevice(list.isSink)

        Layout.fillWidth: true
        spacing: 2

        Repeater {
            model: list.devices

            delegate: RippleButton {
                id: item
                required property var modelData
                readonly property bool current: item.modelData.id === list.active?.id

                Layout.fillWidth: true
                implicitHeight: 40
                buttonRadius: Appearance.rounding.small
                enabled: !Audio.switchingDevice
                toggled: item.current
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                colRippleToggled: Appearance.colors.colSecondaryContainerActive
                onClicked: Audio.selectDevice(list.isSink, item.modelData)

                contentItem: RowLayout {
                    spacing: 10

                    MaterialSymbol {
                        Layout.leftMargin: 10
                        iconSize: 20
                        text: root.deviceIcon(item.modelData, list.isSink)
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
            visible: list.devices.length === 0
            Layout.fillWidth: true
            Layout.margins: 10
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colSubtext
            text: Translation.tr("No devices found")
        }
    }

    // The apps of the floating panel: one volume slider each (scrolls when there are many)
    component AppsList: StyledFlickable {
        id: appsFlick
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(appsColumn.implicitHeight, 260)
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
                visible: Audio.outputAppGroupKeys.length === 0
                Layout.fillWidth: true
                Layout.margins: 10
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                text: Translation.tr("Apps that play sound will show up here")
            }
        }
    }
}
