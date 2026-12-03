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

EqPanel {
    id: railPanel
    readonly property Item presetNameField: newPresetNameField
    Layout.fillWidth: false
    Layout.preferredWidth: Math.round((parent ? parent.width : 0) * 0.34)
    Layout.fillHeight: true

    ColumnLayout {
        id: railPanelColumn
        anchors.fill: parent
        anchors.margins: view.panelPadding
        spacing: view.sectionSpacing

        // Now playing + presets, scrolled independently of the
        // rest of the popup - a long custom-preset list grows
        // this list, not the panel around it (see railFlick's
        // contentHeight below).
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: railFlick
                anchors.fill: parent
                // Leaves a dedicated gutter for the scroll
                // indicator below, so it floats in empty space
                // instead of overlapping the rightmost few
                // pixels of every row's content.
                anchors.rightMargin: 10
                clip: true
                contentWidth: width
                contentHeight: railColumn.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                // Fires every time contentHeight actually
                // changes - including the moment the "+"
                // button's save row finishes resizing
                // railColumn (see pendingSaveRowScroll above).
                // Reacting to the real change instead of
                // guessing how many event-loop turns a
                // Qt.callLater() needs is what makes this
                // reliable: a fixed-delay guess can fire before
                // the resize lands, or - if the rail was
                // already scrollable from existing custom
                // presets - fire "successfully" against the
                // stale, pre-resize height and never retry.
                onContentHeightChanged: {
                    if (!view.pendingSaveRowScroll) return
                    if (railFlick.contentHeight > railFlick.height) {
                        railFlick.contentY = railFlick.contentHeight - railFlick.height
                        view.pendingSaveRowScroll = false
                    }
                }

                TouchpadScrollArea { flickable: railFlick }

                ColumnLayout {
                    id: railColumn
                    width: railFlick.width
                    spacing: view.sectionSpacing

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: view.sectionSpacing
                        visible: view.player !== null

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                id: nowPlayingArt
                                Layout.preferredWidth: 46
                                Layout.preferredHeight: 46
                                color: ColorUtils.transparentize(view.blendedColors.colLayer1, 0.5)

                                layer.enabled: true
                                layer.effect: OpacityMask {
                                    maskSource: MaterialShape {
                                        shape: MaterialShape.Shape.Bun
                                        implicitSize: nowPlayingArt.width
                                    }
                                }

                                StyledImage {
                                    anchors.fill: parent
                                    source: view.displayedArtFilePath
                                    sourceSize.width: nowPlayingArt.width * 2
                                    sourceSize.height: nowPlayingArt.height * 2
                                    fillMode: Image.PreserveAspectCrop
                                    cache: false
                                    antialiasing: true
                                    visible: view.displayedArtFilePath.length > 0
                                }
                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    iconSize: Appearance.font.pixelSize.huge
                                    fill: 1
                                    text: "music_note"
                                    color: view.blendedColors.colOnLayer1
                                    visible: view.displayedArtFilePath.length === 0
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                StyledText {
                                    Layout.fillWidth: true
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    font.bold: true
                                    color: view.blendedColors.colOnLayer0
                                    elide: Text.ElideRight
                                    text: StringUtils.cleanMusicTitle(view.player?.trackTitle) || Translation.tr("Untitled")
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    font.pixelSize: Appearance.font.pixelSize.smallest
                                    color: view.blendedColors.colSubtext
                                    elide: Text.ElideRight
                                    text: view.player?.trackArtist ?? ""
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            EqTransportButton {
                                view: railPanel.view
                                iconName: "skip_previous"
                                downAction: () => view.player?.previous()
                            }

                            RippleButton {
                                id: playPauseButton
                                Layout.fillWidth: true
                                implicitHeight: 32
                                downAction: () => view.player?.togglePlaying()
                                buttonRadius: (view.player?.isPlaying ?? false) ? Appearance.rounding.normal : Appearance.rounding.full
                                colBackground: (view.player?.isPlaying ?? false) ? view.blendedColors.colPrimary : view.blendedColors.colSecondaryContainer
                                colBackgroundHover: (view.player?.isPlaying ?? false) ? view.blendedColors.colPrimaryHover : view.blendedColors.colSecondaryContainerHover
                                colRipple: (view.player?.isPlaying ?? false) ? view.blendedColors.colPrimaryActive : view.blendedColors.colSecondaryContainerActive
                                contentItem: MaterialSymbol {
                                    iconSize: Appearance.font.pixelSize.large
                                    fill: 1
                                    horizontalAlignment: Text.AlignHCenter
                                    color: (view.player?.isPlaying ?? false) ? view.blendedColors.colOnPrimary : view.blendedColors.colOnSecondaryContainer
                                    text: (view.player?.isPlaying ?? false) ? "pause" : "play_arrow"
                                }
                            }

                            EqTransportButton {
                                view: railPanel.view
                                iconName: "skip_next"
                                downAction: () => view.player?.next()
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 16

                            Loader {
                                anchors.fill: parent
                                active: view.player?.canSeek ?? false
                                sourceComponent: StyledSlider {
                                    configuration: StyledSlider.Configuration.Wavy
                                    highlightColor: view.blendedColors.colPrimary
                                    trackColor: view.blendedColors.colSecondaryContainer
                                    handleColor: view.blendedColors.colPrimary
                                    value: (view.player?.length > 0) ? view.player.position / view.player.length : 0
                                    onPressedChanged: if (!pressed) view.player.position = value * view.player.length
                                }
                            }
                            Loader {
                                anchors.fill: parent
                                active: !(view.player?.canSeek ?? false)
                                sourceComponent: StyledProgressBar {
                                    wavy: view.player?.isPlaying ?? false
                                    highlightColor: view.blendedColors.colPrimary
                                    trackColor: view.blendedColors.colSecondaryContainer
                                    value: (view.player?.length > 0) ? view.player.position / view.player.length : 0
                                }
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            font.features: { "tnum": 1 }
                            color: view.blendedColors.colSubtext
                            text: `${StringUtils.friendlyTimeForSeconds(view.player?.position)} / ${StringUtils.friendlyTimeForSeconds(view.player?.length)}`
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        implicitHeight: 1
                        color: ColorUtils.transparentize(view.blendedColors.colSubtext, 0.85)
                    }

                    // Shown when equalizer.sh detects it's never been saved to
                    // this EasyEffects preset before - applying an EQ change
                    // right now would replace your entire live pipeline with
                    // an equalizer-only one, silently dropping any other
                    // effects (Crystalizer, compressor, etc.) you've set up
                    // but not yet saved. The backend already refused to touch
                    // anything; this just tells you why nothing happened.
                    Rectangle {
                        Layout.fillWidth: true
                        visible: view.needsManualSave
                        Layout.minimumHeight: implicitHeight
                        radius: Appearance.rounding.normal
                        color: ColorUtils.transparentize(view.blendedColors.colPrimary, 0.85)
                        implicitHeight: warningText.implicitHeight + 16

                        // Pops/fades in rather than snapping into
                        // existence the instant equalizer.sh
                        // reports needsManualSave - this can
                        // appear right as someone's mid-drag on a
                        // band, so a hard cut reads as a glitch.
                        opacity: view.needsManualSave ? 1 : 0
                        scale: view.needsManualSave ? 1 : 0.94
                        transformOrigin: Item.Top
                        Behavior on opacity {
                            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: 200; easing.type: Easing.OutBack }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 6

                            MaterialSymbol {
                                Layout.alignment: Qt.AlignTop
                                iconSize: Appearance.font.pixelSize.normal
                                fill: 0
                                text: "info"
                                color: view.blendedColors.colPrimary
                            }
                            StyledText {
                                id: warningText
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: view.blendedColors.colOnLayer1
                                // Two different situations share this banner:
                                // someone with zero EasyEffects presets at all
                                // (a genuine first run) needs to be told to make
                                // one, not to go "save their setup" when there's
                                // nothing there to save yet. Someone who already
                                // has presets just needs to pick the right one.
                                text: view.availablePresets.length === 0
                                    ? Translation.tr("You don't have an EasyEffects preset yet. Make one below to start using this equalizer.")
                                    : Translation.tr("Pick one of your existing EasyEffects presets below, or save your current setup first (Presets tab \u2192 Save).")
                            }
                            EqPillChip {
                                view: railPanel.view
                                Layout.alignment: Qt.AlignVCenter
                                implicitHeight: 26
                                implicitWidth: choosePresetLabel.implicitWidth + 20
                                chipToggled: true
                                downAction: () => view.showActivePresetDialog = true
                                contentItem: StyledText {
                                    id: choosePresetLabel
                                    horizontalAlignment: Text.AlignHCenter
                                    font.pixelSize: Appearance.font.pixelSize.smallest
                                    color: view.blendedColors.colOnPrimary
                                    text: view.availablePresets.length === 0 ? Translation.tr("Create") : Translation.tr("Choose")
                                }
                            }
                        }
                    }

                    EqPanelHeader {
                        view: railPanel.view
                        text: Translation.tr("Presets")
                    }

                    // 2 columns x 4 rows so all 8 presets sit beside each other
                    // without needing to scroll (5 already fit in one column;
                    // this just gives the other 3 a partner column instead of
                    // hiding them below a Flickable).
                    GridLayout {
                        Layout.fillWidth: true
                        // Without this, adding custom presets grows the content
                        // below and the ColumnLayout compresses ALL children
                        // (including this grid) to make it fit, since nothing
                        // was pinned to a floor size - that's what was squishing
                        // Flat/Bass/etc. Pinning this to its own natural height
                        // means the custom section (which already scrolls) is
                        // the one that gives up space instead.
                        Layout.minimumHeight: implicitHeight
                        columns: 2
                        columnSpacing: view.itemSpacing
                        rowSpacing: view.itemSpacing

                        Repeater {
                            model: Object.keys(view.presetValues)

                            delegate: EqPillChip {
                                view: railPanel.view
                                id: presetBtn
                                required property string modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: 0
                                chipToggled: view.presetName === modelData
                                downAction: () => view.applyPreset(modelData)
                                contentItem: RowLayout {
                                    spacing: 4
                                    Item { implicitWidth: 4 }
                                    MaterialSymbol {
                                        iconSize: Appearance.font.pixelSize.normal
                                        fill: 0
                                        text: view.presetIcons[presetBtn.modelData] ?? "tune"
                                        color: presetBtn.chipToggled ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                                    }
                                    StyledText {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        text: Translation.tr(presetBtn.modelData)
                                        color: presetBtn.chipToggled ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                                    }
                                }
                            }
                        }
                    }

                    // Custom presets - save the current 10-band curve under a
                    // name via save_custom, list/apply saved ones via
                    // get_custom, remove via delete_custom. All three already
                    // existed in equalizer.sh; this is the first UI for them.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.minimumHeight: implicitHeight
                        EqPanelHeader {
                            view: railPanel.view
                            text: Translation.tr("Custom")
                        }
                        EqPillChip {
                            view: railPanel.view
                            implicitWidth: 26
                            implicitHeight: 26
                            visible: Object.keys(view.customPresets).length > 0
                            chipToggled: view.customEditMode
                            downAction: () => view.customEditMode = !view.customEditMode
                            contentItem: MaterialSymbol {
                                iconSize: Appearance.font.pixelSize.normal
                                fill: 0
                                horizontalAlignment: Text.AlignHCenter
                                text: view.customEditMode ? "check" : "edit"
                                color: view.customEditMode ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                            }
                        }
                        EqPillChip {
                            view: railPanel.view
                            implicitWidth: 26
                            implicitHeight: 26
                            downAction: () => view.showSaveDialog = !view.showSaveDialog
                            contentItem: MaterialSymbol {
                                iconSize: Appearance.font.pixelSize.normal
                                fill: 0
                                horizontalAlignment: Text.AlignHCenter
                                text: "add"
                                color: view.blendedColors.colOnLayer1
                            }
                        }
                    }

                    // Inline "save current curve as..." row, shown by the "+" above.
                    RowLayout {
                        Layout.fillWidth: true
                        visible: view.showSaveDialog
                        spacing: 6

                        opacity: view.showSaveDialog ? 1 : 0
                        scale: view.showSaveDialog ? 1 : 0.94
                        transformOrigin: Item.Top
                        Behavior on opacity {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }
                        Behavior on scale {
                            NumberAnimation { duration: 180; easing.type: Easing.OutBack }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 32
                            radius: Appearance.rounding.normal
                            color: ColorUtils.transparentize(view.blendedColors.colLayer1, 0.35)
                            border.width: newPresetNameField.activeFocus ? 1 : 0
                            border.color: view.blendedColors.colPrimary

                            TextInput {
                                id: newPresetNameField
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: TextInput.AlignVCenter
                                color: view.blendedColors.colOnLayer1
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                clip: true
                                onAccepted: view.saveCustomPreset(text)
                                Keys.onEscapePressed: { view.showSaveDialog = false }
                            }
                        }
                        EqPillChip {
                            view: railPanel.view
                            implicitWidth: 32
                            implicitHeight: 32
                            chipToggled: true
                            downAction: () => view.saveCustomPreset(newPresetNameField.text)
                            contentItem: MaterialSymbol {
                                iconSize: Appearance.font.pixelSize.normal
                                fill: 1
                                horizontalAlignment: Text.AlignHCenter
                                text: "check"
                                color: view.blendedColors.colOnPrimary
                            }
                        }
                        EqPillChip {
                            view: railPanel.view
                            implicitWidth: 32
                            implicitHeight: 32
                            downAction: () => { view.showSaveDialog = false; newPresetNameField.text = "" }
                            contentItem: MaterialSymbol {
                                iconSize: Appearance.font.pixelSize.normal
                                fill: 0
                                horizontalAlignment: Text.AlignHCenter
                                text: "close"
                                color: view.blendedColors.colOnLayer1
                            }
                        }
                    }

                    // Same layout as the built-in preset grid above, growing
                    // to fit however many are saved - railFlick (see above)
                    // now handles overflow, so this no longer needs its own
                    // height cap or scroll handling of its own.
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.minimumHeight: implicitHeight
                        visible: Object.keys(view.customPresets).length > 0
                        columns: 2
                        columnSpacing: view.itemSpacing
                        rowSpacing: view.itemSpacing

                        Repeater {
                            model: Object.keys(view.customPresets)

                            delegate: EqPillChip {
                                view: railPanel.view
                                id: customBtn
                                required property string modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: 0
                                Layout.preferredHeight: 34
                                chipToggled: view.presetName === modelData
                                downAction: () => view.customEditMode ? view.deleteCustomPreset(modelData) : view.applyCustomPreset(modelData)

                                // Pops in rather than appearing instantly - both
                                // when the panel first populates and when a
                                // freshly-saved custom preset lands in the grid.
                                opacity: 0
                                scale: 0.7
                                Component.onCompleted: {
                                    customBtn.opacity = 1
                                    customBtn.scale = 1
                                }
                                Behavior on opacity {
                                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                                }
                                Behavior on scale {
                                    NumberAnimation { duration: 260; easing.type: Easing.OutBack }
                                }

                                contentItem: RowLayout {
                                    spacing: 4
                                    Item { implicitWidth: 4 }
                                    MaterialSymbol {
                                        iconSize: Appearance.font.pixelSize.normal
                                        fill: 0
                                        text: view.customEditMode ? "delete" : "tune"
                                        color: customBtn.chipToggled ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                                    }
                                    StyledText {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        text: customBtn.modelData
                                        color: customBtn.chipToggled ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Hit zone for the scroll indicator - wider than the
            // 3px bar itself so hovering near the edge (not just
            // exactly on the bar) is enough to reveal it, and
            // pressing/dragging anywhere in this zone scrubs the
            // list (not just the thin 3px thumb itself, which is
            // too narrow to reliably grab with a mouse).
            MouseArea {
                id: railScrollDragArea
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 16
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor

                readonly property real trackHeight: railFlick.height
                readonly property real thumbHeight: railFlick.visibleArea.heightRatio * railScrollDragArea.trackHeight
                readonly property real maxThumbY: Math.max(0, railScrollDragArea.trackHeight - railScrollDragArea.thumbHeight)
                readonly property real maxContentY: Math.max(0, railFlick.contentHeight - railFlick.height)

                // Centers the thumb under the pointer and maps
                // that back to railFlick.contentY, the same way
                // any custom scrollbar thumb drag works - lets
                // both an initial press and a drag jump/scrub
                // the list, not just nudge it.
                function scrollToPointerY(pointerY) {
                    if (railScrollDragArea.maxThumbY <= 0) return
                    const thumbTop = Math.max(0, Math.min(pointerY - railScrollDragArea.thumbHeight / 2, railScrollDragArea.maxThumbY))
                    railFlick.contentY = (thumbTop / railScrollDragArea.maxThumbY) * railScrollDragArea.maxContentY
                }

                onPressed: (mouse) => railScrollDragArea.scrollToPointerY(mouse.y)
                onPositionChanged: (mouse) => {
                    if (railScrollDragArea.pressed) railScrollDragArea.scrollToPointerY(mouse.y)
                }
            }

            // Thin translucent scroll indicator for the rail's
            // own scrolling area, living in the gutter railFlick
            // reserves above (anchors.rightMargin: 10) so it
            // never sits on top of the content itself. Pushed
            // close to the panel's true right edge.
            //
            // Shown while actually scrolling, hovering nearby, or
            // dragging the thumb - and once none of those still
            // hold, kept visible for a short grace period instead
            // of vanishing instantly (railScrollHideTimer below),
            // so briefly drifting off the thin 3px bar mid-drag,
            // or just glancing away, doesn't yank it out of view.
            Rectangle {
                id: railScrollIndicator
                visible: railFlick.contentHeight > railFlick.height
                anchors.right: parent.right
                anchors.rightMargin: 1
                y: railFlick.visibleArea.yPosition * railFlick.height
                width: 3
                radius: 1.5
                height: railFlick.visibleArea.heightRatio * railFlick.height
                color: ColorUtils.transparentize(view.blendedColors.colSubtext, railScrollDragArea.pressed ? 0.35 : 0.6)
                opacity: railScrollIndicator.revealed ? 1 : 0

                property bool revealed: false
                readonly property bool wantsReveal: railFlick.moving || railFlick.flicking || railScrollDragArea.containsMouse || railScrollDragArea.pressed

                onWantsRevealChanged: {
                    if (railScrollIndicator.wantsReveal) {
                        // Something is actively asking for the
                        // thumb right now - show it immediately
                        // and cancel any pending hide.
                        railScrollHideTimer.stop()
                        railScrollIndicator.revealed = true
                    } else {
                        // Nothing wants it any more, but don't
                        // hide right away - give it a grace
                        // period first (see the Timer below).
                        railScrollHideTimer.restart()
                    }
                }

                Behavior on opacity {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }
            }

            // Delay before railScrollIndicator actually fades
            // out once nothing still wants it shown - restarted
            // every time wantsReveal drops back to false above,
            // and stopped/cancelled the moment it's true again.
            Timer {
                id: railScrollHideTimer
                interval: 900
                onTriggered: railScrollIndicator.revealed = false
            }
        }

        // Update '<name>' - only shown when the edit in progress
        // started from an existing named custom preset (see
        // editingCustomPresetName). The main Save pill below
        // only ever commits into whichever EasyEffects preset
        // is currently active - it never touches your saved
        // custom-preset shapes, so without this, editing
        // "MyBassBoost" and hitting Save would leave
        // "MyBassBoost" itself unchanged (next time you picked
        // it, you'd get the old values back). This writes the
        // current bands into that same custom-preset entry
        // directly, same as retyping its name into "save as"
        // would - just without having to retype it.
        EqPillChip {
            view: railPanel.view
            Layout.fillWidth: true
            Layout.minimumHeight: implicitHeight
            implicitHeight: 36
            visible: view.pending && view.editingCustomPresetName.length > 0
            chipToggled: false
            downAction: () => view.saveCustomPreset(view.editingCustomPresetName)
            contentItem: RowLayout {
                spacing: 6
                Item { Layout.fillWidth: true }
                MaterialSymbol {
                    iconSize: Appearance.font.pixelSize.normal
                    fill: 0
                    text: "sync"
                    color: view.blendedColors.colOnLayer1
                }
                StyledText {
                    font.pixelSize: Appearance.font.pixelSize.small
                    text: Translation.tr("Update \"%1\"").arg(view.editingCustomPresetName)
                    color: view.blendedColors.colOnLayer1
                    elide: Text.ElideRight
                }
                Item { Layout.fillWidth: true }
            }
        }

        // Save - the rail's primary action, not a full-width bar
        // spanning the whole popup. Placed after railFlick rather
        // than inside it, so it stays visible and full size no
        // matter how far the custom-preset list has scrolled -
        // railFlick above is what absorbs overflow now, never this.
        // Dragging a slider previews live audio on its own (see
        // liveApplyTimer above) but never touches the real saved
        // preset - this pill is now the ONLY thing that commits.
        EqPillChip {
            view: railPanel.view
            Layout.fillWidth: true
            Layout.minimumHeight: implicitHeight
            implicitHeight: 46
            enabled: view.pending
            chipToggled: true
            colBackgroundToggled: view.pending ? view.blendedColors.colPrimary : ColorUtils.transparentize(view.blendedColors.colLayer1, 0.35)
            colBackgroundToggledHover: view.pending ? view.blendedColors.colPrimaryHover : ColorUtils.mix(view.blendedColors.colLayer1, view.blendedColors.colOnLayer1, 0.92)
            downAction: () => view.saveChanges()
            contentItem: RowLayout {
                spacing: 6
                Item { Layout.fillWidth: true }
                MaterialSymbol {
                    iconSize: Appearance.font.pixelSize.large
                    fill: 1
                    text: view.pending ? "save" : "check_circle"
                    color: view.pending ? view.blendedColors.colOnPrimary : view.blendedColors.colSubtext
                    Behavior on color {
                        ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }
                }
                StyledText {
                    font.bold: true
                    text: view.pending ? Translation.tr("Save") : Translation.tr("Saved")
                    color: view.pending ? view.blendedColors.colOnPrimary : view.blendedColors.colSubtext
                    Behavior on color {
                        ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }
                }
                Item { Layout.fillWidth: true }
            }
        }
    }
}
