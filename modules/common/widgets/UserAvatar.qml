import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell.Io
import Qt5Compat.GraphicalEffects

Rectangle {
    id: root

    property real iconSize: 32
    property color iconColor: Appearance.colors.colOnPrimaryContainer
    readonly property alias status: avatarImage.status
    readonly property string picturePath: Config.options.profile.avatarPath !== "" && Config.options.profile.avatarPicture !== ""
        ? Config.options.profile.avatarPicture
        : `${FileUtils.trimFileProtocol(Directories.home)}/.face`

    // Only hand the path to Image once it exists: a missing ~/.face (the default)
    // otherwise logs "Cannot open" every time an avatar is created.
    property bool pictureExists: false
    onPicturePathChanged: {
        existsCheck.running = false
        existsCheck.running = true
    }
    Process {
        id: existsCheck
        running: true
        command: ["test", "-f", root.picturePath]
        onExited: (exitCode) => root.pictureExists = exitCode === 0
    }

    implicitWidth: 48
    implicitHeight: 48
    radius: width / 2
    color: avatarImage.status !== Image.Ready ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer1

    Image {
        id: avatarImage
        anchors.fill: parent
        anchors.margins: root.border.width
        source: root.pictureExists ? `file://${root.picturePath}` : ""
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        fillMode: Image.PreserveAspectCrop
        cache: false
        visible: status === Image.Ready
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: avatarImage.width
                height: avatarImage.height
                radius: Math.max(0, root.radius - root.border.width)
            }
        }
    }

    MaterialSymbol {
        anchors.centerIn: parent
        text: "account_circle"
        iconSize: root.iconSize
        color: root.iconColor
        visible: avatarImage.status !== Image.Ready
    }
}
