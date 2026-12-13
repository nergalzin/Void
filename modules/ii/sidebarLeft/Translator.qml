import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarLeft.translator
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

/**
 * Offline translator: scripts/translate/translate.py (CTranslate2 + Argos models).
 * Nothing is sent over the network while translating; the script blocks every socket.
 */
Item {
    id: root

    // Sizes
    property real padding: 4

    // Widgets
    property var inputField: inputCanvas.inputTextArea

    // Widget variables
    property bool translationFor: false
    property string translatedText: ""
    property list<string> languages: []

    // Options
    property string targetLanguage: Config.options.language.translator.targetLanguage
    property string sourceLanguage: Config.options.language.translator.sourceLanguage
    // Offline engine (installed by scripts/translate/setup.sh into the user's data dir)
    readonly property string dataDir: Quickshell.env("VOID_TRANSLATE_DIR") || (Quickshell.env("HOME") + "/.local/share/void/translate")
    readonly property string python: dataDir + "/venv/bin/python"
    readonly property string script: FileUtils.trimFileProtocol(Quickshell.shellPath("scripts/translate/translate.py"))
    readonly property string setupScript: FileUtils.trimFileProtocol(Quickshell.shellPath("scripts/translate/setup.sh"))
    property bool engineReady: false
    property bool engineChecked: false
    property var languageNames: ({ "auto": Translation.tr("Detect language") })
    property bool failed: false

    // States
    property bool showLanguageSelector: false
    property bool languageSelectorTarget: false

    function showLanguageSelectorDialog(isTargetLang: bool) {
        root.languageSelectorTarget = isTargetLang;
        root.showLanguageSelector = true
    }

    function swapLanguages() {
        let temp = root.targetLanguage;
        root.targetLanguage = root.sourceLanguage;
        root.sourceLanguage = temp;
        Config.options.language.translator.targetLanguage = root.targetLanguage;
        Config.options.language.translator.sourceLanguage = root.sourceLanguage;
        translateTimer.restart();
    }

    onFocusChanged: (focus) => {
        if (focus) {
            root.inputField.forceActiveFocus()
        }
    }

    Timer {
        id: translateTimer
        interval: Config.options.sidebar.translator.delay
        repeat: false
        onTriggered: () => {
            if (translateProc.running) translateProc.queued = true;
            else root.startTranslation();
        }
    }

    function startTranslation() {
        const text = root.inputField.text.trim();
        if (text.length === 0) {
            root.translatedText = "";
            root.failed = false;
            return;
        }
        translateProc.buffer = "";
        translateProc.environment = { "VOID_TRANSLATE_DIR": root.dataDir, "VOID_TEXT": text };
        translateProc.command = ["bash", "-c", "printf %s \"$VOID_TEXT\" | timeout 30 \"$0\" \"$1\" translate --from \"$2\" --to \"$3\"",
            root.python, root.script, root.sourceLanguage, root.targetLanguage];
        translateProc.running = true;
    }

    Process {
        id: translateProc
        property bool queued: false
        property string buffer: ""
        stdout: SplitParser {
            onRead: data => {
                translateProc.buffer += data + "\n";
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (translateProc.queued) {
                translateProc.queued = false;
                root.startTranslation();
                return;
            }
            finishTimer.restart();
        }
    }

    Timer {
        id: finishTimer
        interval: 60
        onTriggered: {
            if (translateProc.running) return;
            const lines = translateProc.buffer.split("\n");
            const output = lines.join("\n").trim();
            if (output.length > 0) {
                root.translatedText = output;
                root.failed = false;
            } else {
                root.translatedText = "";
                root.failed = true;
            }
        }
    }

    function refreshEngine() {
        getLanguagesProc.bufferList = [];
        getLanguagesProc.running = true;
    }

    Process {
        id: getLanguagesProc
        environment: ({ "VOID_TRANSLATE_DIR": root.dataDir })
        command: ["bash", "-c", "[ -x \"$0\" ] && \"$0\" \"$1\" list", root.python, root.script]
        property list<string> bufferList: []
        running: true
        stdout: SplitParser {
            onRead: data => {
                if (data.trim().length > 0) getLanguagesProc.bufferList.push(data.trim());
            }
        }
        onExited: (exitCode, exitStatus) => {
            const names = { "auto": Translation.tr("Detect language") };
            const codes = [];
            for (const line of getLanguagesProc.bufferList) {
                const [code, name] = line.split("\t");
                if (!code || !name) continue;
                names[code] = name;
                codes.push(code);
            }
            codes.sort((a, b) => names[a].localeCompare(names[b]));
            root.languageNames = names;
            root.languages = codes.length > 0 ? ["auto"].concat(codes) : [];
            root.engineReady = exitCode === 0 && codes.length > 0;
            root.engineChecked = true;
            getLanguagesProc.bufferList = [];
            if (root.engineReady) translateTimer.restart();
        }
    }

    function languageLabel(code) {
        const name = root.languageNames[code];
        return name ? (code === "auto" ? name : name + " (" + code + ")") : code;
    }

    // Short name for the buttons (the list in the dialog keeps the code to tell packs apart)
    function languageName(code) {
        return root.languageNames[code] ?? code;
    }

    function labelToCode(label) {
        const m = /\(([^()]+)\)$/.exec(label);
        if (m) return m[1];
        return root.languages.find(c => root.languageLabel(c) === label) ?? label;
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: root.padding
        }
        spacing: 10

        TextCanvas {
            id: inputCanvas
            Layout.fillWidth: true
            isInput: true
            containerColor: ColorUtils.transparentize(Appearance.colors.colSecondaryContainer, 0.8)
            placeholderText: Translation.tr("Enter text to translate...")
            onInputTextChanged: {
                translateTimer.restart();
            }
            GroupButton {
                id: pasteButton
                baseWidth: height
                buttonRadius: Appearance.rounding.small
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    iconSize: Appearance.font.pixelSize.larger
                    text: "content_paste"
                    color: deleteButton.enabled ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                }
                onClicked: {
                    root.inputField.text = Quickshell.clipboardText
                }
            }
            GroupButton {
                id: deleteButton
                baseWidth: height
                buttonRadius: Appearance.rounding.small
                enabled: inputCanvas.inputTextArea.text.length > 0
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    iconSize: Appearance.font.pixelSize.larger
                    text: "close"
                    color: deleteButton.enabled ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                }
                onClicked: {
                    root.inputField.text = ""
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 20

            Item { Layout.fillWidth: true }

            LanguageSelectorButton {
                id: sourceLanguageButton
                displayText: root.languageName(root.sourceLanguage)
                buttonColor: Appearance.colors.colSecondaryContainer
                onClicked: root.showLanguageSelectorDialog(false)
            }

            GroupButton {
                id: swapButton
                Layout.preferredWidth: height
                colBackground: Appearance.colors.colTertiaryContainer
                colBackgroundHover: Appearance.colors.colTertiaryContainerHover
                buttonRadius: Appearance.rounding.full
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    iconSize: Appearance.font.pixelSize.larger
                    text: "autorenew"
                    color: Appearance.colors.colOnLayer1
                }
                onClicked: root.swapLanguages()
            }

            LanguageSelectorButton {
                id: targetLanguageButton
                displayText: root.languageName(root.targetLanguage)
                buttonColor: Appearance.colors.colPrimaryContainer
                onClicked: root.showLanguageSelectorDialog(true)
            }

            Item { Layout.fillWidth: true }
        }

        TextCanvas {
            id: outputCanvas
            Layout.fillWidth: true
            isInput: false
            containerColor: ColorUtils.transparentize(Appearance.colors.colPrimaryContainer, 0.8)
            placeholderText: root.failed ? Translation.tr("Translation failed. Try a language pair you have installed.")
                : translateProc.running ? Translation.tr("Translating...")
                : Translation.tr("Translation goes here...")
            property bool hasTranslation: (root.translatedText.trim().length > 0)
            text: hasTranslation ? root.translatedText : ""
            GroupButton {
                id: copyButton
                baseWidth: height
                buttonRadius: Appearance.rounding.small
                enabled: outputCanvas.displayedText.trim().length > 0
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    iconSize: Appearance.font.pixelSize.larger
                    text: "content_copy"
                    color: copyButton.enabled ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                }
                onClicked: {
                    Quickshell.clipboardText = outputCanvas.displayedText
                }
            }
            GroupButton {
                id: searchButton
                baseWidth: height
                buttonRadius: Appearance.rounding.small
                enabled: outputCanvas.displayedText.trim().length > 0
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    iconSize: Appearance.font.pixelSize.larger
                    text: "travel_explore"
                    color: searchButton.enabled ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                }
                onClicked: {
                    let url = Config.options.search.engineBaseUrl + outputCanvas.displayedText;
                    for (let site of Config.options.search.excludedSites) {
                        url += ` -site:${site}`;
                    }
                    Qt.openUrlExternally(url);
                }
            }
        }
    }

    // Shown until the offline engine is installed
    Rectangle {
        anchors.fill: parent
        visible: root.engineChecked && !root.engineReady
        color: Appearance.m3colors.m3surfaceContainerLow
        radius: Appearance.rounding.normal
        z: 5
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - 48
            spacing: 14
            MaterialSymbol {
                Layout.alignment: Qt.AlignHCenter
                text: "translate"
                iconSize: 48
                color: Appearance.colors.colPrimary
            }
            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.larger
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
                text: Translation.tr("Offline translator not installed")
            }
            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                color: Appearance.colors.colSubtext
                text: Translation.tr("Translates on this PC with no internet: your text never leaves the computer. The setup downloads the language packs once (about 150 MB for the engine plus roughly 80 MB per translation direction) into your user folder and needs no sudo.")
            }
            RippleButtonWithIcon {
                Layout.alignment: Qt.AlignHCenter
                materialIcon: "download"
                mainText: Translation.tr("Install (Brazilian Portuguese)")
                onClicked: Quickshell.execDetached(["kitty", "--hold", "bash", root.setupScript, "pb"])
            }
            RippleButtonWithIcon {
                Layout.alignment: Qt.AlignHCenter
                materialIcon: "refresh"
                mainText: Translation.tr("Check again")
                onClicked: root.refreshEngine()
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.showLanguageSelector
        visible: root.showLanguageSelector
        z: 9999
        sourceComponent: SelectionDialog {
            id: languageSelectorDialog
            titleText: Translation.tr("Select Language")
            items: root.languages.filter(c => root.languageSelectorTarget ? c !== "auto" : true).map(c => root.languageLabel(c))
            defaultChoice: root.languageLabel(root.languageSelectorTarget ? root.targetLanguage : root.sourceLanguage)
            onCanceled: () => {
                root.showLanguageSelector = false;
            }
            onSelected: (result) => {
                root.showLanguageSelector = false;
                if (!result || result.length === 0) return;
                const code = root.labelToCode(result);
                if (root.languageSelectorTarget) {
                    root.targetLanguage = code;
                    Config.options.language.translator.targetLanguage = code;
                } else {
                    root.sourceLanguage = code;
                    Config.options.language.translator.sourceLanguage = code;
                }
                translateTimer.restart();
            }
        }
    }
}