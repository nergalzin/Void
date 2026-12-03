pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.modules.common

/**
 * Privacy: who is using the microphone, the camera or sharing the screen right now.
 *
 * - Microphone: PipeWire capture streams (Stream/Input/Audio) linked to a real
 *   input (Audio/Source, incl. virtual ones such as EasyEffects). Captures of a
 *   speaker monitor (audio visualizers), level meters and EasyEffects' own
 *   internal nodes are not counted.
 * - Screen sharing: video streams reading a PipeWire screen-cast source
 *   (xdg-desktop-portal-hyprland "xdph-streaming-*").
 * - Camera: video streams reading a v4l2/libcamera source, plus apps that open
 *   /dev/video* directly (checked every few seconds, only if a camera exists).
 */
Singleton {
    id: root

    readonly property bool enabled: Config.options?.bar?.privacy?.enable ?? true
    readonly property bool notifyEnabled: Config.options?.bar?.privacy?.notify ?? false

    // [{ name, icon }] per kind, unique by app name
    readonly property var micApps: root.enabled ? root.uniqueApps(root.micStreams) : []
    readonly property var screenApps: root.enabled ? root.uniqueApps(root.screenStreams) : []
    readonly property var cameraApps: root.enabled ? root.mergeApps(root.uniqueApps(root.cameraStreams), root.cameraFdApps) : []

    readonly property bool micActive: root.micApps.length > 0
    readonly property bool screenSharing: root.screenApps.length > 0
    readonly property bool cameraActive: root.cameraApps.length > 0
    readonly property bool anyActive: root.micActive || root.screenSharing || root.cameraActive

    // ---- PipeWire ----
    readonly property var groups: root.enabled ? Pipewire.linkGroups.values : []

    // Node properties are only filled in for bound nodes
    PwObjectTracker {
        objects: {
            let list = [];
            for (const g of root.groups) {
                if (g.source) list.push(g.source);
                if (g.target) list.push(g.target);
            }
            return list;
        }
    }

    function prop(node, key) {
        return node?.properties?.[key] ?? "";
    }

    function isIgnoredStream(node) {
        const name = (root.prop(node, "application.name") || node?.name || "").toLowerCase();
        const bin = root.prop(node, "application.process.binary").toLowerCase();
        if (name.includes("easyeffects") || bin.includes("easyeffects")) return true;
        if (root.prop(node, "stream.monitor") === "true") return true;
        if (root.prop(node, "media.name") === "Peak detect") return true; // pavucontrol level meters
        return false;
    }

    function isMicSource(node) {
        return root.prop(node, "media.class").startsWith("Audio/Source");
    }

    function isCameraSource(node) {
        const api = root.prop(node, "device.api");
        return api === "v4l2" || api === "libcamera";
    }

    function captureStreams(kind) {
        let out = [];
        for (const g of root.groups) {
            const s = g.source, t = g.target;
            // (PwNode.isStream is false for video streams, so go by media.class)
            if (!s || !t) continue;
            const targetClass = root.prop(t, "media.class");
            const sourceClass = root.prop(s, "media.class");
            if (kind === "mic") {
                if (targetClass === "Stream/Input/Audio" && root.isMicSource(s) && !root.isIgnoredStream(t)) out.push(t);
            } else if (sourceClass === "Video/Source" && targetClass === "Stream/Input/Video") {
                const camera = root.isCameraSource(s);
                if ((kind === "camera") === camera) out.push(t);
            }
        }
        return out;
    }

    readonly property var micStreams: root.captureStreams("mic")
    readonly property var screenStreams: root.captureStreams("screen")
    readonly property var cameraStreams: root.captureStreams("camera")

    function appOf(node) {
        const name = root.prop(node, "application.name") || node?.description || node?.name || Translation.tr("Unknown app");
        const icon = root.prop(node, "application.icon-name") || root.prop(node, "application.process.binary") || name;
        return { name: name, icon: icon };
    }

    function mergeApps(a, b) {
        let seen = {};
        let out = [];
        for (const app of a.concat(b)) {
            const key = app.name.toLowerCase();
            if (seen[key]) continue;
            seen[key] = true;
            out.push(app);
        }
        return out;
    }

    function uniqueApps(nodes) {
        return root.mergeApps(nodes.map(n => root.appOf(n)), []);
    }

    // ---- Cameras opened directly (/dev/video*): most browsers and Discord do this ----
    property var cameraFdApps: []
    property bool hasCameraDevice: false
    readonly property string videoGlob: Quickshell.env("VOID_PRIVACY_VIDEO_GLOB") || "/dev/video"

    Process {
        id: cameraDeviceCheck
        running: root.enabled
        command: ["bash", "-c", `ls ${root.videoGlob}* >/dev/null 2>&1 && echo yes || echo no`]
        stdout: StdioCollector {
            onStreamFinished: root.hasCameraDevice = text.trim() === "yes"
        }
    }

    // Notice hot-plugged webcams
    Timer {
        running: root.enabled
        repeat: true
        interval: 60000
        onTriggered: cameraDeviceCheck.running = true
    }

    Process {
        id: cameraFdScan
        // "pid<TAB>name" of every process (except this shell, $PPID) holding a camera device open
        command: ["bash", "-c",
            `for d in /proc/[0-9]*; do p=\${d#/proc/}; [ "$p" = "$PPID" ] && continue; `
            + `for f in "$d"/fd/*; do case "$(readlink "$f" 2>/dev/null)" in ${root.videoGlob}*) printf '%s\\t%s\\n' "$p" "$(cat "$d/comm" 2>/dev/null)"; break;; esac; done; done 2>/dev/null`]
        stdout: StdioCollector {
            onStreamFinished: {
                let apps = [];
                for (const line of text.split("\n")) {
                    const parts = line.split("\t");
                    if (parts.length < 2 || parts[1] === "") continue;
                    apps.push({ name: parts[1], icon: parts[1] });
                }
                root.cameraFdApps = root.mergeApps(apps, []);
            }
        }
    }

    Timer {
        running: root.enabled && root.hasCameraDevice
        repeat: true
        interval: 3000
        triggeredOnStart: true
        onTriggered: cameraFdScan.running = true
    }
    onHasCameraDeviceChanged: if (!root.hasCameraDevice) root.cameraFdApps = []

    // ---- Optional "X started using the microphone" notifications ----
    property var knownMic: []
    property var knownCamera: []
    property var knownScreen: []

    function announce(apps, known, message) {
        const names = apps.map(a => a.name);
        if (root.notifyEnabled) {
            for (const n of names) {
                if (known.indexOf(n) === -1)
                    Quickshell.execDetached(["notify-send", "-a", "Shell", "-i", "security-high", Translation.tr("Privacy"), message.arg(n)]);
            }
        }
        return names;
    }

    onMicAppsChanged: root.knownMic = root.announce(root.micApps, root.knownMic, Translation.tr("%1 is using the microphone"))
    onCameraAppsChanged: root.knownCamera = root.announce(root.cameraApps, root.knownCamera, Translation.tr("%1 is using the camera"))
    onScreenAppsChanged: root.knownScreen = root.announce(root.screenApps, root.knownScreen, Translation.tr("%1 is sharing your screen"))
}
