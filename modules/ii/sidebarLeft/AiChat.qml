import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarLeft.aiChat
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io

Item {
    id: root
    property real padding: 4
    property var inputField: messageInputField
    property string commandPrefix: "/"

    property var suggestionQuery: ""
    property var suggestionList: []

    Component.onCompleted: {
        Ai.refreshLocalModels();
    }

    onFocusChanged: focus => {
        if (focus) {
            root.inputField.forceActiveFocus();
        }
    }

    readonly property bool anyPopupOpen: modelPicker.open || ollamaPanel.open || toolsPicker.open || tempPicker.open || promptPicker.open || savePicker.open || loadPicker.open
    function closePopups() {
        modelPicker.close();
        ollamaPanel.close();
        toolsPicker.close();
        tempPicker.close();
        promptPicker.close();
        savePicker.close();
        loadPicker.close();
        root.inputField.forceActiveFocus();
    }

    // Chat name without folder / extension, for the pickers
    function chatNameFromPath(path) {
        return FileUtils.trimFileExt(FileUtils.fileNameForPath(path)).trim();
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape && root.anyPopupOpen) {
            root.closePopups();
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Escape && catalogPage.open) {
            catalogPage.close();
            event.accepted = true;
            return;
        }
        if (!root.anyPopupOpen && !catalogPage.open) messageInputField.forceActiveFocus();
        if (event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageUp) {
                messageListView.contentY = Math.max(0, messageListView.contentY - messageListView.height / 2);
                event.accepted = true;
            } else if (event.key === Qt.Key_PageDown) {
                messageListView.contentY = Math.min(messageListView.contentHeight - messageListView.height / 2, messageListView.contentY + messageListView.height / 2);
                event.accepted = true;
            }
        }
        if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_O) {
            Ai.clearMessages();
        }
    }

    property var allCommands: [
        {
            name: "attach",
            description: Translation.tr("Attach an image / file"),
            execute: args => {
                Ai.attachFile(args.join(" ").trim());
            }
        },
        {
            name: "model",
            description: Translation.tr("Choose model"),
            execute: args => {
                Ai.setModel(args[0]);
            }
        },
        {
            name: "tool",
            description: Translation.tr("Set the tool to use for the model."),
            execute: args => {
                // console.log(args)
                if (args.length == 0 || args[0] == "get") {
                    Ai.addMessage(Translation.tr("Usage: %1tool TOOL_NAME").arg(root.commandPrefix), Ai.interfaceRole);
                } else {
                    const tool = args[0];
                    const switched = Ai.setTool(tool);
                    if (switched) {
                        Ai.addMessage(Translation.tr("Tool set to: %1").arg(tool), Ai.interfaceRole);
                    }
                }
            }
        },
        {
            name: "prompt",
            description: Translation.tr("Set the system prompt for the model."),
            execute: args => {
                if (args.length === 0 || args[0] === "get") {
                    Ai.printPrompt();
                    return;
                }
                Ai.loadPrompt(args.join(" ").trim());
            }
        },
        {
            name: "save",
            description: Translation.tr("Save chat"),
            execute: args => {
                const joinedArgs = args.join(" ");
                if (joinedArgs.trim().length == 0) {
                    Ai.addMessage(Translation.tr("Usage: %1save CHAT_NAME").arg(root.commandPrefix), Ai.interfaceRole);
                    return;
                }
                Ai.saveChat(joinedArgs);
            }
        },
        {
            name: "load",
            description: Translation.tr("Load chat"),
            execute: args => {
                const joinedArgs = args.join(" ");
                if (joinedArgs.trim().length == 0) {
                    Ai.addMessage(Translation.tr("Usage: %1load CHAT_NAME").arg(root.commandPrefix), Ai.interfaceRole);
                    return;
                }
                Ai.loadChat(joinedArgs);
            }
        },
        {
            name: "clear",
            description: Translation.tr("Clear chat history"),
            execute: () => {
                Ai.clearMessages();
            }
        },
        {
            name: "refresh",
            description: Translation.tr("Refresh local models (Ollama, vLLM)"),
            execute: () => {
                Ai.refreshLocalModels();
                Ai.addMessage(Translation.tr("Refreshing local models..."), Ai.interfaceRole);
            }
        },
        {
            name: "temp",
            description: Translation.tr("Set temperature (randomness) of the model. Values range between 0 and 2. Default is 0.5."),
            execute: args => {
                // console.log(args)
                if (args.length == 0 || args[0] == "get") {
                    Ai.printTemperature();
                } else {
                    const temp = parseFloat(args[0]);
                    Ai.setTemperature(temp);
                }
            }
        },
        {
            name: "test",
            description: Translation.tr("Markdown test"),
            execute: () => {
                Ai.addMessage(`
<think>
A longer think block to test revealing animation
OwO wem ipsum dowo sit amet, consekituwet awipiscing ewit, sed do eiuwsmod tempow inwididunt ut wabowe et dowo mawa. Ut enim ad minim weniam, quis nostwud exeucitation uwuwamcow bowowis nisi ut awiquip ex ea commowo consequat. Duuis aute iwuwe dowo in wepwependewit in wowuptate velit esse ciwwum dowo eu fugiat nuwa pawiatuw. Excepteuw sint occaecat cupidatat non pwowoident, sunt in cuwpa qui officia desewunt mowit anim id est wabowum. Meouw! >w<
Mowe uwu wem ipsum!
</think>
## ✏️ Markdown test
### Formatting

- *Italic*, \`Monospace\`, **Bold**, [Link](https://example.com)
- Arch lincox icon <img src="${Quickshell.shellPath("assets/icons/arch-symbolic.svg")}" height="${Appearance.font.pixelSize.small}"/>

### Table

Quickshell vs AGS/Astal

|                          | Quickshell       | AGS/Astal         |
|--------------------------|------------------|-------------------|
| UI Toolkit               | Qt               | Gtk3/Gtk4         |
| Language                 | QML              | Js/Ts/Lua         |
| Reactivity               | Implied          | Needs declaration |
| Widget placement         | Mildly difficult | More intuitive    |
| Bluetooth & Wifi support | ❌               | ✅                |
| No-delay keybinds        | ✅               | ❌                |
| Development              | New APIs         | New syntax        |

### Code block

Just a hello world...

\`\`\`cpp
#include <bits/stdc++.h>
// This is intentionally very long to test scrolling
const std::string GREETING = \"UwU\";
int main(int argc, char* argv[]) {
    std::cout << GREETING;
}
\`\`\`

### LaTeX


Inline w/ dollar signs: $\\frac{1}{2} = \\frac{2}{4}$

Inline w/ double dollar signs: $$\\int_0^\\infty e^{-x^2} dx = \\frac{\\sqrt{\\pi}}{2}$$

Inline w/ backslash and square brackets \\[\\int_0^\\infty \\frac{1}{x^2} dx = \\infty\\]

Inline w/ backslash and round brackets \\(e^{i\\pi} + 1 = 0\\)
`, Ai.interfaceRole);
            }
        },
    ]

    function handleInput(inputText) {
        if (inputText.startsWith(root.commandPrefix)) {
            // Handle special commands
            const command = inputText.split(" ")[0].substring(1);
            const args = inputText.split(" ").slice(1);
            const commandObj = root.allCommands.find(cmd => cmd.name === `${command}`);
            if (commandObj) {
                commandObj.execute(args);
            } else {
                Ai.addMessage(Translation.tr("Unknown command: ") + command, Ai.interfaceRole);
            }
        } else {
            Ai.sendUserMessage(inputText);
        }

        // Always scroll to bottom when user sends a message
        messageListView.positionViewAtEnd();
    }

    Process {
        id: decodeImageAndAttachProc
        property string imageDecodePath: Directories.cliphistDecode
        property string imageDecodeFileName: "image"
        property string imageDecodeFilePath: `${imageDecodePath}/${imageDecodeFileName}`
        function handleEntry(entry: string) {
            imageDecodeFileName = parseInt(entry.match(/^(\d+)\t/)[1]);
            decodeImageAndAttachProc.exec(["bash", "-c", `[ -f ${imageDecodeFilePath} ] || echo '${StringUtils.shellSingleQuoteEscape(entry)}' | ${Cliphist.cliphistBinary} decode > '${imageDecodeFilePath}'`]);
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                Ai.attachFile(imageDecodeFilePath);
            } else {
                console.error("[AiChat] Failed to decode image in clipboard content");
            }
        }
    }

    // Attach button: native file dialog (kdialog), the chosen path goes to Ai.attachFile
    Process {
        id: attachPickerProc
        stdout: StdioCollector {
            id: attachPickerOut
        }
        onExited: (exitCode, exitStatus) => {
            const path = attachPickerOut.text.trim();
            if (exitCode === 0 && path.length > 0) Ai.attachFile(path);
            root.inputField.forceActiveFocus();
        }
    }
    function pickFileToAttach() {
        attachPickerProc.exec(["kdialog", "--title", Translation.tr("Attach an image / file"), "--getopenfilename", Quickshell.env("HOME")]);
    }

    component StatusItem: MouseArea {
        id: statusItem
        property string icon
        property string statusText
        property string description
        property bool clickable: false
        property real maxTextWidth: -1
        signal activated()
        hoverEnabled: true
        cursorShape: clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (clickable) statusItem.activated()
        implicitHeight: statusItemRowLayout.implicitHeight
        implicitWidth: statusItemRowLayout.implicitWidth

        RowLayout {
            id: statusItemRowLayout
            spacing: 5
            MaterialSymbol {
                Layout.alignment: Qt.AlignVCenter
                text: statusItem.icon
                iconSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colSubtext
            }
            StyledText {
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: statusItem.maxTextWidth > 0 ? statusItem.maxTextWidth : implicitWidth
                font.pixelSize: Appearance.font.pixelSize.small
                text: statusItem.statusText
                elide: Text.ElideRight
                color: statusItem.clickable ? Appearance.colors.colOnLayer2 : Appearance.colors.colSubtext
                animateChange: true
            }
            MaterialSymbol {
                visible: statusItem.clickable
                Layout.alignment: Qt.AlignVCenter
                text: "expand_more"
                iconSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colSubtext
            }
        }

        StyledToolTip {
            text: statusItem.description
            extraVisibleCondition: false
            alternativeVisibleCondition: statusItem.containsMouse
        }
    }

    component StatusSeparator: Rectangle {
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: 4
        implicitHeight: 4
        radius: implicitWidth / 2
        color: Appearance.colors.colOutlineVariant
    }

    ColumnLayout {
        id: columnLayout
        anchors {
            fill: parent
            margins: root.padding
        }
        spacing: root.padding

        Item {
            id: messagesArea
            // Messages
            Layout.fillWidth: true
            Layout.fillHeight: true
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: messagesArea.width
                    height: messagesArea.height
                    radius: Appearance.rounding.small
                }
            }

            StyledRectangularShadow {
                z: 1
                target: statusBg
                opacity: messageListView.atYBeginning ? 0 : 1
                visible: opacity > 0
                Behavior on opacity {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }
            Rectangle {
                id: statusBg
                z: 2
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    top: parent.top
                    topMargin: 0
                }
                implicitWidth: statusRowLayout.implicitWidth + 14 * 2
                implicitHeight: Math.max(statusRowLayout.implicitHeight, 38)
                radius: Appearance.rounding.normal - root.padding
                color: messageListView.atYBeginning ? Appearance.colors.colLayer2 : Appearance.colors.colLayer2Base
                Behavior on color {
                    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                }
                RowLayout {
                    id: statusRowLayout
                    anchors.centerIn: parent
                    spacing: 12

                    StatusItem {
                        clickable: true
                        maxTextWidth: 190
                        icon: Ai.modelList.length > 0 ? "neurology" : "cloud_off"
                        statusText: Ai.modelList.length > 0 ? Ai.getModel().name : Translation.tr("Choose model")
                        description: Ai.modelList.length > 0
                            ? Translation.tr("Local models only (Ollama / vLLM)\nClick to choose the model")
                            : Translation.tr("No local model found\nInstall Ollama, pull a model, then rescan")
                        onActivated: {
                            root.closePopups();
                            modelPicker.show();
                        }
                    }
                    StatusSeparator {}
                    StatusItem {
                        clickable: true
                        icon: "device_thermostat"
                        statusText: Ai.temperature.toFixed(1)
                        description: Translation.tr("Temperature (randomness)\nClick to change it")
                        onActivated: {
                            root.closePopups();
                            tempPicker.show();
                        }
                    }
                    StatusSeparator {
                        visible: Ai.tokenCount.total > 0
                    }
                    StatusItem {
                        visible: Ai.tokenCount.total > 0
                        icon: "token"
                        statusText: Ai.tokenCount.total
                        description: Translation.tr("Total token count\nInput: %1\nOutput: %2").arg(Ai.tokenCount.input).arg(Ai.tokenCount.output)
                    }
                }
            }

            ScrollEdgeFade {
                z: 1
                target: messageListView
                vertical: true
            }

            StyledListView { // Message list
                id: messageListView
                z: 0
                anchors.fill: parent
                spacing: 10
                popin: false
                topMargin: statusBg.implicitHeight + statusBg.anchors.topMargin * 2

                touchpadScrollFactor: Config.options.interactions.scrolling.touchpadScrollFactor * 1.4

                property int lastResponseLength: 0
                onContentHeightChanged: {
                    if (atYEnd)
                        Qt.callLater(positionViewAtEnd);
                }
                onCountChanged: {
                    // Auto-scroll when new messages are added
                    if (atYEnd)
                        Qt.callLater(positionViewAtEnd);
                }

                add: null // Prevent function calls from being janky

                model: ScriptModel {
                    values: Ai.messageIDs.filter(id => {
                        const message = Ai.messageByID[id];
                        return message?.visibleToUser ?? true;
                    })
                }
                delegate: AiMessage {
                    required property var modelData
                    required property int index
                    messageIndex: index
                    messageData: {
                        Ai.messageByID[modelData];
                    }
                    messageInputField: root.inputField
                }
            }

            PagePlaceholder {
                z: 2
                shown: Ai.messageIDs.length === 0
                icon: "neurology"
                title: Translation.tr("Large language models")
                description: Translation.tr("Local models only (Ollama / vLLM)\nClick the model name above to choose\n/refresh to rescan\n\nCtrl+O to expand sidebar\nCtrl+P to pin sidebar\nCtrl+D to detach sidebar")
                descriptionHorizontalAlignment: Text.AlignHCenter
                shape: MaterialShape.Shape.PixelCircle
            }

            ScrollToBottomButton {
                z: 3
                target: messageListView
            }
        }

        RowLayout { // Action buttons (same as the /commands)
            id: actionToolbar
            Layout.fillWidth: true
            Layout.minimumWidth: 0 // never push the chat wider than the sidebar: shrink the labels instead
            spacing: 4

            // Narrow sidebar: first "Clear" keeps only its icon, then every button does
            readonly property real fullWidth: attachBtn.fullWidth + promptBtn.fullWidth + saveBtn.fullWidth + loadBtn.fullWidth + clearBtn.fullWidth + 5 * spacing
            readonly property bool clearCompact: width < fullWidth
            readonly property bool allCompact: width < fullWidth - clearBtn.fullWidth + clearBtn.compactWidth

            AiToolbarButton {
                id: attachBtn
                showLabel: !actionToolbar.allCompact
                symbol: "attach_file"
                label: Translation.tr("Attach")
                tooltipText: Translation.tr("Attach an image / file")
                toggled: Ai.pendingFilePath.length > 0
                onClicked: {
                    root.closePopups();
                    root.pickFileToAttach();
                }
            }
            AiToolbarButton {
                id: promptBtn
                showLabel: !actionToolbar.allCompact
                symbol: "description"
                label: Translation.tr("Prompt")
                tooltipText: Translation.tr("Choose the system prompt")
                onClicked: {
                    root.closePopups();
                    promptPicker.show();
                }
            }
            AiToolbarButton {
                id: saveBtn
                showLabel: !actionToolbar.allCompact
                symbol: "save"
                label: Translation.tr("Save")
                tooltipText: Translation.tr("Save this chat")
                onClicked: {
                    root.closePopups();
                    savePicker.inputText = "";
                    savePicker.show();
                }
            }
            AiToolbarButton {
                id: loadBtn
                showLabel: !actionToolbar.allCompact
                symbol: "folder_open"
                label: Translation.tr("Load")
                tooltipText: Translation.tr("Load a saved chat")
                onClicked: {
                    root.closePopups();
                    loadPicker.show();
                }
            }
            Item {
                Layout.fillWidth: true
            }
            AiToolbarButton {
                id: clearBtn
                showLabel: !actionToolbar.clearCompact
                symbol: "delete_sweep"
                label: Translation.tr("Clear")
                tooltipText: Translation.tr("Clear chat history")
                enabled: Ai.messageIDs.length > 0
                onClicked: Ai.clearMessages()
            }
        }

        DescriptionBox {
            text: root.suggestionList[suggestions.selectedIndex]?.description ?? ""
            showArrows: root.suggestionList.length > 1
        }

        FlowButtonGroup { // Suggestions
            id: suggestions
            visible: root.suggestionList.length > 0 && messageInputField.text.length > 0
            property int selectedIndex: 0
            Layout.fillWidth: true
            spacing: 5

            Repeater {
                id: suggestionRepeater
                model: {
                    suggestions.selectedIndex = 0;
                    return root.suggestionList.slice(0, 10);
                }
                delegate: ApiCommandButton {
                    id: commandButton
                    colBackground: suggestions.selectedIndex === index ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colSecondaryContainer
                    bounce: false
                    contentItem: StyledText {
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.m3colors.m3onSurface
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.displayName ?? modelData.name
                    }

                    onHoveredChanged: {
                        if (commandButton.hovered) {
                            suggestions.selectedIndex = index;
                        }
                    }
                    onClicked: {
                        suggestions.acceptSuggestion(modelData.name);
                    }
                }
            }

            function acceptSuggestion(word) {
                const words = messageInputField.text.trim().split(/\s+/);
                if (words.length > 0) {
                    words[words.length - 1] = word;
                } else {
                    words.push(word);
                }
                const updatedText = words.join(" ") + " ";
                messageInputField.text = updatedText;
                messageInputField.cursorPosition = messageInputField.text.length;
                messageInputField.forceActiveFocus();
            }

            function acceptSelectedWord() {
                if (suggestions.selectedIndex >= 0 && suggestions.selectedIndex < suggestionRepeater.count) {
                    const word = root.suggestionList[suggestions.selectedIndex].name;
                    suggestions.acceptSuggestion(word);
                }
            }
        }

        Rectangle { // Input area
            id: inputWrapper
            property real spacing: 5
            Layout.fillWidth: true
            radius: Appearance.rounding.normal - root.padding
            color: Appearance.colors.colLayer2
            implicitHeight: Math.max(inputFieldRowLayout.implicitHeight + inputFieldRowLayout.anchors.topMargin + commandButtonsRow.implicitHeight + commandButtonsRow.anchors.bottomMargin + spacing, 45) + (attachedFileIndicator.implicitHeight + spacing + attachedFileIndicator.anchors.topMargin)
            clip: true

            Behavior on implicitHeight {
                animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
            }

            AttachedFileIndicator {
                id: attachedFileIndicator
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: visible ? 5 : 0
                }
                filePath: Ai.pendingFilePath
                warnNoVision: !Ai.currentModelSupportsVision
                warnNoVisionText: Translation.tr("%1 can't see images. Pick a model with the Vision badge or remove the attachment.").arg(Ai.getModel().name)
                onRemove: Ai.attachFile("")
            }

            RowLayout { // Input field and send button
                id: inputFieldRowLayout
                anchors {
                    bottom: commandButtonsRow.top
                    left: parent.left
                    right: parent.right
                    bottomMargin: 5
                }
                spacing: 0

                ScrollView {
                    id: inputScrollView
                    property TouchpadScrollArea _touchpadScroll: TouchpadScrollArea { flickable: inputScrollView.contentItem }
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(root.height * 3/5, messageInputField.height)
                    clip: true
                    ScrollBar.vertical.policy: ScrollBar.AsNeeded

                    StyledTextArea { // The actual TextArea (inside ScrollView to enable scrolling)
                        id: messageInputField
                        anchors.fill: parent
                        wrapMode: TextArea.Wrap
                        padding: 10
                        color: activeFocus ? Appearance.m3colors.m3onSurface : Appearance.m3colors.m3onSurfaceVariant
                        placeholderText: Translation.tr('Message the model... "%1" for commands').arg(root.commandPrefix)

                        background: null

                        onTextChanged: {
                            // Handle suggestions
                            if (messageInputField.text.length === 0) {
                                root.suggestionQuery = "";
                                root.suggestionList = [];
                                return;
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}model`)) {
                                root.suggestionQuery = messageInputField.text.split(" ")[1] ?? "";
                                const modelResults = Fuzzy.go(root.suggestionQuery, Ai.modelList.map(model => {
                                    return {
                                        name: Fuzzy.prepare(model),
                                        obj: model
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = modelResults.map(model => {
                                    return {
                                        name: `${messageInputField.text.trim().split(" ").length == 1 ? (root.commandPrefix + "model ") : ""}${model.target}`,
                                        displayName: `${Ai.models[model.target].name}`,
                                        description: `${Ai.models[model.target].description}`
                                    };
                                });
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}prompt`)) {
                                root.suggestionQuery = messageInputField.text.split(" ")[1] ?? "";
                                const promptFileResults = Fuzzy.go(root.suggestionQuery, Ai.promptFiles.map(file => {
                                    return {
                                        name: Fuzzy.prepare(file),
                                        obj: file
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = promptFileResults.map(file => {
                                    return {
                                        name: `${messageInputField.text.trim().split(" ").length == 1 ? (root.commandPrefix + "prompt ") : ""}${file.target}`,
                                        displayName: `${FileUtils.trimFileExt(FileUtils.fileNameForPath(file.target))}`,
                                        description: Translation.tr("Load prompt from %1").arg(file.target)
                                    };
                                });
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}save`)) {
                                root.suggestionQuery = messageInputField.text.split(" ")[1] ?? "";
                                const promptFileResults = Fuzzy.go(root.suggestionQuery, Ai.savedChats.map(file => {
                                    return {
                                        name: Fuzzy.prepare(file),
                                        obj: file
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = promptFileResults.map(file => {
                                    const chatName = FileUtils.trimFileExt(FileUtils.fileNameForPath(file.target)).trim();
                                    return {
                                        name: `${messageInputField.text.trim().split(" ").length == 1 ? (root.commandPrefix + "save ") : ""}${chatName}`,
                                        displayName: `${chatName}`,
                                        description: Translation.tr("Save chat to %1").arg(chatName)
                                    };
                                });
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}load`)) {
                                root.suggestionQuery = messageInputField.text.split(" ")[1] ?? "";
                                const promptFileResults = Fuzzy.go(root.suggestionQuery, Ai.savedChats.map(file => {
                                    return {
                                        name: Fuzzy.prepare(file),
                                        obj: file
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = promptFileResults.map(file => {
                                    const chatName = FileUtils.trimFileExt(FileUtils.fileNameForPath(file.target)).trim();
                                    return {
                                        name: `${messageInputField.text.trim().split(" ").length == 1 ? (root.commandPrefix + "load ") : ""}${chatName}`,
                                        displayName: `${chatName}`,
                                        description: Translation.tr(`Load chat from %1`).arg(file.target)
                                    };
                                });
                            } else if (messageInputField.text.startsWith(`${root.commandPrefix}tool`)) {
                                root.suggestionQuery = messageInputField.text.split(" ")[1] ?? "";
                                const toolResults = Fuzzy.go(root.suggestionQuery, Ai.availableTools.map(tool => {
                                    return {
                                        name: Fuzzy.prepare(tool),
                                        obj: tool
                                    };
                                }), {
                                    all: true,
                                    key: "name"
                                });
                                root.suggestionList = toolResults.map(tool => {
                                    const toolName = tool.target;
                                    return {
                                        name: `${messageInputField.text.trim().split(" ").length == 1 ? (root.commandPrefix + "tool ") : ""}${tool.target}`,
                                        displayName: toolName,
                                        description: Ai.toolDescriptions[toolName]
                                    };
                                });
                            } else if (messageInputField.text.startsWith(root.commandPrefix)) {
                                root.suggestionQuery = messageInputField.text;
                                root.suggestionList = root.allCommands.filter(cmd => cmd.name.startsWith(messageInputField.text.substring(1))).map(cmd => {
                                    return {
                                        name: `${root.commandPrefix}${cmd.name}`,
                                        description: `${cmd.description}`
                                    };
                                });
                            }
                        }

                        function accept() {
                            root.handleInput(text);
                            text = "";
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Tab) {
                                suggestions.acceptSelectedWord();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up && suggestions.visible) {
                                suggestions.selectedIndex = Math.max(0, suggestions.selectedIndex - 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down && suggestions.visible) {
                                suggestions.selectedIndex = Math.min(root.suggestionList.length - 1, suggestions.selectedIndex + 1);
                                event.accepted = true;
                            } else if ((event.key === Qt.Key_Enter || event.key === Qt.Key_Return)) {
                                if (event.modifiers & Qt.ShiftModifier) {
                                    // Insert newline
                                    messageInputField.insert(messageInputField.cursorPosition, "\n");
                                    event.accepted = true;
                                } else {
                                    // Accept text
                                    const inputText = messageInputField.text;
                                    messageInputField.clear();
                                    root.handleInput(inputText);
                                    event.accepted = true;
                                }
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                                // Intercept Ctrl+V to handle image/file pasting
                                if (event.modifiers & Qt.ShiftModifier) {
                                    // Let Shift+Ctrl+V = plain paste
                                    messageInputField.text += Quickshell.clipboardText;
                                    event.accepted = true;
                                    return;
                                }
                                // Try image paste first
                                const currentClipboardEntry = Cliphist.entries[0];
                                const cleanCliphistEntry = StringUtils.cleanCliphistEntry(currentClipboardEntry);
                                if (/^\d+\t\[\[.*binary data.*\d+x\d+.*\]\]$/.test(currentClipboardEntry)) {
                                    // First entry = currently copied entry = image?
                                    decodeImageAndAttachProc.handleEntry(currentClipboardEntry);
                                    event.accepted = true;
                                    return;
                                } else if (cleanCliphistEntry.startsWith("file://")) {
                                    // First entry = currently copied entry = image?
                                    const fileName = decodeURIComponent(cleanCliphistEntry);
                                    Ai.attachFile(fileName);
                                    event.accepted = true;
                                    return;
                                }
                                event.accepted = false; // No image, let text pasting proceed
                            } else if (event.key === Qt.Key_Escape) {
                                // Esc to detach file
                                if (Ai.pendingFilePath.length > 0) {
                                    Ai.attachFile("");
                                    event.accepted = true;
                                } else {
                                    event.accepted = false;
                                }
                            }
                        }
                    }
                }
                RippleButton { // Send button
                    id: sendButton
                    Layout.alignment: Qt.AlignBottom
                    Layout.rightMargin: 5
                    implicitWidth: 40
                    implicitHeight: 40
                    buttonRadius: Appearance.rounding.small
                    enabled: messageInputField.text.length > 0
                    toggled: enabled

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: sendButton.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            const inputText = messageInputField.text;
                            root.handleInput(inputText);
                            messageInputField.clear();
                        }
                    }

                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        iconSize: 22
                        color: sendButton.enabled ? Appearance.m3colors.m3onPrimary : Appearance.colors.colOnLayer2Disabled
                        text: "arrow_upward"
                    }
                }
            }

            RowLayout { // Controls
                id: commandButtonsRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                anchors.leftMargin: 10
                anchors.rightMargin: 5
                spacing: 4

                property var commandsShown: [
                    {
                        name: "",
                        sendDirectly: false,
                        dontAddSpace: true
                    },
                ]

                component InputChip: RippleButton {
                    id: chip
                    property string symbol
                    property string label
                    property string tooltipText
                    property bool showChevron: false
                    property color symbolColor: chip.toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.m3colors.m3onSurface
                    implicitHeight: 28
                    // No vertical padding: the icon is taller than the padded area, which pushed
                    // the content a few pixels below the center of the chip
                    topPadding: 0
                    bottomPadding: 0
                    implicitWidth: Math.min(chipRow.implicitWidth + 16, 210)
                    buttonRadius: Appearance.rounding.small
                    colBackground: "transparent"
                    colBackgroundHover: Appearance.colors.colLayer2Hover
                    colBackgroundToggled: Appearance.colors.colSecondaryContainer
                    colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                    contentItem: RowLayout {
                        id: chipRow
                        spacing: 4
                        MaterialSymbol {
                            Layout.alignment: Qt.AlignVCenter
                            text: chip.symbol
                            iconSize: Appearance.font.pixelSize.larger
                            color: chip.symbolColor
                        }
                        StyledText {
                            Layout.alignment: Qt.AlignVCenter
                            Layout.bottomMargin: 2 // font metrics: caps sit ~1px low without it
                            Layout.fillWidth: true
                            text: chip.label
                            elide: Text.ElideRight
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: chip.toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.m3colors.m3onSurface
                        }
                        MaterialSymbol {
                            visible: chip.showChevron
                            Layout.alignment: Qt.AlignVCenter
                            text: "expand_more"
                            iconSize: Appearance.font.pixelSize.larger
                            color: Appearance.colors.colSubtext
                        }
                    }
                    StyledToolTip {
                        text: chip.tooltipText
                    }
                }

                InputChip { // Model: opens the picker
                    symbol: "api"
                    label: Ai.getModel().name
                    showChevron: true
                    tooltipText: Translation.tr("Current model: %1\nClick to choose another").arg(Ai.getModel().name)
                    onClicked: {
                        root.closePopups();
                        modelPicker.show();
                    }
                }

                InputChip { // Functions: opens the menu (right click = quick on/off)
                    readonly property bool isOn: Ai.currentTool === "functions"
                    readonly property bool unsupported: isOn && !Ai.currentModelSupportsTools
                    symbol: unsupported ? "warning" : "service_toolbox"
                    symbolColor: unsupported ? Appearance.colors.colError : (toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.m3colors.m3onSurface)
                    label: !isOn ? Translation.tr("Functions off")
                        : unsupported ? Translation.tr("Functions")
                        : Ai.functionsEnabled < Ai.functionsTotal ? `${Translation.tr("Functions")} ${Ai.functionsEnabled}/${Ai.functionsTotal}`
                        : Translation.tr("Functions")
                    toggled: isOn && !unsupported
                    tooltipText: !isOn ? Translation.tr("Functions are off: plain chat\nClick to choose, right-click to turn on")
                        : unsupported ? Translation.tr("%1 does not support functions, so none are sent\nClick to see why").arg(Ai.getModel().name)
                        : Translation.tr("%1 of %2 functions allowed\nClick to choose, right-click to turn off").arg(Ai.functionsEnabled).arg(Ai.functionsTotal)
                    altAction: () => Ai.setTool(isOn ? "none" : "functions")
                    onClicked: {
                        root.closePopups();
                        toolsPicker.show();
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                ButtonGroup {
                    // Command buttons
                    padding: 0

                    Repeater {
                        // Command buttons
                        model: commandButtonsRow.commandsShown
                        delegate: ApiCommandButton {
                            property string commandRepresentation: `${root.commandPrefix}${modelData.name}`
                            buttonText: commandRepresentation
                            downAction: () => {
                                if (modelData.sendDirectly) {
                                    root.handleInput(commandRepresentation);
                                } else {
                                    messageInputField.text = commandRepresentation + (modelData.dontAddSpace ? "" : " ");
                                    messageInputField.cursorPosition = messageInputField.text.length;
                                    messageInputField.forceActiveFocus();
                                }
                                if (modelData.name === "clear") {
                                    messageInputField.text = "";
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Popups (cards over the chat) ----
    AiModelPicker {
        id: modelPicker
        anchors.fill: parent
        onClosed: root.inputField.forceActiveFocus()
        onManageRequested: {
            modelPicker.close();
            ollamaPanel.show();
        }
        onCatalogRequested: {
            modelPicker.close();
            catalogPage.show();
        }
    }

    AiCatalog {
        id: catalogPage
        anchors.fill: parent
        onClosed: root.inputField.forceActiveFocus()
        onManageRequested: ollamaPanel.show()
    }

    AiOllamaPanel {
        id: ollamaPanel
        anchors.fill: parent
        onClosed: root.inputField.forceActiveFocus()
    }

    AiToolsPicker {
        id: toolsPicker
        anchors.fill: parent
        anchorBottom: true
        bottomReserve: root.height - root.padding - messagesArea.height + 4
        onClosed: root.inputField.forceActiveFocus()
    }

    AiTempPicker {
        id: tempPicker
        anchors.fill: parent
        onClosed: root.inputField.forceActiveFocus()
    }

    AiListPicker {
        id: promptPicker
        anchors.fill: parent
        anchorBottom: true
        bottomReserve: root.height - root.padding - messagesArea.height + 4
        title: Translation.tr("System prompt")
        icon: "description"
        emptyText: Translation.tr("No prompt files found")
        items: Ai.promptFiles.map(path => ({
            id: path,
            title: root.chatNameFromPath(path),
            subtitle: path.startsWith(Directories.defaultAiPrompts) ? Translation.tr("Built in") : Translation.tr("Yours")
        }))
        headerActions: [
            RippleButton {
                implicitWidth: 30
                implicitHeight: 30
                buttonRadius: Appearance.rounding.full
                colBackground: "transparent"
                onClicked: {
                    promptPicker.close();
                    Ai.printPrompt();
                }
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    text: "visibility"
                    iconSize: Appearance.font.pixelSize.larger
                    color: Appearance.colors.colOnLayer3
                }
                StyledToolTip { text: Translation.tr("Show the current system prompt") }
            }
        ]
        onPicked: id => {
            Ai.loadPrompt(id);
            promptPicker.close();
        }
        onClosed: root.inputField.forceActiveFocus()
    }

    AiListPicker {
        id: savePicker
        anchors.fill: parent
        anchorBottom: true
        bottomReserve: root.height - root.padding - messagesArea.height + 4
        title: Translation.tr("Save chat")
        icon: "save"
        inputPlaceholder: Translation.tr("Chat name")
        inputActionText: Translation.tr("Save")
        inputActionIcon: "save"
        emptyText: Translation.tr("No saved chats yet")
        items: Ai.savedChats.map(path => ({
            id: root.chatNameFromPath(path),
            title: root.chatNameFromPath(path),
            subtitle: Translation.tr("Click to overwrite this chat")
        }))
        onPicked: id => savePicker.inputText = id
        onSubmitted: text => {
            Ai.saveChat(text);
            Ai.addMessage(Translation.tr("Chat saved as %1").arg(text), Ai.interfaceRole);
            savePicker.close();
        }
        onClosed: root.inputField.forceActiveFocus()
    }

    AiListPicker {
        id: loadPicker
        anchors.fill: parent
        anchorBottom: true
        bottomReserve: root.height - root.padding - messagesArea.height + 4
        title: Translation.tr("Load chat")
        icon: "folder_open"
        emptyText: Translation.tr("No saved chats yet")
        items: Ai.savedChats.map(path => ({
            id: root.chatNameFromPath(path),
            title: root.chatNameFromPath(path) === "lastSession" ? Translation.tr("Last session") : root.chatNameFromPath(path),
            subtitle: ""
        }))
        onPicked: id => {
            Ai.loadChat(id);
            loadPicker.close();
        }
        onClosed: root.inputField.forceActiveFocus()
    }
}
