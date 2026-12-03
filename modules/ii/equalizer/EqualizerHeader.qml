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

// Header - icon, title/preset, reset, close. Kept compact and
// secondary to the panels below - this is a status/actions strip,
// not the visual focus - so the two panels get as much height as
// possible.
RowLayout {
    id: section
    // The EqualizerView this belongs to
    required property Item view
    Layout.fillWidth: true
    spacing: 8

    MaterialShapeWrappedMaterialSymbol {
        wrappedShape: MaterialShape.Shape.Cookie6Sided
        text: "equalizer"
        fill: 1
        iconSize: Appearance.font.pixelSize.large
        padding: 9
        color: ColorUtils.transparentize(view.blendedColors.colPrimary, 0.85)
        colSymbol: view.blendedColors.colPrimary
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 0
        StyledText {
            Layout.fillWidth: true
            font.pixelSize: Appearance.font.pixelSize.large
            font.bold: true
            color: view.blendedColors.colOnLayer0
            elide: Text.ElideRight
            text: Translation.tr("Equalizer")
        }
        StyledText {
            Layout.fillWidth: true
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: view.blendedColors.colSubtext
            elide: Text.ElideRight
            text: `${Translation.tr("Preset")}: ${view.presetName}`
        }
    }

    // Dims the blurred-art background behind the popup - bright
    // covers can otherwise flash-bang the user. Collapsed to a
    // single icon by default; tapping it expands a slider inline
    // (see dimSliderWrap below) rather than permanently taking up
    // header space.
    EqPillChip {
        view: section.view
        id: dimChip
        implicitWidth: 34
        implicitHeight: 34
        chipToggled: view.dimExpanded
        downAction: () => view.dimExpanded = !view.dimExpanded
        contentItem: Item {
            anchors.fill: parent
            MaterialSymbol {
                anchors.centerIn: parent
                iconSize: Appearance.font.pixelSize.large
                fill: view.dimExpanded ? 1 : 0
                horizontalAlignment: Text.AlignHCenter
                color: view.dimExpanded ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                text: "contrast"
            }
        }
    }

    // Expands/retracts alongside dimChip above instead of always
    // reserving space - width and opacity both animate so it reads
    // as sliding out from under the icon, not popping in.
    Item {
        id: dimSliderWrap
        Layout.preferredWidth: view.dimExpanded ? 110 : 0
        Layout.preferredHeight: 34
        clip: true
        opacity: view.dimExpanded ? 1 : 0

        Behavior on Layout.preferredWidth {
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: view.dimExpanded ? 220 : 120; easing.type: Easing.OutCubic }
        }

        StyledSlider {
            id: dimSlider
            anchors.verticalCenter: parent.verticalCenter
            width: 110
            configuration: StyledSlider.Configuration.M
            from: 0
            to: view.dimAmountMax
            value: view.dimAmount
            highlightColor: view.blendedColors.colPrimary
            trackColor: ColorUtils.transparentize(view.blendedColors.colPrimary, 0.85)
            // Default stop-indicator value 1 is outside this
            // slider's 0..dimAmountMax range entirely (harmless,
            // just pointless) - clearing it rather than leaving an
            // unused Repeater iteration around.
            stopIndicatorValues: []
            handleColor: view.blendedColors.colPrimary
            usePercentTooltip: true
            onMoved: view.setDim(value)

            Behavior on value {
                enabled: !dimSlider.pressed
                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }
        }
    }

    EqPillChip {
        view: section.view
        implicitHeight: 34
        Layout.preferredWidth: autoLabel.implicitWidth + 40
        chipToggled: view.autoEnabled
        downAction: () => view.toggleAuto()
        contentItem: Item {
            anchors.fill: parent
            RowLayout {
                anchors.centerIn: parent
                spacing: 4
                MaterialSymbol {
                    iconSize: Appearance.font.pixelSize.smaller
                    fill: view.autoEnabled ? 1 : 0
                    text: "auto_awesome"
                    color: view.autoEnabled ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                }
                StyledText {
                    id: autoLabel
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    text: Translation.tr("Auto")
                    color: view.autoEnabled ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                }
            }
        }
    }

    EqPillChip {
        view: section.view
        implicitWidth: 34
        implicitHeight: 34
        chipToggled: view.showLastfmKeyDialog
        downAction: () => view.showLastfmKeyDialog = !view.showLastfmKeyDialog
        contentItem: Item {
            anchors.fill: parent
            MaterialSymbol {
                anchors.centerIn: parent
                iconSize: Appearance.font.pixelSize.large
                // Filled key = a key is already saved; outline = not set up yet.
                fill: view.lastfmKey.length > 0 ? 1 : 0
                horizontalAlignment: Text.AlignHCenter
                color: view.showLastfmKeyDialog ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                text: "key"
            }
        }
    }

    EqPillChip {
        view: section.view
        implicitWidth: 34
        implicitHeight: 34
        downAction: () => view.applyPreset("Flat")
        contentItem: MaterialSymbol {
            iconSize: Appearance.font.pixelSize.large
            fill: 0
            horizontalAlignment: Text.AlignHCenter
            color: view.blendedColors.colOnLayer1
            text: "refresh"
        }
    }

    EqPillChip {
        view: section.view
        implicitWidth: 34
        implicitHeight: 34
        downAction: () => view.closeRequested()
        contentItem: MaterialSymbol {
            iconSize: Appearance.font.pixelSize.large
            fill: 1
            horizontalAlignment: Text.AlignHCenter
            color: view.blendedColors.colOnLayer1
            text: "close"
        }
    }
}
