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

// Band cluster + preamp, stacked vertically: 2 columns of
// horizontal StyledSliders (5 rows) for the 10 bands, plus one
// full-width master gain slider underneath. Same Panel as the
// rail on the left, so the pair reads as one matched set of
// cards rather than a bordered rail next to bare content.
EqPanel {
    id: eqPanel
    readonly property Item presetField: activePresetField
    Layout.fillWidth: true
    Layout.fillHeight: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: view.panelPadding
        spacing: view.sectionSpacing

        // Bands + preamp, scrolled independently of the rest of
        // the popup - same reasoning as railFlick on the left:
        // a narrow/short popup would otherwise squash the band
        // sliders and preamp control instead of letting this
        // side scroll too.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: eqFlick
                anchors.fill: parent
                // Leaves a dedicated gutter for the scroll
                // indicator below, so it floats in empty space
                // instead of overlapping the rightmost few
                // pixels of every row's content.
                anchors.rightMargin: 10
                clip: true
                contentWidth: width
                contentHeight: eqColumn.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                TouchpadScrollArea { flickable: eqFlick }

                ColumnLayout {
                    id: eqColumn
                    width: eqFlick.width
                    spacing: view.sectionSpacing

                    EqPanelHeader {
                        view: eqPanel.view
                        text: Translation.tr("Bands")
                    }

                    // Purely visual read-out of the current curve shape -
                    // not interactive (drag the sliders below to change
                    // anything). Redraws whenever view.bands changes,
                    // via the Connections below, since Canvas only
                    // auto-repaints on its own geometry changes, not on
                    // arbitrary property changes elsewhere.
                    //
                    // Styled to read as the Material 3 Expressive
                    // counterpart of the sliders below: a thicker glowing
                    // gradient line, a soft tinted fill ballooning out from
                    // the 0dB line toward wherever the curve strays from
                    // it, and dots drawn like little slider thumbs (a
                    // filled center ring-fenced by the panel's own surface
                    // color) instead of flat dots.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 84
                        Layout.minimumHeight: 72
                        radius: view.panelRadius
                        color: ColorUtils.transparentize(view.blendedColors.colLayer1, 0.35)
                        border.width: 1
                        border.color: view.panelBorderColor

                        Canvas {
                            id: eqCurveCanvas
                            anchors.fill: parent
                            anchors.margins: 6

                            // The values actually drawn - eased toward
                            // view.bands rather than snapping straight to it,
                            // so switching presets makes the curve visibly
                            // flow into its new shape instead of jump-cutting.
                            property var displayBands: view.bands.slice()
                            property var animFrom: view.bands.slice()
                            property var animTo: view.bands.slice()
                            property real animProgress: 1

                            // view.blendedColors is the live art/blur-tinted
                            // scheme - its individual colors (colPrimary,
                            // colSecondary, ...) animate in place as the blur
                            // background settles on new art, rather than the
                            // blendedColors object itself ever being swapped
                            // out. Everything else on this page picks that up
                            // for free through plain property bindings (e.g.
                            // `color: view.blendedColors.colPrimary`), but
                            // Canvas painting is imperative JS, not a binding -
                            // it only ever repaints when requestPaint() is
                            // called, so it needs an explicit real binding to
                            // notice those in-place color changes. This string
                            // is that binding: touching each color here makes
                            // QML wire up a dependency on that color's own
                            // change notifier, so colorSignature changes (and
                            // this repaints) the moment any of them do -
                            // catching live blur-color transitions the same way
                            // onBandsChanged catches live band edits.
                            readonly property string colorSignature: [
                                view.blendedColors.colPrimary,
                                view.blendedColors.colSecondary,
                                view.blendedColors.colSubtext,
                                view.blendedColors.colLayer1
                            ].join("|")
                            onColorSignatureChanged: eqCurveCanvas.requestPaint()

                            onAnimProgressChanged: {
                                if (eqCurveCanvas.animFrom.length !== eqCurveCanvas.animTo.length) return
                                const next = []
                                for (let i = 0; i < eqCurveCanvas.animTo.length; i++) {
                                    const a = eqCurveCanvas.animFrom[i]
                                    const b = eqCurveCanvas.animTo[i]
                                    next.push(a + (b - a) * eqCurveCanvas.animProgress)
                                }
                                eqCurveCanvas.displayBands = next
                                eqCurveCanvas.requestPaint()
                            }

                            NumberAnimation {
                                id: curveAnim
                                target: eqCurveCanvas
                                property: "animProgress"
                                from: 0
                                to: 1
                                duration: 420
                                easing.type: Easing.OutCubic
                            }

                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.reset()

                                const padX = 10
                                const padY = 12
                                const innerW = width - padX * 2
                                const innerH = height - padY * 2
                                const midY = padY + innerH / 2

                                const n = view.bands.length
                                if (n < 2) return

                                // Faint vertical guides at each band position,
                                // echoing the frequency-grid look of a proper
                                // graph rather than a bare sparkline.
                                ctx.strokeStyle = ColorUtils.transparentize(view.blendedColors.colSubtext, 0.92)
                                ctx.lineWidth = 1
                                for (let g = 0; g < n; g++) {
                                    const gx = padX + (innerW * g) / (n - 1)
                                    ctx.beginPath()
                                    ctx.moveTo(gx, padY)
                                    ctx.lineTo(gx, height - padY)
                                    ctx.stroke()
                                }

                                // 0dB reference line
                                ctx.strokeStyle = ColorUtils.transparentize(view.blendedColors.colSubtext, 0.8)
                                ctx.lineWidth = 1
                                ctx.beginPath()
                                ctx.moveTo(padX, midY)
                                ctx.lineTo(width - padX, midY)
                                ctx.stroke()

                                const source = (eqCurveCanvas.displayBands && eqCurveCanvas.displayBands.length === n)
                                    ? eqCurveCanvas.displayBands : view.bands
                                const pts = []
                                for (let i = 0; i < n; i++) {
                                    const x = padX + (innerW * i) / (n - 1)
                                    const v = Math.max(-view.bandRange, Math.min(view.bandRange, source[i]))
                                    const y = midY - (v / view.bandRange) * (innerH / 2)
                                    pts.push({ x: x, y: y })
                                }

                                // Builds the same smoothed spline path used for
                                // both the fill and the stroke below, so the two
                                // always agree exactly on the curve's shape.
                                function tracePath() {
                                    ctx.moveTo(pts[0].x, pts[0].y)
                                    for (let j = 0; j < pts.length - 1; j++) {
                                        const xc = (pts[j].x + pts[j + 1].x) / 2
                                        const yc = (pts[j].y + pts[j + 1].y) / 2
                                        ctx.quadraticCurveTo(pts[j].x, pts[j].y, xc, yc)
                                    }
                                    ctx.quadraticCurveTo(
                                        pts[pts.length - 1].x, pts[pts.length - 1].y,
                                        pts[pts.length - 1].x, pts[pts.length - 1].y
                                    )
                                }

                                // Soft tinted area between the curve and the 0dB
                                // line - colored toward primary above the line
                                // (boosted bands) and secondary below it (cut
                                // bands), fading to nothing right at 0dB so the
                                // fill reads as "distance from flat" rather than
                                // "area under the curve".
                                const fillGrad = ctx.createLinearGradient(0, 0, 0, height)
                                const midStop = Math.max(0, Math.min(1, midY / height))
                                fillGrad.addColorStop(0, ColorUtils.transparentize(view.blendedColors.colPrimary, 0.72))
                                fillGrad.addColorStop(midStop, ColorUtils.transparentize(view.blendedColors.colPrimary, 1))
                                fillGrad.addColorStop(midStop, ColorUtils.transparentize(view.blendedColors.colSecondary, 1))
                                fillGrad.addColorStop(1, ColorUtils.transparentize(view.blendedColors.colSecondary, 0.72))

                                ctx.beginPath()
                                tracePath()
                                ctx.lineTo(pts[pts.length - 1].x, midY)
                                ctx.lineTo(pts[0].x, midY)
                                ctx.closePath()
                                ctx.fillStyle = fillGrad
                                ctx.fill()

                                // Same bass-tinted-primary -> treble-tinted-secondary
                                // gradient as the band sliders themselves, so the
                                // curve reads as one continuous thing with them -
                                // thicker and softly glowing for the Expressive feel.
                                const lineGrad = ctx.createLinearGradient(padX, 0, width - padX, 0)
                                lineGrad.addColorStop(0, view.blendedColors.colPrimary)
                                lineGrad.addColorStop(1, view.blendedColors.colSecondary)

                                ctx.save()
                                ctx.shadowColor = ColorUtils.transparentize(view.blendedColors.colPrimary, 0.6)
                                ctx.shadowBlur = 6
                                ctx.strokeStyle = lineGrad
                                ctx.lineWidth = 3
                                ctx.lineJoin = "round"
                                ctx.lineCap = "round"
                                ctx.beginPath()
                                tracePath()
                                ctx.stroke()
                                ctx.restore()

                                // Dots drawn as little slider thumbs - a solid
                                // accent-colored center fenced by a ring in the
                                // panel's own surface color - rather than flat
                                // dots, tying them visually to the handles below.
                                for (let k = 0; k < pts.length; k++) {
                                    ctx.beginPath()
                                    ctx.arc(pts[k].x, pts[k].y, 5.5, 0, Math.PI * 2)
                                    ctx.fillStyle = view.blendedColors.colLayer1
                                    ctx.fill()

                                    ctx.beginPath()
                                    ctx.arc(pts[k].x, pts[k].y, 3.5, 0, Math.PI * 2)
                                    ctx.fillStyle = view.bandAccentColor(k)
                                    ctx.fill()
                                }
                            }

                            Connections {
                                target: eqPanel.view
                                function onBandsChanged() {
                                    // Ease from wherever the curve is currently
                                    // sitting (mid-animation or at rest) toward
                                    // the new band values, rather than restarting
                                    // from the old target every time - so rapid
                                    // successive changes (e.g. Auto EQ re-scoring)
                                    // don't stutter.
                                    eqCurveCanvas.animFrom = eqCurveCanvas.displayBands.slice()
                                    eqCurveCanvas.animTo = view.bands.slice()
                                    curveAnim.restart()
                                }
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        Layout.minimumHeight: implicitHeight
                        columns: 2
                        columnSpacing: view.itemSpacing
                        rowSpacing: view.itemSpacing

                        Repeater {
                            model: view.bandLabels.length
                            delegate: EqBandCell {
                                view: eqPanel.view
                                Layout.fillWidth: true
                                Layout.preferredWidth: 0
                                Layout.preferredHeight: 34
                                Layout.minimumHeight: 34
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.minimumHeight: implicitHeight
                        implicitHeight: 1
                        color: ColorUtils.transparentize(view.blendedColors.colSubtext, 0.85)
                    }

                    // Which EasyEffects preset the equalizer curve gets merged
                    // into - i.e. whichever one holds the rest of your chain
                    // (compressor, limiter, deesser, etc). This used to be a
                    // hardcoded guess ("output") with no way to change it; now
                    // you can pick one of your existing presets or type a
                    // different name.
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumHeight: implicitHeight
                        spacing: view.itemSpacing

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: view.itemSpacing

                            StyledText {
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.bold: true
                                color: view.blendedColors.colSubtext
                                text: Translation.tr("EasyEffects preset")
                            }
                            StyledText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: view.blendedColors.colOnLayer1
                                text: view.activePreset
                            }
                            // Opens the dialog only - no longer toggles it shut
                            // too. The name field's own "check" chip below already
                            // closes the dialog when tapped (it's prefilled with
                            // the current preset, so tapping it unchanged is a
                            // no-op reselect that closes cleanly), and Escape on
                            // that field closes it too - so a dedicated X here was
                            // redundant with those, on top of visually colliding
                            // with the trash toggle's own icon once that existed.
                            EqPillChip {
                                view: eqPanel.view
                                implicitWidth: 26
                                implicitHeight: 26
                                chipToggled: view.showActivePresetDialog
                                downAction: () => view.showActivePresetDialog = true
                                contentItem: MaterialSymbol {
                                    iconSize: Appearance.font.pixelSize.normal
                                    fill: 0
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "edit"
                                    color: view.showActivePresetDialog ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                                }
                            }
                            // Tap-to-delete toggle for the existing-presets list
                            // below - kept on this same header row (rather than a
                            // row of its own) so opening it doesn't cost an extra
                            // line of otherwise-empty space. Only makes sense once
                            // the dialog is open and there's actually something to
                            // delete. Stays as the trash icon in both states (just
                            // filled once active, plus the chip's own highlight)
                            // rather than swapping to "check" once active, since
                            // the name field's own apply chip below already uses
                            // "check" - two check icons on screen read as
                            // duplicates of each other.
                            EqPillChip {
                                view: eqPanel.view
                                implicitWidth: 26
                                implicitHeight: 26
                                visible: view.showActivePresetDialog && view.availablePresets.length > 0
                                chipToggled: view.activePresetEditMode
                                downAction: () => view.activePresetEditMode = !view.activePresetEditMode
                                contentItem: MaterialSymbol {
                                    iconSize: Appearance.font.pixelSize.normal
                                    fill: view.activePresetEditMode ? 1 : 0
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "delete"
                                    color: view.activePresetEditMode ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                                }
                            }
                        }

                        // Inline "type a preset name" row, toggled by the
                        // pencil above - same pattern as the custom-preset
                        // save row below.
                        RowLayout {
                            Layout.fillWidth: true
                            visible: view.showActivePresetDialog
                            spacing: 6

                            opacity: view.showActivePresetDialog ? 1 : 0
                            scale: view.showActivePresetDialog ? 1 : 0.94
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
                                border.width: activePresetField.activeFocus ? 1 : 0
                                border.color: view.blendedColors.colPrimary

                                TextInput {
                                    id: activePresetField
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: view.blendedColors.colOnLayer1
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    clip: true
                                    onAccepted: view.setActivePreset(text)
                                    Keys.onEscapePressed: { view.showActivePresetDialog = false }
                                }
                            }
                            EqPillChip {
                                view: eqPanel.view
                                implicitWidth: 32
                                implicitHeight: 32
                                chipToggled: true
                                downAction: () => view.setActivePreset(activePresetField.text)
                                contentItem: MaterialSymbol {
                                    iconSize: Appearance.font.pixelSize.normal
                                    fill: 1
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "check"
                                    color: view.blendedColors.colOnPrimary
                                }
                            }
                        }

                        // Shown when the typed/tapped name doesn't match any
                        // existing preset - creating one force-switches
                        // EasyEffects to it, which replaces whatever's
                        // currently live (discarding unsaved changes to other
                        // effects), so this needs an explicit yes rather than
                        // happening the moment you finish typing.
                        Rectangle {
                            Layout.fillWidth: true
                            visible: view.pendingNewPresetName.length > 0
                            Layout.minimumHeight: implicitHeight
                            radius: Appearance.rounding.normal
                            color: ColorUtils.transparentize(view.blendedColors.colPrimary, 0.85)
                            implicitHeight: confirmColumn.implicitHeight + 16

                            opacity: view.pendingNewPresetName.length > 0 ? 1 : 0
                            scale: view.pendingNewPresetName.length > 0 ? 1 : 0.94
                            transformOrigin: Item.Top
                            Behavior on opacity {
                                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                            }
                            Behavior on scale {
                                NumberAnimation { duration: 200; easing.type: Easing.OutBack }
                            }

                            ColumnLayout {
                                id: confirmColumn
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    MaterialSymbol {
                                        Layout.alignment: Qt.AlignTop
                                        iconSize: Appearance.font.pixelSize.normal
                                        fill: 0
                                        text: "info"
                                        color: view.blendedColors.colPrimary
                                    }
                                    StyledText {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        color: view.blendedColors.colOnLayer1
                                        text: Translation.tr("\"%1\" doesn't exist in EasyEffects yet. Creating it will replace whatever's currently live with a fresh preset containing just this equalizer - any unsaved changes to your other effects will be lost.").arg(view.pendingNewPresetName)
                                    }
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignRight
                                    spacing: 6

                                    EqPillChip {
                                        view: eqPanel.view
                                        implicitWidth: 90
                                        implicitHeight: 30
                                        downAction: () => view.pendingNewPresetName = ""
                                        contentItem: StyledText {
                                            horizontalAlignment: Text.AlignHCenter
                                            font.pixelSize: Appearance.font.pixelSize.smaller
                                            text: Translation.tr("Cancel")
                                            color: view.blendedColors.colOnLayer1
                                        }
                                    }
                                    EqPillChip {
                                        view: eqPanel.view
                                        implicitWidth: 90
                                        implicitHeight: 30
                                        chipToggled: true
                                        downAction: () => view.createActivePreset(view.pendingNewPresetName)
                                        contentItem: StyledText {
                                            horizontalAlignment: Text.AlignHCenter
                                            font.pixelSize: Appearance.font.pixelSize.smaller
                                            text: Translation.tr("Create")
                                            color: view.blendedColors.colOnPrimary
                                        }
                                    }
                                }
                            }
                        }

                        // Shown after tapping a preset chip in delete mode -
                        // this removes a real EasyEffects preset file, which
                        // (unlike a custom EQ-curve entry) may hold hand-tuned
                        // effects with no backup anywhere else, so it gets an
                        // explicit confirm instead of deleting on first tap.
                        Rectangle {
                            Layout.fillWidth: true
                            visible: view.pendingDeletePresetName.length > 0
                            Layout.minimumHeight: implicitHeight
                            radius: Appearance.rounding.normal
                            color: ColorUtils.transparentize(view.blendedColors.colPrimary, 0.85)
                            implicitHeight: deleteConfirmColumn.implicitHeight + 16

                            opacity: view.pendingDeletePresetName.length > 0 ? 1 : 0
                            scale: view.pendingDeletePresetName.length > 0 ? 1 : 0.94
                            transformOrigin: Item.Top
                            Behavior on opacity {
                                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                            }
                            Behavior on scale {
                                NumberAnimation { duration: 200; easing.type: Easing.OutBack }
                            }

                            ColumnLayout {
                                id: deleteConfirmColumn
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    MaterialSymbol {
                                        Layout.alignment: Qt.AlignTop
                                        iconSize: Appearance.font.pixelSize.normal
                                        fill: 0
                                        text: "warning"
                                        color: view.blendedColors.colPrimary
                                    }
                                    StyledText {
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        color: view.blendedColors.colOnLayer1
                                        text: Translation.tr("Delete the EasyEffects preset \"%1\"? This removes its file from disk, including any other effects (compressor, limiter, etc) saved in it - not just the equalizer. This can't be undone.").arg(view.pendingDeletePresetName)
                                    }
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignRight
                                    spacing: 6

                                    EqPillChip {
                                        view: eqPanel.view
                                        implicitWidth: 90
                                        implicitHeight: 30
                                        downAction: () => view.pendingDeletePresetName = ""
                                        contentItem: StyledText {
                                            horizontalAlignment: Text.AlignHCenter
                                            font.pixelSize: Appearance.font.pixelSize.smaller
                                            text: Translation.tr("Cancel")
                                            color: view.blendedColors.colOnLayer1
                                        }
                                    }
                                    EqPillChip {
                                        view: eqPanel.view
                                        implicitWidth: 90
                                        implicitHeight: 30
                                        chipToggled: true
                                        downAction: () => view.deleteEasyEffectsPreset(view.pendingDeletePresetName)
                                        contentItem: StyledText {
                                            horizontalAlignment: Text.AlignHCenter
                                            font.pixelSize: Appearance.font.pixelSize.smaller
                                            text: Translation.tr("Delete")
                                            color: view.blendedColors.colOnPrimary
                                        }
                                    }
                                }
                            }
                        }

                        // Existing EasyEffects presets to pick from instead of
                        // typing blind - whichever one actually holds your
                        // other effects. Wraps rather than a fixed 2-column
                        // grid since preset names vary a lot more in length
                        // than the built-in EQ curve names do. The tap-to-delete
                        // toggle for this list lives up in the header row above
                        // (next to the edit pencil) rather than its own row here.
                        Flow {
                            Layout.fillWidth: true
                            visible: view.showActivePresetDialog && view.availablePresets.length > 0
                            spacing: 6

                            Repeater {
                                model: view.availablePresets

                                delegate: EqPillChip {
                                    view: eqPanel.view
                                    id: presetPickChip
                                    required property string modelData
                                    // Can't delete whatever's currently active - see
                                    // deleteEasyEffectsPreset()/the backend's own
                                    // refusal for why. Dimmed rather than hidden in
                                    // edit mode so it's clear this one's excluded on
                                    // purpose, not missing.
                                    readonly property bool isActive: view.activePreset === presetPickChip.modelData
                                    implicitHeight: 28
                                    implicitWidth: pickRow.implicitWidth + 20
                                    chipToggled: presetPickChip.isActive
                                    opacity: view.activePresetEditMode && presetPickChip.isActive ? 0.45 : 1
                                    downAction: () => {
                                        if (view.activePresetEditMode) {
                                            if (!presetPickChip.isActive)
                                                view.requestDeleteEasyEffectsPreset(presetPickChip.modelData)
                                        } else {
                                            view.setActivePreset(presetPickChip.modelData)
                                        }
                                    }
                                    contentItem: RowLayout {
                                        id: pickRow
                                        spacing: 4
                                        MaterialSymbol {
                                            visible: view.activePresetEditMode
                                            iconSize: Appearance.font.pixelSize.normal
                                            fill: 0
                                            text: "delete"
                                            color: presetPickChip.chipToggled ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                                        }
                                        StyledText {
                                            horizontalAlignment: Text.AlignHCenter
                                            font.pixelSize: Appearance.font.pixelSize.smaller
                                            text: presetPickChip.modelData
                                            color: presetPickChip.chipToggled ? view.blendedColors.colOnPrimary : view.blendedColors.colOnLayer1
                                        }
                                    }
                                }
                            }
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: view.showActivePresetDialog && view.availablePresets.length === 0
                            wrapMode: Text.WordWrap
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: view.blendedColors.colSubtext
                            text: Translation.tr("No saved EasyEffects presets found yet - type a name above and choose Create to start a fresh one, or save one from EasyEffects' own Presets tab first.")
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.minimumHeight: implicitHeight
                        implicitHeight: 1
                        color: ColorUtils.transparentize(view.blendedColors.colSubtext, 0.85)
                    }

                    // Preamp / output gain - one master control under the ten
                    // individual bands rather than an 11th band. Compensates
                    // for headroom lost when several bands are boosted,
                    // instead of the mix just clipping. Maps to the
                    // equalizer block's own output-gain, independent of
                    // whichever curve/preset is active.
                    RowLayout {
                        id: preampRow
                        Layout.fillWidth: true
                        Layout.minimumHeight: implicitHeight
                        spacing: 8

                        StyledText {
                            Layout.preferredWidth: 26
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            font.features: { "tnum": 1 }
                            color: view.blendedColors.colSubtext
                            text: Translation.tr("Pre")
                        }

                        StyledSlider {
                            id: preampSlider
                            Layout.fillWidth: true
                            configuration: StyledSlider.Configuration.M
                            from: -view.preampRange
                            to: view.preampRange
                            value: view.preamp
                            highlightColor: view.blendedColors.colPrimary
                            trackColor: ColorUtils.transparentize(view.blendedColors.colPrimary, 0.85)
                            handleColor: view.blendedColors.colPrimary
                            // Same fix as the band sliders - default
                            // stop-indicator value 1 has no meaning on
                            // this -preampRange..+preampRange scale.
                            stopIndicatorValues: [0]
                            dotColor: view.blendedColors.colOnLayer1
                            dotColorHighlighted: view.blendedColors.colOnPrimary
                            usePercentTooltip: false
                            tooltipContent: `${Math.round(value) > 0 ? "+" : ""}${Math.round(value)} dB`
                            onMoved: view.setPreamp(value)

                            Behavior on value {
                                enabled: !preampSlider.pressed
                                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                            }
                        }

                        StyledText {
                            Layout.preferredWidth: 28
                            horizontalAlignment: Text.AlignRight
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            font.features: { "tnum": 1 }
                            color: view.blendedColors.colPrimary
                            text: `${Math.round(view.preamp) > 0 ? "+" : ""}${Math.round(view.preamp)}`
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
                id: eqScrollDragArea
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 16
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor

                readonly property real trackHeight: eqFlick.height
                readonly property real thumbHeight: eqFlick.visibleArea.heightRatio * eqScrollDragArea.trackHeight
                readonly property real maxThumbY: Math.max(0, eqScrollDragArea.trackHeight - eqScrollDragArea.thumbHeight)
                readonly property real maxContentY: Math.max(0, eqFlick.contentHeight - eqFlick.height)

                // Centers the thumb under the pointer and maps
                // that back to eqFlick.contentY, the same way
                // any custom scrollbar thumb drag works - lets
                // both an initial press and a drag jump/scrub
                // the list, not just nudge it.
                function scrollToPointerY(pointerY) {
                    if (eqScrollDragArea.maxThumbY <= 0) return
                    const thumbTop = Math.max(0, Math.min(pointerY - eqScrollDragArea.thumbHeight / 2, eqScrollDragArea.maxThumbY))
                    eqFlick.contentY = (thumbTop / eqScrollDragArea.maxThumbY) * eqScrollDragArea.maxContentY
                }

                onPressed: (mouse) => eqScrollDragArea.scrollToPointerY(mouse.y)
                onPositionChanged: (mouse) => {
                    if (eqScrollDragArea.pressed) eqScrollDragArea.scrollToPointerY(mouse.y)
                }
            }

            // Thin translucent scroll indicator for this panel's
            // own scrolling area, living in the gutter eqFlick
            // reserves above (anchors.rightMargin: 10) so it
            // never sits on top of the content itself. Pushed
            // close to the panel's true right edge.
            //
            // Shown while actually scrolling, hovering nearby, or
            // dragging the thumb - and once none of those still
            // hold, kept visible for a short grace period instead
            // of vanishing instantly (eqScrollHideTimer below),
            // so briefly drifting off the thin 3px bar mid-drag,
            // or just glancing away, doesn't yank it out of view.
            Rectangle {
                id: eqScrollIndicator
                visible: eqFlick.contentHeight > eqFlick.height
                anchors.right: parent.right
                anchors.rightMargin: 1
                y: eqFlick.visibleArea.yPosition * eqFlick.height
                width: 3
                radius: 1.5
                height: eqFlick.visibleArea.heightRatio * eqFlick.height
                color: ColorUtils.transparentize(view.blendedColors.colSubtext, eqScrollDragArea.pressed ? 0.35 : 0.6)
                opacity: eqScrollIndicator.revealed ? 1 : 0

                property bool revealed: false
                readonly property bool wantsReveal: eqFlick.moving || eqFlick.flicking || eqScrollDragArea.containsMouse || eqScrollDragArea.pressed

                onWantsRevealChanged: {
                    if (eqScrollIndicator.wantsReveal) {
                        // Something is actively asking for the
                        // thumb right now - show it immediately
                        // and cancel any pending hide.
                        eqScrollHideTimer.stop()
                        eqScrollIndicator.revealed = true
                    } else {
                        // Nothing wants it any more, but don't
                        // hide right away - give it a grace
                        // period first (see the Timer below).
                        eqScrollHideTimer.restart()
                    }
                }

                Behavior on opacity {
                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                }
            }

            // Delay before eqScrollIndicator actually fades
            // out once nothing still wants it shown - restarted
            // every time wantsReveal drops back to false above,
            // and stopped/cancelled the moment it's true again.
            Timer {
                id: eqScrollHideTimer
                interval: 900
                onTriggered: eqScrollIndicator.revealed = false
            }
        }
    }
}
