import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
pragma Singleton
pragma ComponentBehavior: Bound

/**
 * Handles EasyEffects active state and presets.
 */
Singleton {
    id: root

    property bool available: false
    property bool active: false

    // True while the helper re-points Easy Effects at another device (it restarts, ~1 s)
    property bool syncing: false
    property string syncResult: ""
    property string syncScriptPath: FileUtils.trimFileProtocol(Quickshell.shellPath("scripts/audio/easyeffects_device.py"))

    // Easy Effects keeps the device it plays to / records from in its own settings and only reads it
    // at startup: the helper edits that file and restarts Easy Effects when it is running.
    function syncDevice(isSink, nodeName) {
        if (!root.available || nodeName.length === 0 || syncProc.running) return
        root.syncing = true
        syncProc.command = ["python3", root.syncScriptPath, isSink ? "output" : "input", nodeName]
        syncProc.running = true
    }

    function fetchAvailability() {
        fetchAvailabilityProc.running = true
    }

    function fetchActiveState() {
        fetchActiveStateProc.running = true
    }

    function disable() {
        root.active = false
        Quickshell.execDetached(["bash", "-c", "pkill easyeffects || flatpak pkill com.github.wwmm.easyeffects"])
    }

    function enable() {
        root.active = true
        Quickshell.execDetached(["bash", "-c", "easyeffects --hide-window --service-mode || flatpak run com.github.wwmm.easyeffects --hide-window --service-mode"])
    }

    function toggle() {
        if (root.active) {
            root.disable()
        } else {
            root.enable()
        }
    }

    Process {
        id: syncProc
        stdout: StdioCollector {
            id: syncOut
        }
        onExited: {
            root.syncResult = syncOut.text.trim()
            root.syncing = false
            root.fetchActiveState()
        }
    }

    Process {
        id: fetchAvailabilityProc
        running: true
        command: ["bash", "-c", "command -v easyeffects || flatpak info com.github.wwmm.easyeffects > /dev/null 2>&1"]
        onExited: (exitCode, exitStatus) => {
            root.available = exitCode === 0
        }
    }

    Process {
        id: fetchActiveStateProc
        running: true
        command: ["bash", "-c", "pidof easyeffects || flatpak ps | grep com.github.wwmm.easyeffects > /dev/null 2>&1"]
        onExited: (exitCode, exitStatus) => {
            root.active = exitCode === 0
        }
    }
}
