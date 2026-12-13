pragma ComponentBehavior: Bound
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.services
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Screen Translator, fully offline. The region selector ("Translate text") freezes the screen,
 * hands over the region through GlobalStates.screenTranslateRequest, and this scope reads the
 * text with tesseract, translates it with scripts/translate/translate.py (no network) and shows
 * the result over the frozen screenshot.
 */
Scope {
    id: root

    readonly property var request: GlobalStates.screenTranslateRequest

    // Offline engine installed by scripts/translate/setup.sh
    readonly property string dataDir: Quickshell.env("VOID_TRANSLATE_DIR") || (Quickshell.env("HOME") + "/.local/share/void/translate")
    readonly property string python: dataDir + "/venv/bin/python"
    readonly property string script: FileUtils.trimFileProtocol(Quickshell.shellPath("scripts/translate/translate.py"))

    property bool busy: false
    property var blocks: []
    property string errorText: ""
    property string sourceLanguage: ""
    readonly property string targetLanguage: Config.options.language.translator.targetLanguage

    function dismiss() {
        const path = root.request?.path ?? "";
        GlobalStates.screenTranslateRequest = null;
        if (path !== "")
            Quickshell.execDetached(["rm", "-f", path, path + "-crop.png"]);
    }

    function copyAll() {
        Quickshell.clipboardText = root.blocks.map(b => b.translated).join("\n");
    }

    onRequestChanged: {
        root.blocks = [];
        root.errorText = "";
        root.sourceLanguage = "";
        if (!root.request) return;
        root.busy = true;
        const r = root.request;
        const px = v => Math.round(v * r.scale);
        translateProc.environment = { "VOID_TRANSLATE_DIR": root.dataDir };
        translateProc.command = ["bash", "-c",
            "[ -x \"$0\" ] || { echo missing-engine >&2; exit 3; }; timeout 60 \"$0\" \"$1\" screen --image \"$2\" --crop \"$3\" --out \"$2-crop.png\" --ocr-langs \"$4\" --from \"$5\" --to \"$6\"",
            root.python, root.script, r.path, `${px(r.x)},${px(r.y)},${px(r.w)},${px(r.h)}`,
            Config.options.screenTranslator.ocrLanguages, Config.options.language.translator.sourceLanguage,
            root.targetLanguage];
        translateProc.running = true;
    }

    Process {
        id: translateProc
        stdout: StdioCollector { id: outCollector }
        stderr: StdioCollector { id: errCollector }
        onExited: (exitCode, exitStatus) => {
            root.busy = false;
            if (exitCode === 0) {
                try {
                    const data = JSON.parse(outCollector.text);
                    root.blocks = data.blocks;
                    root.sourceLanguage = data.source;
                    if (data.blocks.length === 0) root.errorText = Translation.tr("No text found in this region.");
                    return;
                } catch (e) {}
            }
            root.errorText = errCollector.text.includes("missing-engine")
                ? Translation.tr("Offline translator not installed. Open the Translator tab in the left sidebar to install it.")
                : errCollector.text.includes("no installed model")
                    ? Translation.tr("No installed translation model for this language pair.")
                    : Translation.tr("Translation failed.");
        }
    }

    Loader {
        active: root.request !== null && root.request !== undefined
        sourceComponent: ScreenTranslatorOverlay {
            screen: root.request.screen
            request: root.request
            blocks: root.blocks
            busy: root.busy
            errorText: root.errorText
            sourceLanguage: root.sourceLanguage
            targetLanguage: root.targetLanguage
            onDismiss: root.dismiss()
            onCopyAll: root.copyAll()
        }
    }
}
