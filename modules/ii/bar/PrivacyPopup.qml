import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.services

StyledPopup {
    id: root

    readonly property bool micMuted: Audio.source?.audio?.muted ?? false

    // One row per app per kind
    readonly property var rows: {
        let out = [];
        for (const a of Privacy.screenApps) out.push({ kind: "screen", name: a.name, icon: a.icon });
        for (const a of Privacy.cameraApps) out.push({ kind: "camera", name: a.name, icon: a.icon });
        for (const a of Privacy.micApps) out.push({ kind: "mic", name: a.name, icon: a.icon });
        return out;
    }

    function kindLabel(kind) {
        switch (kind) {
        case "screen": return Translation.tr("Sharing your screen");
        case "camera": return Translation.tr("Using the camera");
        default: return root.micMuted ? Translation.tr("Microphone (muted)") : Translation.tr("Using the microphone");
        }
    }
    function kindIcon(kind) {
        switch (kind) {
        case "screen": return "screen_share";
        case "camera": return "videocam";
        default: return root.micMuted ? "mic_off" : "mic";
        }
    }

    Item {
        implicitWidth: 300
        implicitHeight: column.implicitHeight

        ColumnLayout {
            id: column
            width: parent.width
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 3
                spacing: 7

                MaterialShapeWrappedMaterialSymbol {
                    shape: MaterialShape.Shape.Circle
                    text: "privacy_tip"
                    iconSize: Appearance.font.pixelSize.large
                    implicitSize: 36
                    color: Privacy.screenSharing ? Appearance.colors.colErrorContainer : Appearance.colors.colTertiaryContainer
                    colSymbol: Privacy.screenSharing ? Appearance.colors.colOnErrorContainer : Appearance.colors.colOnTertiaryContainer
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: -3
                    StyledText {
                        text: Translation.tr("Privacy")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: Font.Medium
                        color: Appearance.colors.colOnSurfaceVariant
                    }
                    StyledText {
                        text: root.rows.length === 1 ? Translation.tr("1 app is using your devices")
                            : Translation.tr("%1 apps are using your devices").arg(root.rows.length)
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnSurfaceVariant
                        opacity: 0.6
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Repeater {
                    model: root.rows
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        readonly property bool danger: modelData.kind === "screen"
                        Layout.fillWidth: true
                        implicitHeight: rowContent.implicitHeight + 18
                        radius: Appearance.rounding.small
                        color: Appearance.colors.colSurfaceContainerLow

                        RowLayout {
                            id: rowContent
                            anchors {
                                fill: parent
                                leftMargin: 12
                                rightMargin: 12
                            }
                            spacing: 10

                            AppIcon {
                                implicitSize: 26
                                source: SystemAppearance.iconPath(AppSearch.guessIcon(row.modelData.icon), "application-x-executable")
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: -2
                                StyledText {
                                    Layout.fillWidth: true
                                    text: row.modelData.name
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    font.weight: Font.Medium
                                    color: Appearance.colors.colOnSurfaceVariant
                                }
                                StyledText {
                                    text: root.kindLabel(row.modelData.kind)
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: row.danger ? Appearance.colors.colError : Appearance.colors.colOnSurfaceVariant
                                    opacity: row.danger ? 1 : 0.7
                                }
                            }

                            MaterialSymbol {
                                text: root.kindIcon(row.modelData.kind)
                                iconSize: Appearance.font.pixelSize.larger
                                fill: 1
                                color: row.danger ? Appearance.colors.colError : Appearance.colors.colTertiary
                            }
                        }
                    }
                }
            }

            StyledText {
                visible: Privacy.micActive
                Layout.fillWidth: true
                Layout.leftMargin: 3
                text: root.micMuted ? Translation.tr("Click to unmute the microphone") : Translation.tr("Click to mute the microphone")
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: Appearance.colors.colOnSurfaceVariant
                opacity: 0.6
            }
        }
    }
}
