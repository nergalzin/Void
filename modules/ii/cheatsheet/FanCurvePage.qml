pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

/**
 * "Fans" tab of the cheat sheet: GPU fan control through the CoolerControl daemon.
 * - Left card: live GPU temperatures/fan speed and which curve the fan follows
 *   (pick a curve or give it back to the driver's automatic control).
 * - Right card: curve editor (drag points, add/remove, sensor, name; new/delete).
 * All daemon calls go through scripts/hardware/coolercontrol.py, which reads the
 * access token from the keyring and talks only to the local daemon.
 * Polls every 2 s while the tab is visible.
 */
Item {
    id: root

    property bool active: true
    implicitHeight: pageColumn.implicitHeight

    readonly property string scriptPath: FileUtils.trimFileProtocol(`${Directories.scriptPath}/hardware/coolercontrol.py`)

    // ---- daemon state
    property var status: null          // last good `status` reply
    property string error: ""          // error code of the last `status` call ("" = fine)
    property bool loaded: false
    readonly property var gpu: status?.gpus?.[0] ?? null
    readonly property var fan: gpu?.fans?.[0] ?? null
    readonly property var curves: status?.curves ?? []
    readonly property var tempSources: status?.tempSources ?? []
    readonly property var activeCurve: fan?.mode === "profile" ? curves.find(c => c.uid === fan.profileUid) ?? null : null

    // ---- editor state (a local copy; polling never overwrites unsaved edits)
    property string editUid: ""
    property string editName: ""
    property string editDevice: ""
    property string editTempName: ""
    property var editPoints: []
    property bool editing: false       // an existing or new curve is open in the editor
    property bool dirty: false
    // What is picked in the "Fan curves" list: a curve uid, "auto" or "" (new curve).
    // Picking only selects; the Apply button hands it to the fan.
    property string selectedUid: ""
    property bool selectionReady: false
    readonly property var selectedCurve: curves.find(c => c.uid === selectedUid) ?? null
    function isInUse(uid) {
        if (!root.fan) return false;
        if (uid === "auto") return root.fan.mode === "auto";
        return root.fan.mode === "profile" && root.fan.profileUid === uid;
    }
    readonly property bool selectionInUse: selectedUid !== "" && isInUse(selectedUid)
    readonly property bool isNewCurve: editing && editUid === ""
    readonly property var editCurve: curves.find(c => c.uid === editUid) ?? null
    readonly property bool editIsActive: editing && editUid !== "" && fan?.profileUid === editUid
    readonly property var editCurrentTemp: {
        const src = root.tempSources.find(s => s.deviceUid === root.editDevice && s.tempName === root.editTempName);
        if (!src) return null;
        if (root.gpu && src.deviceUid === root.gpu.uid) return root.gpu.temps.find(t => t.name === src.tempName)?.temp ?? null;
        return root.curves.find(c => c.deviceUid === src.deviceUid && c.tempName === src.tempName)?.currentTemp ?? null;
    }

    // ---- actions
    property bool busy: false
    property string message: ""
    property bool messageIsError: false
    property var pendingAfter: null

    function errorText(code, detail) {
        switch (code) {
        case "no_token": return Translation.tr("No CoolerControl access token saved yet.");
        case "no_secret_tool": return Translation.tr("secret-tool is not installed (package libsecret).");
        case "keyring_locked": return Translation.tr("The keyring did not answer. Unlock it and try again.");
        case "unauthorized": return Translation.tr("CoolerControl rejected the token. Create a new one and save it again.");
        case "read_only": return Translation.tr("The token is read-only. Create one with write access.");
        case "daemon_offline": return Translation.tr("The CoolerControl daemon is not running.");
        case "duty_decreasing": return Translation.tr("A point can't have a lower speed than the point before it.");
        case "temp_out_of_range": return Translation.tr("Temperatures must stay between %1 °C.").arg(detail.replace("-", " and "));
        case "point_count": return Translation.tr("This fan accepts %1 points.").arg(detail.replace("-", "–"));
        case "temps_too_close": return Translation.tr("Points must be at least 1 °C apart.");
        case "no_name": return Translation.tr("Give the curve a name.");
        case "curve_in_use": return Translation.tr("This curve is in use by a fan. Switch the fan to another curve first.");
        case "unknown_curve": return Translation.tr("This curve no longer exists in CoolerControl.");
        case "unknown_sensor": return Translation.tr("Pick a temperature sensor.");
        default: return Translation.tr("CoolerControl error: %1").arg(code + (detail ? ` (${detail})` : ""));
        }
    }

    function refresh() {
        if (!statusProc.running) statusProc.running = true;
    }

    function run(args, okMessage, after) {
        if (root.busy) return;
        root.busy = true;
        root.message = "";
        actionProc.okMessage = okMessage;
        root.pendingAfter = after ?? null;
        actionProc.command = ["python3", root.scriptPath].concat(args);
        actionProc.running = true;
    }

    function useCurve(uid) {
        if (!root.gpu || !root.fan) return;
        run(["apply", root.gpu.uid, root.fan.channel, uid],
            uid === "auto" ? Translation.tr("Fan back on the driver's automatic control") : Translation.tr("Curve applied to the GPU fan"));
    }

    function openCurve(uid) {
        const c = root.curves.find(x => x.uid === uid);
        if (!c) return;
        root.editUid = c.uid;
        root.editName = c.name;
        root.editDevice = c.deviceUid;
        root.editTempName = c.tempName;
        root.editPoints = c.points.map(p => [Math.round(p[0]), Math.round(p[1])]);
        root.editing = true;
        root.dirty = false;
        root.selectedUid = c.uid;
    }

    // Click on a row of the list: select only (never applies)
    function select(uid) {
        if (uid === root.selectedUid && !root.isNewCurve) return;
        if (root.dirty) {
            root.messageIsError = true;
            root.message = Translation.tr("Save or discard the changes first");
            messageTimer.restart();
            return;
        }
        if (uid === "auto") {
            root.selectedUid = "auto";
            root.editing = false;
            root.editUid = "";
        } else {
            root.openCurve(uid);
        }
    }

    function applySelected() {
        if (root.selectedUid === "" || root.dirty) return;
        root.useCurve(root.selectedUid);
    }

    function selectDefault() {
        if (root.activeCurve) root.openCurve(root.activeCurve.uid);
        else if (root.fan?.mode === "auto" || root.curves.length === 0) root.select("auto");
        else root.openCurve(root.curves[0].uid);
    }

    function defaultPoints() {
        const all = [[40, 20], [55, 35], [65, 55], [75, 80], [85, 100]];
        const n = Math.max(root.gpu?.pointsMin ?? 2, Math.min(root.gpu?.pointsMax ?? 5, 5));
        return n >= 5 ? all : [all[0], all[2], all[3], all[4]].slice(0, Math.max(2, n));
    }

    function newCurve() {
        // Start from the curve being edited (a copy) or a gentle default
        const base = root.editing && root.editPoints.length > 0 ? root.editPoints.map(p => [p[0], p[1]]) : defaultPoints();
        root.editUid = "";
        root.editName = root.editing && root.editName ? Translation.tr("%1 (copy)").arg(root.editName) : Translation.tr("My GPU curve");
        root.editDevice = root.editing && root.editDevice ? root.editDevice : (root.gpu?.uid ?? "");
        root.editTempName = root.editing && root.editTempName ? root.editTempName : (root.gpu?.temps?.[0]?.name ?? "temp1");
        root.editPoints = base;
        root.editing = true;
        root.dirty = true;
        root.selectedUid = "";
    }

    function discard() {
        if (root.editUid !== "" && root.editCurve) { openCurve(root.editUid); return; }
        root.dirty = false;
        root.selectDefault();
    }

    function save(alsoUse) {
        const body = {
            uid: root.editUid,
            name: root.editName.trim(),
            points: root.editPoints,
            deviceUid: root.editDevice,
            tempName: root.editTempName,
            fanDeviceUid: root.gpu?.uid ?? "",
            functionUid: root.editCurve?.functionUid ?? root.activeCurve?.functionUid ?? "0",
        };
        run(["save", JSON.stringify(body)], root.editIsActive ? Translation.tr("Curve saved; the fan follows it now") : Translation.tr("Curve saved"),
            reply => {
                root.editUid = reply.uid;
                root.dirty = false;
                if (alsoUse) root.useCurve(reply.uid);
            });
    }

    function deleteCurve() {
        const uid = root.selectedUid;
        if (!root.selectedCurve) return;
        run(["delete", uid], Translation.tr("Curve deleted"), () => {
            root.editing = false;
            root.dirty = false;
            root.editUid = "";
            root.selectedUid = "";
            root.selectionReady = false;   // pick a default again on the next refresh
        });
    }

    function tempColor(t) {
        if (t == null) return Appearance.colors.colPrimary;
        if (t >= 95) return Appearance.colors.colError;
        if (t >= 80) return ColorUtils.mix(Appearance.colors.colError, Appearance.colors.colPrimary, 0.5);
        return Appearance.colors.colPrimary;
    }
    function fmtTemp(t) { return t == null ? "--" : `${Math.round(t)} °C`; }

    Timer {
        running: root.active
        repeat: true
        triggeredOnStart: true
        interval: 2000
        onTriggered: root.refresh()
    }

    Process {
        id: statusProc
        command: ["python3", root.scriptPath, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                let reply = null;
                try { reply = JSON.parse(text); } catch (e) { reply = { ok: false, error: "bad_reply" }; }
                root.loaded = true;
                if (!reply.ok) {
                    root.error = reply.error ?? "bad_reply";
                    return;
                }
                root.error = "";
                root.status = reply;
                // Keep the editor in step with the daemon while nothing is being edited
                if (!root.dirty) {
                    if (!root.selectionReady) {
                        root.selectionReady = true;
                        root.selectDefault();
                    } else if (root.selectedUid === "auto") {
                        // keep it
                    } else if (root.editing && root.editUid !== "" && root.curves.some(c => c.uid === root.editUid)) {
                        root.openCurve(root.editUid);
                    } else if (!root.isNewCurve) {
                        root.selectDefault();
                    }
                }
            }
        }
    }

    Process {
        id: actionProc
        property string okMessage: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let reply = null;
                try { reply = JSON.parse(text); } catch (e) { reply = { ok: false, error: "bad_reply" }; }
                root.busy = false;
                root.messageIsError = !reply.ok;
                root.message = reply.ok ? actionProc.okMessage : root.errorText(reply.error, reply.detail ?? "");
                const after = root.pendingAfter;
                root.pendingAfter = null;
                if (reply.ok && after) after(reply);
                messageTimer.restart();
                root.refresh();
            }
        }
    }

    Timer {
        id: messageTimer
        interval: 6000
        onTriggered: root.message = ""
    }

    // ---- layout
    ColumnLayout {
        id: pageColumn
        width: parent.width
        spacing: 10

        // Setup / error card (no token, daemon down…)
        Rectangle {
            Layout.fillWidth: true
            visible: root.loaded && root.error !== "" && root.status === null
            implicitHeight: setupColumn.implicitHeight + 28
            radius: Appearance.rounding.large
            color: Appearance.colors.colLayer1

            ColumnLayout {
                id: setupColumn
                anchors {
                    fill: parent
                    margins: 14
                }
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    MaterialSymbol {
                        Layout.alignment: Qt.AlignTop
                        text: root.error === "daemon_offline" ? "power_off" : "key"
                        iconSize: 22
                        color: Appearance.colors.colPrimary
                    }
                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: root.errorText(root.error, "")
                        color: Appearance.colors.colOnLayer1
                        font.pixelSize: Appearance.font.pixelSize.normal
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    visible: ["no_token", "unauthorized", "read_only"].includes(root.error)
                    text: Translation.tr("In CoolerControl open Settings › Access Tokens, create a token with write access, then save it in the keyring with the command below (paste the token when asked; it stays only on this PC):")
                    color: Appearance.colors.colSubtext
                    font.pixelSize: Appearance.font.pixelSize.small
                }
                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.WrapAnywhere
                    visible: ["no_token", "unauthorized", "read_only"].includes(root.error)
                    text: "secret-tool store --label=\"CoolerControl (Void)\" service void-coolercontrol"
                    color: Appearance.colors.colOnLayer1
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: Appearance.font.pixelSize.small
                }
                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    visible: root.error === "daemon_offline"
                    text: Translation.tr("Start it with: sudo systemctl enable --now coolercontrold")
                    color: Appearance.colors.colSubtext
                    font.pixelSize: Appearance.font.pixelSize.small
                }
                RowLayout {
                    spacing: 8
                    RippleButtonWithIcon {
                        materialIcon: "refresh"
                        mainText: Translation.tr("Try again")
                        onClicked: root.refresh()
                    }
                    RippleButtonWithIcon {
                        materialIcon: "open_in_new"
                        mainText: Translation.tr("Open CoolerControl")
                        onClicked: Quickshell.execDetached(["coolercontrol"])
                    }
                }
            }
        }

        // No controllable GPU fan found
        Rectangle {
            Layout.fillWidth: true
            visible: root.status !== null && root.gpu === null
            implicitHeight: 64
            radius: Appearance.rounding.large
            color: Appearance.colors.colLayer1
            StyledText {
                anchors.centerIn: parent
                text: Translation.tr("CoolerControl found no GPU fan it can control.")
                color: Appearance.colors.colOnLayer1
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            visible: root.gpu !== null

            // ---------- GPU status + which curve the fan uses
            Rectangle {
                Layout.preferredWidth: 340
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignTop
                implicitHeight: statusColumn.implicitHeight + 28
                radius: Appearance.rounding.large
                color: Appearance.colors.colLayer1

                ColumnLayout {
                    id: statusColumn
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 14
                    }
                    spacing: 12

                    CardHeader {
                        icon: "mode_fan"
                        title: root.gpu?.name ?? ""
                        subtitle: Translation.tr("GPU fan · CoolerControl")
                    }

                    // Big numbers: temperature and fan
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        BigStat {
                            Layout.fillWidth: true
                            label: root.gpu?.temps?.[0]?.label?.replace("GPU Temp ", "") ?? Translation.tr("Temperature")
                            value: root.fmtTemp(root.gpu?.temps?.[0]?.temp)
                            valueColor: root.tempColor(root.gpu?.temps?.[0]?.temp)
                        }
                        BigStat {
                            Layout.fillWidth: true
                            label: Translation.tr("Fan")
                            value: root.fan?.duty != null ? `${Math.round(root.fan.duty)}%` : "--"
                            sublabel: root.fan?.rpm === 0 ? Translation.tr("stopped") : root.fan?.rpm != null ? `${root.fan.rpm} RPM` : ""
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 6
                        Repeater {
                            model: (root.gpu?.temps ?? []).slice(1)
                            delegate: MiniStat {
                                required property var modelData
                                icon: "thermostat"
                                text: `${modelData.label.replace("GPU Temp ", "")} ${root.fmtTemp(modelData.temp)}`
                            }
                        }
                        MiniStat { visible: root.gpu?.load != null; icon: "speed"; text: `${Math.round(root.gpu?.load ?? 0)}%` }
                        MiniStat { visible: root.gpu?.power != null; icon: "bolt"; text: `${Math.round(root.gpu?.power ?? 0)} W` }
                    }

                    StyledText {
                        Layout.topMargin: 4
                        text: Translation.tr("Fan curves")
                        color: Appearance.colors.colSubtext
                        font.pixelSize: Appearance.font.pixelSize.small
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Repeater {
                            model: root.curves
                            delegate: ModeRow {
                                required property var modelData
                                Layout.fillWidth: true
                                symbol: "show_chart"
                                title: modelData.name
                                subtitle: Translation.tr("%1 points · %2").arg(modelData.points.length)
                                    .arg(root.tempSources.find(s => s.deviceUid === modelData.deviceUid && s.tempName === modelData.tempName)?.label ?? modelData.tempName)
                                selected: root.selectedUid === modelData.uid
                                inUse: root.isInUse(modelData.uid)
                                onClicked: root.select(modelData.uid)
                            }
                        }
                        ModeRow {
                            Layout.fillWidth: true
                            symbol: "auto_mode"
                            title: Translation.tr("Automatic (driver)")
                            subtitle: Translation.tr("The card's own fan control")
                            selected: root.selectedUid === "auto"
                            inUse: root.isInUse("auto")
                            onClicked: root.select("auto")
                        }
                        ModeRow {
                            Layout.fillWidth: true
                            visible: root.fan?.mode === "fixed" || (root.fan?.mode === "profile" && root.activeCurve === null)
                            symbol: "tune"
                            title: root.fan?.mode === "fixed" ? Translation.tr("Fixed %1%").arg(root.fan?.fixedDuty ?? 0) : Translation.tr("Other CoolerControl profile")
                            subtitle: Translation.tr("Set in CoolerControl")
                            inUse: true
                            enabled: false
                        }
                    }

                    // Apply / delete what is selected above
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        RippleButtonWithIcon {
                            id: applyButton
                            Layout.fillWidth: true
                            readonly property bool canApply: root.selectedUid !== "" && !root.selectionInUse && !root.dirty && !root.busy
                            materialIcon: root.selectionInUse ? "check" : "play_arrow"
                            mainText: root.selectionInUse ? Translation.tr("In use") : Translation.tr("Apply")
                            opacity: canApply ? 1 : 0.45
                            colBackground: canApply ? Appearance.colors.colPrimary : Appearance.colors.colLayer2
                            colBackgroundHover: canApply ? Appearance.colors.colPrimaryHover : Appearance.colors.colLayer2
                            mainContentComponent: Component {
                                StyledText {
                                    text: applyButton.mainText
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    color: applyButton.canApply ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                                }
                            }
                            onClicked: if (canApply) root.applySelected()
                            StyledToolTip {
                                text: root.dirty ? Translation.tr("Save or discard the changes first")
                                    : root.selectionInUse ? Translation.tr("The fan already follows this")
                                    : Translation.tr("Makes the GPU fan follow the selection")
                            }
                        }
                        RippleButtonWithIcon {
                            id: deleteButton
                            readonly property bool canDelete: root.selectedCurve !== null && !root.selectionInUse && !root.busy
                            materialIcon: "delete"
                            mainText: deleteConfirm.armed ? Translation.tr("Confirm") : Translation.tr("Delete")
                            opacity: canDelete ? 1 : 0.45
                            colBackground: deleteConfirm.armed ? Appearance.colors.colErrorContainer : Appearance.colors.colLayer2
                            onClicked: {
                                if (!canDelete) return;
                                if (deleteConfirm.armed) {
                                    deleteConfirm.armed = false;
                                    root.deleteCurve();
                                } else {
                                    deleteConfirm.armed = true;
                                    deleteConfirm.restart();
                                }
                            }
                            Timer {
                                id: deleteConfirm
                                property bool armed: false
                                interval: 4000
                                onTriggered: armed = false
                            }
                            Connections {
                                target: root
                                function onSelectedUidChanged() { deleteConfirm.armed = false; }
                            }
                            StyledToolTip {
                                text: root.selectedUid === "auto" ? Translation.tr("The automatic mode can't be deleted")
                                    : root.selectionInUse ? Translation.tr("The fan uses this curve; switch it to another one first")
                                    : deleteConfirm.armed ? Translation.tr("Click again to delete")
                                    : Translation.tr("Deletes the curve from CoolerControl")
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: !root.editing && (root.busy || root.message !== "")
                        wrapMode: Text.Wrap
                        text: root.busy ? Translation.tr("Talking to CoolerControl…") : root.message
                        color: root.messageIsError ? Appearance.colors.colError : Appearance.colors.colSubtext
                        font.pixelSize: Appearance.font.pixelSize.small
                    }

                    RippleButtonWithIcon {
                        Layout.topMargin: 2
                        materialIcon: "open_in_new"
                        mainText: Translation.tr("Open CoolerControl")
                        onClicked: Quickshell.execDetached(["coolercontrol"])
                    }
                }
            }

            // ---------- Curve editor
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignTop
                implicitHeight: editorColumn.implicitHeight + 28
                radius: Appearance.rounding.large
                color: Appearance.colors.colLayer1

                ColumnLayout {
                    id: editorColumn
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: 14
                    }
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        CardHeader {
                            Layout.fillWidth: true
                            icon: "show_chart"
                            title: root.isNewCurve ? Translation.tr("New curve") : Translation.tr("Edit curve")
                            subtitle: !root.editing ? "" : root.editIsActive ? Translation.tr("In use by the GPU fan: saving applies it right away")
                                : root.isNewCurve ? Translation.tr("Not saved yet") : Translation.tr("Not in use")
                        }
                        IconButton {
                            symbol: "add"
                            tooltip: root.editing ? Translation.tr("New curve (copy of this one)") : Translation.tr("New curve")
                            enabled: !root.busy
                            onClicked: root.newCurve()
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: !root.editing
                        wrapMode: Text.Wrap
                        text: root.curves.length === 0 ? Translation.tr("No curves yet. Press + to create one.")
                            : Translation.tr("Automatic (driver): the card controls its fan by itself. Select a curve on the left to edit it, or press + to create one.")
                        color: Appearance.colors.colSubtext
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.editing
                        spacing: 8
                        MaterialTextField {
                            id: nameField
                            Layout.fillWidth: true
                            placeholderText: Translation.tr("Curve name")
                            maximumLength: 60
                            Component.onCompleted: text = root.editName
                            Connections {
                                target: root
                                function onEditNameChanged() {
                                    if (nameField.text !== root.editName) nameField.text = root.editName;
                                }
                            }
                            onTextEdited: {
                                root.editName = text;
                                root.dirty = true;
                            }
                        }
                        StyledComboBox {
                            id: sensorPicker
                            Layout.fillWidth: false
                            Layout.preferredWidth: 300
                            buttonIcon: "thermostat"
                            textRole: "displayName"
                            // GPU sensors first, then the rest
                            readonly property var sources: root.tempSources.slice().sort((a, b) => (a.deviceType === "GPU" ? 0 : 1) - (b.deviceType === "GPU" ? 0 : 1))
                            model: sources.map(s => ({ displayName: s.deviceType === "GPU" ? s.label : `${s.deviceName} · ${s.label}` }))
                            Binding on currentIndex {
                                value: sensorPicker.sources.findIndex(s => s.deviceUid === root.editDevice && s.tempName === root.editTempName)
                            }
                            onActivated: index => {
                                root.editDevice = sensorPicker.sources[index].deviceUid;
                                root.editTempName = sensorPicker.sources[index].tempName;
                                root.dirty = true;
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        visible: root.editing
                        implicitHeight: 320
                        radius: Appearance.rounding.normal
                        color: Appearance.colors.colLayer2

                        FanCurveGraph {
                            id: curveGraph
                            anchors.fill: parent
                            anchors.margins: 6
                            points: root.editPoints
                            tempMin: root.gpu?.tempMin ?? 25
                            tempMax: root.gpu?.tempMax ?? 100
                            minPoints: root.gpu?.pointsMin ?? 2
                            maxPoints: root.gpu?.pointsMax ?? 5
                            editable: !root.busy
                            currentTemp: root.editCurrentTemp
                            currentDuty: root.editIsActive && !root.dirty ? (root.fan?.duty ?? null) : null
                            onEdited: newPoints => {
                                root.editPoints = newPoints;
                                root.dirty = true;
                            }
                        }
                    }

                    // Exact values of every point
                    Flow {
                        Layout.fillWidth: true
                        visible: root.editing
                        spacing: 6
                        Repeater {
                            model: root.editPoints
                            delegate: MiniStat {
                                required property var modelData
                                required property int index
                                icon: "radio_button_checked"
                                text: `${modelData[0]} °C → ${modelData[1]}%`
                            }
                        }
                        MiniStat {
                            visible: root.editCurrentTemp != null
                            icon: "thermostat"
                            text: Translation.tr("Now %1 → %2%").arg(root.fmtTemp(root.editCurrentTemp)).arg(Math.round(curveGraph.dutyAt(root.editCurrentTemp) ?? 0))
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        visible: root.editing
                        wrapMode: Text.Wrap
                        text: Translation.tr("Drag a point to move it. Click an empty spot to add one, right-click a point to remove it (%1–%2 points). The speed can only stay the same or go up as the temperature rises.")
                            .arg(root.gpu?.pointsMin ?? 2).arg(root.gpu?.pointsMax ?? 5)
                        color: Appearance.colors.colSubtext
                        font.pixelSize: Appearance.font.pixelSize.smaller
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.editing
                        spacing: 8

                        RippleButtonWithIcon {
                            visible: root.isNewCurve
                            materialIcon: "close"
                            mainText: Translation.tr("Cancel")
                            enabled: !root.busy
                            onClicked: root.discard()
                        }

                        // Result of the last action
                        StyledText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideRight
                            text: root.busy ? Translation.tr("Talking to CoolerControl…") : root.message
                            color: root.messageIsError ? Appearance.colors.colError : Appearance.colors.colSubtext
                            font.pixelSize: Appearance.font.pixelSize.small
                        }

                        RippleButtonWithIcon {
                            visible: root.dirty && !root.isNewCurve
                            materialIcon: "undo"
                            mainText: Translation.tr("Discard")
                            enabled: !root.busy
                            onClicked: root.discard()
                        }
                        RippleButtonWithIcon {
                            visible: root.dirty && !root.editIsActive
                            materialIcon: "check_circle"
                            mainText: Translation.tr("Save and apply")
                            enabled: !root.busy
                            onClicked: root.save(true)
                        }
                        RippleButtonWithIcon {
                            materialIcon: "save"
                            mainText: Translation.tr("Save")
                            enabled: root.dirty && !root.busy
                            opacity: enabled ? 1 : 0.45
                            colBackground: enabled ? Appearance.colors.colPrimary : Appearance.colors.colLayer2
                            colBackgroundHover: Appearance.colors.colPrimaryHover
                            mainContentComponent: Component {
                                StyledText {
                                    text: Translation.tr("Save")
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    color: root.dirty ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                                }
                            }
                            onClicked: root.save(false)
                        }
                    }
                }
            }
        }
    }

    // ---- small components
    component CardHeader: RowLayout {
        id: header
        property string icon
        property string title
        property string subtitle
        spacing: 10
        Rectangle {
            implicitWidth: 38
            implicitHeight: 38
            radius: width / 2
            color: Appearance.colors.colSecondaryContainer
            MaterialSymbol {
                anchors.centerIn: parent
                text: header.icon
                iconSize: 21
                color: Appearance.colors.colOnSecondaryContainer
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: header.title
                color: Appearance.colors.colOnLayer1
                font.pixelSize: Appearance.font.pixelSize.normal
                font.weight: Font.Medium
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: header.subtitle
                color: Appearance.colors.colSubtext
                font.pixelSize: Appearance.font.pixelSize.smaller
            }
        }
    }

    component BigStat: Rectangle {
        id: big
        property string label
        property string value
        property string sublabel
        property color valueColor: Appearance.colors.colOnLayer2
        implicitHeight: bigColumn.implicitHeight + 20
        radius: Appearance.rounding.normal
        color: Appearance.colors.colLayer2
        ColumnLayout {
            id: bigColumn
            anchors.centerIn: parent
            spacing: 0
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: big.value
                color: big.valueColor
                font.pixelSize: Appearance.font.pixelSize.huge
                font.weight: Font.Medium
            }
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: big.sublabel ? `${big.label} · ${big.sublabel}` : big.label
                color: Appearance.colors.colSubtext
                font.pixelSize: Appearance.font.pixelSize.smaller
            }
        }
    }

    component MiniStat: Rectangle {
        id: stat
        property string icon
        property string text
        implicitHeight: 28
        implicitWidth: statRow.implicitWidth + 18
        radius: Appearance.rounding.full
        color: Appearance.colors.colLayer2
        Row {
            id: statRow
            anchors.centerIn: parent
            spacing: 5
            MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: stat.icon
                iconSize: 15
                color: Appearance.colors.colSubtext
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: stat.text
                color: Appearance.colors.colOnLayer1
                font.pixelSize: Appearance.font.pixelSize.smaller
            }
        }
    }

    component ModeRow: RippleButton {
        id: row
        property string symbol
        property string title
        property string subtitle
        property bool selected: false
        property bool inUse: false
        implicitHeight: 52
        buttonRadius: Appearance.rounding.normal
        colBackground: selected ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2
        colBackgroundHover: selected ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colLayer2Hover
        topPadding: 0
        bottomPadding: 0
        contentItem: RowLayout {
            spacing: 10
            MaterialSymbol {
                Layout.leftMargin: 6
                text: row.selected ? "radio_button_checked" : "radio_button_unchecked"
                iconSize: 20
                color: row.selected ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: row.title
                    color: row.selected ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer2
                    font.pixelSize: Appearance.font.pixelSize.small
                }
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: row.subtitle
                    color: Appearance.colors.colSubtext
                    font.pixelSize: Appearance.font.pixelSize.smaller
                }
            }
            Rectangle {
                visible: row.inUse
                implicitHeight: 22
                implicitWidth: inUseText.implicitWidth + 16
                radius: height / 2
                color: Appearance.colors.colPrimary
                StyledText {
                    id: inUseText
                    anchors.centerIn: parent
                    text: Translation.tr("In use")
                    color: Appearance.colors.colOnPrimary
                    font.pixelSize: Appearance.font.pixelSize.smallest
                }
            }
            MaterialSymbol {
                Layout.rightMargin: 6
                text: row.symbol
                iconSize: 18
                color: Appearance.colors.colSubtext
            }
        }
    }

    component IconButton: RippleButton {
        id: iconButton
        property string symbol
        property string tooltip
        implicitWidth: 40
        implicitHeight: 40
        buttonRadius: Appearance.rounding.full
        colBackground: Appearance.colors.colSecondaryContainer
        colBackgroundHover: Appearance.colors.colSecondaryContainerHover
        contentItem: MaterialSymbol {
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            text: iconButton.symbol
            iconSize: 22
            color: Appearance.colors.colOnSecondaryContainer
        }
        StyledToolTip {
            text: iconButton.tooltip
        }
    }
}
