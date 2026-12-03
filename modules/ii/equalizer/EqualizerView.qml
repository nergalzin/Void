pragma ComponentBehavior: Bound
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

// A 10-band live equalizer. Talks to EasyEffects through scripts/eq/equalizer.sh
// (all of that plumbing - refresh/setBand/saveChanges/applyPreset/eqGetProc -
// is unchanged from before, only the UI built on top of it is new).
//
// The layout is split the way a lot of Material 3 Expressive surfaces are:
// a ratio-sized rail on the left carrying the "who/what" (now playing +
// presets, ~34% of the body width), and an open area on the right - roughly
// two thirds of the popup - that is the actual instrument: 10 horizontal
// StyledSliders in a 2-column stack. Both sides sit in matched Panel
// containers (see the Panel component below) so they read as one
// consistent pair of cards rather than a bordered rail beside bare content.
//
// Each band is a real StyledSlider (the same slider component the seek bar
// below uses, and the one the old vertical version rotated -90deg to stand
// upright) - kept flat/horizontal here instead, since that's the layout
// that's staying. Frequency label on the left, live dB readout on the
// right, native slider fill/handle/tooltip in between. Color is put to
// work too: each slider's hue drifts from the tinted primary (bass) to the
// tinted secondary (treble) so the whole cluster reads as one continuous
// gradient instead of ten identical bars.
Item {
    id: root

    // Passed in by EqualizerPopup.qml - a scheme tinted off the currently
    // playing track's art (or plain Appearance.colors as a standalone fallback).
    property QtObject blendedColors: Appearance.colors
    // Optional - only present when something is actually playing. Everything
    // below reads through "?." so a null player just hides the transport row.
    property MprisPlayer player: null
    property string displayedArtFilePath: ""
    signal closeRequested()

    // b1..b10 gains in dB, mirrors eq_state.json written by equalizer.sh
    property var bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property string presetName: "Flat"
    // Which named custom preset (if any) the CURRENT editing session
    // started from - separate from presetName, which flips to generic
    // "Custom" the instant you touch a slider (see setBand()). Lets the
    // Save rail offer a one-tap "Update '<name>'" that writes back into
    // that same custom-preset entry, instead of only ever being able to
    // commit into whichever EasyEffects preset happens to be active. Set
    // in applyCustomPreset(), cleared in applyPreset() (switching to a
    // built-in curve), and naturally resets to "" on next popup open
    // either way since this whole Item gets recreated then.
    property string editingCustomPresetName: ""
    property bool pending: false
    readonly property var bandLabels: ["32", "63", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    readonly property real bandRange: 12 // -12dB .. +12dB, matches equalizer.sh clamp expectations
    // Master gain on top of the 10 bands (maps to the equalizer block's
    // own output-gain) - independent of preset/curve, so it survives
    // switching presets rather than resetting with them.
    property real preamp: 0
    readonly property real preampRange: 12

    // Dims the blurred album-art background behind the popup (see the
    // scrim Rectangle in EqualizerPopup.qml) - bright/high-contrast covers
    // can otherwise flash-bang the user when the popup opens. Persisted to
    // eq_state.json via set_dim, same as preamp, but never sets
    // root.pending - it's a UI/background setting, not something
    // EasyEffects needs to apply.
    property real dimAmount: 0.3
    readonly property real dimAmountMax: 0.85
    // Collapsed to just the icon until tapped, so it doesn't permanently
    // eat header space for a control most sessions won't touch.
    property bool dimExpanded: false

    // Three-tier spacing system shared across the whole popup, so every
    // panel reads as one consistent layout instead of each picking its own
    // one-off numbers. itemSpacing is the tight gap between repeated
    // same-kind controls (slider rows, preset chips); sectionSpacing is the
    // looser gap between distinct groups within a panel (Now Playing vs
    // Presets vs Custom, or the band grid vs the preamp row); pageSpacing
    // (below) is looser still, for the gaps between top-level regions.
    readonly property int itemSpacing: 6
    readonly property int sectionSpacing: 10
    // Loosest tier of the spacing system - between top-level regions
    // (header, hint banners, the panel row) rather than between groups
    // within a single panel. Named so the header/body rhythm and the
    // in-panel rhythm can be tuned independently instead of sharing one
    // magic number.
    readonly property int pageSpacing: 16

    // Shared container system for every major panel (the rail, the band
    // cluster) - same radius, same padding, same surface tint - so the
    // popup reads as one consistent set of cards instead of each side
    // picking its own numbers. Anything wrapped in the Panel component
    // below automatically follows this.
    readonly property int panelRadius: Appearance.rounding.normal
    readonly property int panelPadding: 16
    readonly property color panelColor: ColorUtils.transparentize(root.blendedColors.colLayer1, 0.55)
    readonly property color panelBorderColor: ColorUtils.transparentize(root.blendedColors.colSubtext, 0.88)

    // Mirrors equalizer.sh's save_preset() calls exactly, so tapping a
    // preset chip moves the blobs immediately instead of waiting on a
    // shell round-trip to read the state file back.
    readonly property var presetValues: ({
        "Flat":    [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        "Bass":    [5, 7, 5, 2, 1, 0, 0, 0, 1, 2],
        "Treble":  [-2, -1, 0, 1, 2, 3, 4, 5, 6, 6],
        "Vocal":   [-2, -1, 1, 3, 5, 5, 4, 2, 1, 0],
        "Pop":     [2, 4, 2, 0, 1, 2, 4, 2, 1, 2],
        "Rock":    [5, 4, 2, -1, -2, -1, 2, 4, 5, 6],
        "Jazz":    [3, 3, 1, 1, 1, 1, 2, 1, 2, 3],
        "Classic": [0, 1, 2, 2, 2, 2, 1, 2, 3, 4]
    })
    readonly property var presetIcons: ({
        "Flat": "horizontal_rule", "Bass": "graphic_eq", "Treble": "trending_up",
        "Vocal": "mic", "Pop": "star", "Rock": "bolt", "Jazz": "piano", "Classic": "music_note"
    })

    // Auto EQ (genre-follow) now lives in EqualizerAutoService so it keeps
    // running whether or not this view/popup is open - see that file for
    // why. root.autoEnabled below just mirrors the service's state for
    // display; toggleAuto()/maybeLookupGenre() below delegate to it too.
    readonly property bool autoEnabled: EqualizerAutoService.autoEnabled

    // Mirrors equalizer.sh's custom preset store (get_custom/save_custom/
    // delete_custom) - already implemented backend-side, just not exposed
    // in the UI before.
    property string lastfmKey: ""
    property bool showLastfmKeyDialog: false
    property bool lastfmKeyRevealed: false
    // Set when equalizer.sh refused to touch a preset that's never been
    // explicitly saved in EasyEffects (see get_needs_save) - applying an
    // EQ change in that state would otherwise silently wipe any live,
    // unsaved effects (Crystalizer, compressor, etc.) you have running.
    property bool needsManualSave: false
    // name -> [b1..b10], kept in sync with custom_presets.json
    property var customPresets: ({})
    property bool showSaveDialog: false
    // Set right when the "+" reveals the save row, and cleared once
    // railFlick.contentHeight actually changes as a result (handled where
    // contentHeight is bound, below - see the comment there for why this
    // can't just be a Qt.callLater() guess).
    property bool pendingSaveRowScroll: false
    onShowSaveDialogChanged: {
        if (root.showSaveDialog) {
            newPresetNameField.text = ""
            newPresetNameField.forceActiveFocus()
            // Tapping "+" can happen while scrolled up toward Now Playing/
            // EasyEffects preset, which would otherwise leave the newly
            // revealed name field below the fold. Jump railFlick down to
            // the Custom section instead of expecting a manual scroll.
            // Just arm the flag here - the actual scroll happens in
            // railFlick's onContentHeightChanged once the save row's
            // reveal has actually resized railColumn (see there for why a
            // Qt.callLater guess here is the wrong tool: if there's
            // already overflow from existing custom presets,
            // contentHeight is already bigger than height *before* the
            // row appears, so an immediate check here would scroll to the
            // stale bottom and clear the flag before the real resize from
            // the new row ever happens).
            root.pendingSaveRowScroll = true
        } else {
            newPresetNameField.focus = false
            root.pendingSaveRowScroll = false
        }
    }
    // Toggles preset chips between "tap to apply" and "tap to delete".
    property bool customEditMode: false

    // Which EasyEffects preset (i.e. effect chain - compressor, limiter,
    // deesser, etc) the equalizer curve gets merged into. Was previously
    // hardcoded to a guess ("output") with no way to change it from here -
    // see equalizer.sh's ACTIVE_PRESET_FILE comment for why that guess is
    // very likely wrong for any given user.
    property string activePreset: "output"
    property var availablePresets: []
    property bool showActivePresetDialog: false
    // Set instead of switching immediately when the typed/tapped name
    // isn't one of availablePresets - creating a brand-new preset force-
    // switches EasyEffects, discarding whatever's currently live and
    // unsaved, so that needs an explicit confirm rather than happening
    // the moment you finish typing.
    property string pendingNewPresetName: ""
    // Toggles the existing-presets list below between "tap to switch" and
    // "tap to delete" - same pattern as customEditMode above, just scoped
    // to real EasyEffects preset files instead of this script's own
    // custom-preset store.
    property bool activePresetEditMode: false
    // Set instead of deleting immediately when a chip is tapped in edit
    // mode - unlike the custom-preset rail (a curve you typed numbers
    // into, trivial to redo), this deletes a real EasyEffects preset file
    // that may hold hand-tuned effects with no equalizer.sh backup, so it
    // gets the same explicit-confirm treatment as pendingNewPresetName
    // above rather than deleting on the first tap.
    property string pendingDeletePresetName: ""
    onShowActivePresetDialogChanged: {
        if (root.showActivePresetDialog) {
            activePresetField.text = root.activePreset
            activePresetField.forceActiveFocus()
            root.refreshAvailablePresets()
        } else {
            activePresetField.focus = false
            root.pendingNewPresetName = ""
            root.activePresetEditMode = false
            root.pendingDeletePresetName = ""
        }
    }

    // Low bands lean tinted-primary, high bands lean tinted-secondary - a
    // cheap continuous gradient across the cluster instead of one flat color.
    function bandAccentColor(index) {
        const t = root.bandLabels.length > 1 ? index / (root.bandLabels.length - 1) : 0
        return ColorUtils.mix(root.blendedColors.colPrimary, root.blendedColors.colSecondary, t)
    }

    function refresh() {
        eqGetProc.running = false
        eqGetProc.running = true
    }

    function setBand(index, value) {
        root.bands[index] = value
        root.bandsChanged()
        root.presetName = "Custom"
        // Keep EqualizerAutoService's mirror of the active preset in sync -
        // otherwise a later genre lookup that resolves back to whatever
        // preset was active before this edit sees no change and skips
        // re-applying it, even though the real active preset is now Custom.
        EqualizerAutoService.currentPresetName = "Custom"
        root.pending = true
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "set_band", String(index + 1), String(Math.round(value))])
        liveApplyTimer.restart()
    }

    // Doesn't touch presetName - preamp is a master gain layered on top
    // of whichever curve is active, not part of the curve's identity, so
    // adjusting it shouldn't make the preset display flip to "Custom".
    function setPreamp(value) {
        root.preamp = value
        root.pending = true
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "set_preamp", String(Math.round(value))])
        liveApplyTimer.restart()
    }

    // Unlike setPreamp/setBand, doesn't touch root.pending - dim is a
    // display-only setting with nothing for EasyEffects to apply, so
    // there's no "Apply" prompt to trigger here.
    function setDim(value) {
        root.dimAmount = value
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "set_dim", String(value)])
    }

    // The real commit - writes into the actual active preset's own file
    // and clears the unsaved indicator. Only ever called by the user
    // explicitly hitting Save now (see the pill below) - dragging a
    // slider no longer reaches this function at all.
    function saveChanges() {
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "save"])
        root.pending = false
        needsSaveRecheckTimer.restart()
    }

    // Debounced live-audio preview while dragging - merges the current
    // slider state into a scratch preset and reloads THAT, so you hear
    // the change immediately without touching the real active preset's
    // file. root.pending deliberately stays true after this: it's audible
    // now, but still unsaved, and the Save pill should keep reflecting that
    // until you actually hit it.
    function previewChanges() {
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "preview"])
    }

    // Fires shortly after band/preamp sliders go quiet, so you hear the
    // result without needing to hit Save yourself. Restarted (not just
    // started) on every onMoved, so continuous dragging doesn't spam
    // reloads - it only actually previews once you settle on a value.
    // Deliberately not fired on every single onMoved tick: apply_eq()
    // reloads the whole EasyEffects pipeline each time, which can pop/glitch
    // audio if done many times a second while actively dragging.
    // Pass-through handles to fields that now live in the section files
    readonly property Item newPresetNameField: rail.presetNameField
    readonly property Item activePresetField: bandsPanel.presetField

    Timer {
        id: liveApplyTimer
        interval: 120
        repeat: false
        onTriggered: root.previewChanges()
    }

    function applyPreset(name) {
        // Update the blobs instantly from the known preset values...
        const vals = root.presetValues[name]
        if (vals) root.bands = vals.slice()
        root.presetName = name
        // A built-in curve, not a named custom preset - nothing for the
        // "Update" shortcut to write back into.
        root.editingCustomPresetName = ""
        // See setBand() above - keeps Auto's stale-preset check honest.
        EqualizerAutoService.currentPresetName = name
        root.pending = false
        // ...while the backend writes + loads the matching EasyEffects preset.
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "preset", name])
        needsSaveRecheckTimer.restart()
    }

    function refreshNeedsSave() {
        eqGetNeedsSaveProc.running = false
        eqGetNeedsSaveProc.running = true
    }

    function refreshLastfmKey() {
        eqGetLastfmKeyProc.running = false
        eqGetLastfmKeyProc.running = true
    }

    function saveLastfmKey(key) {
        const trimmed = key.trim()
        root.lastfmKey = trimmed
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "set_lastfm_key", trimmed])
        root.showLastfmKeyDialog = false
        // A key just got set (or cleared) - re-run the current song's
        // lookup instead of waiting for the next track change.
        EqualizerAutoService.lastLookupKey = ""
        EqualizerAutoService.maybeLookupGenre()
    }

    function toggleAuto() {
        const goingOn = !EqualizerAutoService.autoEnabled
        EqualizerAutoService.toggleAuto()
        // Auto can't do anything without a key to look genres up with -
        // open the paste field right away instead of letting it silently
        // no-op every track change.
        if (goingOn && root.lastfmKey.length === 0) root.showLastfmKeyDialog = true
    }

    function refreshCustomPresets() {
        eqGetCustomProc.running = false
        eqGetCustomProc.running = true
    }

    // Same instant-update-then-backend-catches-up pattern as applyPreset(),
    // just routed at "preset" NAME, which equalizer.sh falls through to
    // apply_custom_preset() for anything that isn't one of the 8 built-ins.
    function applyCustomPreset(name) {
        const vals = root.customPresets[name]
        if (vals) root.bands = vals.slice()
        root.presetName = name
        // This IS a named custom preset - remember it so the Save rail can
        // offer "Update '<name>'" if you go on to edit it.
        root.editingCustomPresetName = name
        // See setBand() above - keeps Auto's stale-preset check honest.
        EqualizerAutoService.currentPresetName = name
        root.pending = false
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "preset", name])
        needsSaveRecheckTimer.restart()
    }

    function saveCustomPreset(name) {
        const trimmed = name.trim()
        if (!trimmed) return
        const args = ["bash", Directories.eqScriptPath, Directories.eqStateDir, "save_custom", trimmed]
        for (const v of root.bands) args.push(String(Math.round(v)))
        Quickshell.execDetached(args)
        const updated = Object.assign({}, root.customPresets)
        updated[trimmed] = root.bands.slice()
        root.customPresets = updated
        root.presetName = trimmed
        // Whether this came from the "Update '<name>'" shortcut or typing
        // a fresh name into "save as", that name is now what you're
        // editing - and save_custom already committed everything (state
        // file + the real active EasyEffects preset) via apply_eq on the
        // backend side, so there's nothing left unsaved.
        root.editingCustomPresetName = trimmed
        root.pending = false
        // See setBand() above - keeps Auto's stale-preset check honest.
        EqualizerAutoService.currentPresetName = trimmed
        root.showSaveDialog = false
        needsSaveRecheckTimer.restart()
    }

    function deleteCustomPreset(name) {
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "delete_custom", name])
        const updated = Object.assign({}, root.customPresets)
        delete updated[name]
        root.customPresets = updated
        if (root.presetName === name) {
            root.presetName = "Custom"
            root.editingCustomPresetName = ""
            // See setBand() above - keeps Auto's stale-preset check honest.
            EqualizerAutoService.currentPresetName = "Custom"
        }
    }

    function refreshActivePreset() {
        eqGetActivePresetProc.running = false
        eqGetActivePresetProc.running = true
    }

    function refreshAvailablePresets() {
        eqListPresetsProc.running = false
        eqListPresetsProc.running = true
    }

    function setActivePreset(name) {
        const trimmed = name.trim()
        if (!trimmed) return
        if (root.availablePresets.indexOf(trimmed) === -1) {
            // Not a preset that exists yet - creating one force-switches
            // EasyEffects and would discard whatever's currently live and
            // unsaved, so confirm first instead of just doing it.
            root.pendingNewPresetName = trimmed
            return
        }
        root.activePreset = trimmed
        root.showActivePresetDialog = false
        root.pendingNewPresetName = ""
        // The backend re-runs apply_eq() itself as part of set_active_preset
        // (see equalizer.sh), which may find this preset was never manually
        // saved in EasyEffects either - recheck rather than assume it's fine.
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "set_active_preset", trimmed])
        needsSaveRecheckTimer.restart()
        root.refreshAvailablePresets()
    }

    function createActivePreset(name) {
        const trimmed = name.trim()
        if (!trimmed) return
        root.activePreset = trimmed
        root.showActivePresetDialog = false
        root.pendingNewPresetName = ""
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "create_preset", trimmed])
        needsSaveRecheckTimer.restart()
        root.refreshAvailablePresets()
    }

    // First tap on a chip in edit mode - arms the confirm banner below
    // instead of deleting right away. See pendingDeletePresetName above
    // for why this needs an explicit second step.
    function requestDeleteEasyEffectsPreset(name) {
        if (name === root.activePreset) return
        root.pendingDeletePresetName = name
    }

    // The actual delete, only ever reached via the confirm banner's own
    // "Delete" button. Distinct from deleteCustomPreset above, which only
    // ever touches this script's own saved-curve store, never a real
    // EasyEffects preset file on disk.
    function deleteEasyEffectsPreset(name) {
        if (name === root.activePreset) return
        Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "delete_preset", name])
        root.availablePresets = root.availablePresets.filter(p => p !== name)
        root.pendingDeletePresetName = ""
    }

    // A short one-shot delay before polling get_needs_save after any
    // action that runs apply_eq() on the backend (execDetached is
    // fire-and-forget, so there's no direct completion signal to hook -
    // this just gives the detached bash process a moment to finish its
    // file write before we ask about the result).
    Timer {
        id: needsSaveRecheckTimer
        interval: 350
        onTriggered: root.refreshNeedsSave()
    }

    // EqualizerAutoService runs in the background independent of this view,
    // so a genre-triggered preset switch can happen while the popup is
    // already open (or was open before the track changed). Without this,
    // the sliders/preset chip only ever reflected whatever was on disk at
    // Component.onCompleted - i.e. Auto looked like it "worked" only if you
    // closed and reopened the popup. Mirror the service's applied preset
    // straight into the view's own display, the same way applyPreset()
    // already does for a manual tap - all of Auto's targets (Rock, Classic,
    // Jazz, Bass, Vocal, Pop) are built-ins with known values, so no disk
    // read (and no race with the backend's own async write) is needed.
    Connections {
        target: EqualizerAutoService
        function onCurrentPresetNameChanged() {
            const name = EqualizerAutoService.currentPresetName
            const vals = root.presetValues[name]
            if (vals) {
                root.bands = vals.slice()
                root.presetName = name
                root.pending = false
                needsSaveRecheckTimer.restart()
            }
        }
    }

    Component.onCompleted: {
        root.refresh()
        root.refreshLastfmKey()
        root.refreshCustomPresets()
        root.refreshNeedsSave()
        root.refreshActivePreset()
        // Needed up front (not just when the picker's opened) so the
        // needsManualSave banner below can tell "you have presets, just
        // pick one" apart from "you don't have any yet, make one."
        root.refreshAvailablePresets()
    }

    // MPRIS doesn't push continuous position updates on its own - most
    // players only actually notify every few seconds. Forcing
    // positionChanged() on a fast cadence while playing re-evaluates the
    // seek slider's value binding often enough for it to crawl smoothly
    // instead of jumping every few seconds.
    Timer {
        running: root.player?.playbackState == MprisPlaybackState.Playing
        interval: Config.options.resources.updateInterval
        repeat: true
        onTriggered: root.player.positionChanged()
    }

    // Collapses the dim slider back to its icon whenever the popup closes -
    // whether via the header close button or the click-outside/Escape
    // dismiss path in EqualizerPopup.qml, which only ever flips
    // GlobalStates.equalizerOpen and never calls closeRequested. Watching
    // the shared state here is what catches that second path too.
    Connections {
        target: GlobalStates
        function onEqualizerOpenChanged() {
            if (!GlobalStates.equalizerOpen) {
                root.dimExpanded = false
                // Closing without an explicit Save should discard whatever's
                // been previewing, not commit it - that's the whole point of
                // splitting preview from Save (see setBand/setPreamp above).
                // Stop any debounce still waiting to fire (no point previewing
                // a value we're about to throw away) and tell the backend to
                // revert: pulls the sliders' next-open values back out of the
                // real saved preset and reloads that live, discarding the
                // scratch preview - see revert_preview() in equalizer.sh.
                if (root.pending) {
                    liveApplyTimer.stop()
                    Quickshell.execDetached(["bash", Directories.eqScriptPath, Directories.eqStateDir, "revert_preview"])
                }
            }
        }
    }

    Process {
        id: eqGetProc
        command: ["bash", Directories.eqScriptPath, Directories.eqStateDir, "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    root.bands = [
                    Number(data.b1), Number(data.b2), Number(data.b3), Number(data.b4), Number(data.b5),
                    Number(data.b6), Number(data.b7), Number(data.b8), Number(data.b9), Number(data.b10)
                    ]
                    root.presetName = data.preset ?? "Custom"
                    // Reopening the popup recreates this whole Item, so
                    // editingCustomPresetName always starts blank - if the
                    // preset that was active when you last closed happens
                    // to be one of your named custom presets, restore the
                    // tracking so "Update '<name>'" can show without you
                    // having to re-click it in the list first. customPresets
                    // may not have loaded yet (separate async request) -
                    // the matching check in eqGetCustomProc below covers
                    // that ordering too.
                    if (Object.prototype.hasOwnProperty.call(root.customPresets, root.presetName))
                        root.editingCustomPresetName = root.presetName
                    // Safety net alongside the explicit syncs in setBand()/
                    // applyPreset()/etc. - if anything else ever writes the
                    // state file, Auto's mirror still gets corrected here.
                    EqualizerAutoService.currentPresetName = root.presetName
                    root.pending = !!data.pending
                    root.preamp = Number(data.preamp) || 0
                    // Only pick up a value once it's actually a number - an
                    // absent/null .dim (e.g. an eq_state.json from before
                    // this feature existed) should keep whatever's already
                    // showing rather than snapping to a false "0" dim.
                    if (data.dim !== undefined && data.dim !== null && !isNaN(Number(data.dim)))
                        root.dimAmount = Number(data.dim)
                } catch (e) {
                    // Leave previous values if the state file isn't ready yet
                }
            }
        }
    }

    Process {
        id: eqGetLastfmKeyProc
        command: ["bash", Directories.eqScriptPath, Directories.eqStateDir, "get_lastfm_key"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.lastfmKey = text.trim()
            }
        }
    }

    Process {
        id: eqGetNeedsSaveProc
        command: ["bash", Directories.eqScriptPath, Directories.eqStateDir, "get_needs_save"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim()
                root.needsManualSave = (t === "true" || t === "1")
            }
        }
    }

    Process {
        id: eqGetCustomProc
        command: ["bash", Directories.eqScriptPath, Directories.eqStateDir, "get_custom"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    const parsed = {}
                    for (const name in data) {
                        const b = data[name]
                        parsed[name] = [b.b1, b.b2, b.b3, b.b4, b.b5, b.b6, b.b7, b.b8, b.b9, b.b10].map(Number)
                    }
                    root.customPresets = parsed
                    // See the matching comment in eqGetProc above - covers
                    // the case where this request finishes AFTER the state
                    // load already set presetName.
                    if (Object.prototype.hasOwnProperty.call(parsed, root.presetName))
                        root.editingCustomPresetName = root.presetName
                } catch (e) {
                    // Leave previous values if custom_presets.json isn't ready yet
                }
            }
        }
    }

    Process {
        id: eqGetActivePresetProc
        command: ["bash", Directories.eqScriptPath, Directories.eqStateDir, "get_active_preset"]
        stdout: StdioCollector {
            onStreamFinished: {
                const trimmed = text.trim()
                root.activePreset = trimmed.length > 0 ? trimmed : "output"
            }
        }
    }

    Process {
        id: eqListPresetsProc
        command: ["bash", Directories.eqScriptPath, Directories.eqStateDir, "list_presets"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.availablePresets = JSON.parse(text)
                } catch (e) {
                    root.availablePresets = []
                }
            }
        }
    }

    // Root layout for the whole popup. Fixed to the popup's own size (no
    // outer Flickable any more) - the header and hint banners take their
    // natural height, and the panel row below fills whatever's left. Each
    // panel then handles its own overflow internally (see Panel/railFlick
    // below) instead of the entire page growing and scrolling as one.
    ColumnLayout {
        id: mainColumn
        anchors.fill: parent
        anchors.margins: 22
        spacing: root.pageSpacing

        EqualizerHeader {
            id: header
            view: root
        }
        // Nudges toward setting a key whenever Auto is on but there's
        // nothing for genre_tags to look up with - stays visible (not just
        // a one-off toast) since the underlying problem persists until a
        // key is actually saved.
        Rectangle {
            Layout.fillWidth: false
            visible: root.autoEnabled && root.lastfmKey.length === 0
            implicitWidth: lastfmHintRow.implicitWidth + 16
            implicitHeight: lastfmHintRow.implicitHeight + 16
            radius: Appearance.rounding.normal
            color: ColorUtils.transparentize(root.blendedColors.colPrimary, 0.85)

            RowLayout {
                id: lastfmHintRow
                anchors.centerIn: parent
                spacing: 6

                MaterialSymbol {
                    Layout.alignment: Qt.AlignVCenter
                    iconSize: Appearance.font.pixelSize.normal
                    fill: 0
                    text: "info"
                    color: root.blendedColors.colPrimary
                }
                StyledText {
                    id: lastfmHintText
                    Layout.alignment: Qt.AlignVCenter
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: root.blendedColors.colOnLayer1
                    text: Translation.tr("Auto needs a Last.fm API key to look up genres. Get one free and paste it in the key field above.")
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.showLastfmKeyDialog = true
            }
        }
        // Inline "paste your Last.fm API key" row, toggled by the key chip
        // above. Pre-filled with whatever's already saved so it doubles as
        // an editor, not just a first-time setup field. Never shipped with
        // a real key baked in - each user drops their own free key
        // (https://www.last.fm/api/account/create) in here once.
        RowLayout {
            Layout.fillWidth: true
            visible: root.showLastfmKeyDialog
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 32
                radius: Appearance.rounding.normal
                color: ColorUtils.transparentize(root.blendedColors.colLayer1, 0.35)
                border.width: lastfmKeyField.activeFocus ? 1 : 0
                border.color: root.blendedColors.colPrimary

                TextInput {
                    id: lastfmKeyField
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 34
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.blendedColors.colOnLayer1
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    clip: true
                    echoMode: root.lastfmKeyRevealed ? TextInput.Normal : TextInput.Password
                    text: root.lastfmKey
                    onAccepted: root.saveLastfmKey(text)
                    Keys.onEscapePressed: { root.showLastfmKeyDialog = false }

                    StyledText {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: lastfmKeyField.text.length === 0
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: root.blendedColors.colSubtext
                        text: Translation.tr("Paste Last.fm API key\u2026")
                    }
                }

                MaterialSymbol {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    iconSize: Appearance.font.pixelSize.normal
                    fill: root.lastfmKeyRevealed ? 1 : 0
                    text: root.lastfmKeyRevealed ? "visibility_off" : "visibility"
                    color: root.blendedColors.colSubtext

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.lastfmKeyRevealed = !root.lastfmKeyRevealed
                    }
                }
            }
            EqPillChip {
                view: root
                implicitWidth: 32
                implicitHeight: 32
                chipToggled: true
                downAction: () => root.saveLastfmKey(lastfmKeyField.text)
                contentItem: MaterialSymbol {
                    iconSize: Appearance.font.pixelSize.normal
                    fill: 1
                    horizontalAlignment: Text.AlignHCenter
                    text: "check"
                    color: root.blendedColors.colOnPrimary
                }
            }
            EqPillChip {
                view: root
                implicitWidth: 32
                implicitHeight: 32
                visible: root.lastfmKey.length > 0
                downAction: () => { lastfmKeyField.text = ""; root.saveLastfmKey("") }
                contentItem: MaterialSymbol {
                    iconSize: Appearance.font.pixelSize.normal
                    fill: 0
                    horizontalAlignment: Text.AlignHCenter
                    text: "delete"
                    color: root.blendedColors.colOnLayer1
                }
            }
        }
        // Body - a rail (now playing + presets) beside the open band
        // cluster, both built from the same Panel container so they read
        // as one consistent pair of cards. The rail is sized as a ratio of
        // the body's width rather than a fixed pixel count, so it keeps to
        // roughly a third of the popup and leaves the remaining ~65-70%
        // for the band sliders; both panels then share bodyRow's full
        // height via Layout.fillHeight, so neither one grows or shrinks
        // on its own as content changes.
        RowLayout {
            id: bodyRow
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.sectionSpacing

            EqualizerRail {
                id: rail
                view: root
            }

            EqualizerBandsPanel {
                id: bandsPanel
                view: root
            }
        }
    }
}

