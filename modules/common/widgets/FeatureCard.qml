import QtQuick
import QtQuick.Layouts
import qs.modules.common

// Settings card for one feature: tinted icon badge, title + short description,
// and the controls pinned to the bottom. Same colour language as the sidebar home cards.
Rectangle {
    id: root

    property string icon: "apps"
    property string title: ""
    property string description: ""
    property color colContainer: Appearance.colors.colPrimaryContainer
    property color colOnContainer: Appearance.colors.colOnPrimaryContainer
    default property alias content: controls.data

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.preferredWidth: 1
    Layout.minimumHeight: layout.implicitHeight + 28
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer1

    ColumnLayout {
        id: layout
        anchors { fill: parent; margins: 14 }
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                implicitWidth: 44
                implicitHeight: 44
                radius: Appearance.rounding.full
                color: root.colContainer
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: root.icon
                    fill: 1
                    iconSize: 24
                    color: root.colOnContainer
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText {
                    Layout.fillWidth: true
                    text: root.title
                    font.pixelSize: Appearance.font.pixelSize.larger
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colOnLayer1
                    elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: root.description !== ""
                    text: root.description
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colSubtext
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
        }

        Item { Layout.fillHeight: true }

        ColumnLayout {
            id: controls
            Layout.fillWidth: true
            spacing: 6
        }
    }
}
