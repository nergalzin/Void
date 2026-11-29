import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

/**
 * Row of swatches sampled from the current wallpaper. Clicking one makes it the
 * theme's main colour (appearance.palette.accentColor, via switchwall.sh --color);
 * "Auto" clears the override so the colour comes from the wallpaper again.
 */
ColumnLayout {
    id: root
    spacing: 6

    readonly property string wallpaperPath: Config.options.background.wallpaperPath
    readonly property bool wallpaperIsVideo: /(\.(mp4|webm|mkv|avi|mov)|\/project\.json)$/i.test(wallpaperPath)
    readonly property string accent: (Config.options.appearance.palette.accentColor ?? "").toLowerCase()

    function hex(c) {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }

    // Distinct swatches, most vivid first: a muddy grey makes a poor theme colour.
    readonly property var swatches: {
        const seen = {};
        const out = [];
        for (const c of quantizer.colors) {
            const h = root.hex(c);
            if (seen[h]) continue;
            seen[h] = true;
            // skip near-duplicates of a colour already listed
            if (out.some(o => Math.hypot(o.color.r - c.r, o.color.g - c.g, o.color.b - c.b) < 0.1)) continue;
            out.push({ hex: h, color: c, vivid: c.hslSaturation * (1 - Math.abs(2 * c.hslLightness - 1)) });
        }
        out.sort((a, b) => b.vivid - a.vivid);
        return out;
    }

    function apply(value) {
        Quickshell.execDetached([Directories.wallpaperSwitchScriptPath, "--noswitch", "--color", value]);
    }

    ColorQuantizer {
        id: quantizer
        source: Qt.resolvedUrl(root.wallpaperIsVideo ? Config.options.background.thumbnailPath : root.wallpaperPath)
        depth: 3 // 2^3 = 8 colours
        rescaleSize: 64
    }

    StyledText {
        text: Translation.tr("Pick a theme color from this wallpaper")
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: Appearance.colors.colSubtext
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6

        // Auto: no override
        Rectangle {
            id: autoChip
            readonly property bool selected: root.accent === ""
            width: 40; height: 40
            radius: Appearance.rounding.full
            color: selected ? Appearance.colors.colPrimary : Appearance.colors.colSecondaryContainer
            MaterialSymbol {
                anchors.centerIn: parent
                text: "auto_awesome"
                iconSize: Appearance.font.pixelSize.larger
                color: autoChip.selected ? Appearance.colors.colOnPrimary : Appearance.colors.colOnSecondaryContainer
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.apply("clear")
            }
            StyledToolTip { text: Translation.tr("Automatic (from the wallpaper)") }
        }

        Repeater {
            model: root.swatches
            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool selected: root.accent === modelData.hex
                width: 40; height: 40
                radius: Appearance.rounding.full
                color: modelData.color
                border.width: selected ? 3 : 1
                border.color: selected ? Appearance.colors.colOnLayer1 : Appearance.colors.colOutlineVariant

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: chip.selected
                    text: "check"
                    iconSize: Appearance.font.pixelSize.larger
                    color: chip.modelData.color.hslLightness > 0.55 ? "#000000" : "#ffffff"
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.apply(chip.modelData.hex)
                }
                StyledToolTip { text: chip.modelData.hex.toUpperCase() }
            }
        }
    }
}
