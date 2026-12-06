import qs
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: page
    forceWidth: true
    bottomContentPadding: 15
    
    ColumnLayout {
        id: mainLayout 
        Layout.fillWidth: true   
        Layout.fillHeight: true
        spacing: 20

        ContentSection {
            icon: "neurology"
            shape: MaterialShape.Shape.Ghostish
            title: Translation.tr("AI")

            MaterialTextArea {
                Layout.fillWidth: true
                placeholderText: Translation.tr("System prompt")
                text: Config.options.ai.systemPrompt
                wrapMode: TextEdit.Wrap
                onTextChanged: {
                    Qt.callLater(() => {
                        Config.options.ai.systemPrompt = text;
                    });
                }
            }
        }

        ContentSection {
            icon: "cell_tower"
            shape: MaterialShape.Shape.PixelCircle
            title: Translation.tr("Networking")

            MaterialTextArea {
                Layout.fillWidth: true
                placeholderText: Translation.tr("User agent (for services that require it)")
                text: Config.options.networking.userAgent
                wrapMode: TextEdit.Wrap
                onTextChanged: {
                    Config.options.networking.userAgent = text;
                }
            }
        }

        ContentSection {
            icon: "file_open"
            shape: MaterialShape.Shape.Slanted
            title: Translation.tr("Save paths")

            GroupedList {
                ConfigTextArea {
                    id: videoRecordPathField
                    Layout.fillWidth: true
                    fieldWidth: 250
                    buttonIcon: "video_file"
                    text: Translation.tr("Video Recording Path")
                    value: Config.options.screenRecord.savePath
                    onValueChanged: {
                        videoRecordPathDebounceTimer.restart();
                    }

                    Timer {
                        id: videoRecordPathDebounceTimer
                        interval: 600
                        repeat: false
                        onTriggered: {
                            Config.options.screenRecord.savePath = videoRecordPathField.value;
                        }
                    }
                }

                ConfigTextArea {
                    id: screenshotPathField
                    Layout.fillWidth: true
                    fieldWidth: 250
                    buttonIcon: "screenshot_monitor"
                    text: Translation.tr("Screenshot Path (leave empty to just copy)")
                    value: Config.options.screenSnip.savePath
                    onValueChanged: {
                        screenshotPathDebounceTimer.restart();
                    }

                    Timer {
                        id: screenshotPathDebounceTimer
                        interval: 600
                        repeat: false
                        onTriggered: {
                            Config.options.screenSnip.savePath = screenshotPathField.value;
                        }
                    }
                }
            }
        }

        ContentSection {
            icon: "search"
            shape: MaterialShape.Shape.Cookie6Sided
            title: Translation.tr("Search")

            GroupedList {
                ConfigSwitch {
                    text: Translation.tr("Use Levenshtein distance-based algorithm instead of fuzzy")
                    checked: Config.options.search.sloppy
                    onCheckedChanged: {
                        Config.options.search.sloppy = checked;
                    }
                }
                ConfigSwitch {
                    buttonIcon: "preview"
                    text: Translation.tr("Show clipboard preview popups")
                    checked: Config.options.search.clipboardPreviewPopup
                    onCheckedChanged: {
                        Config.options.search.clipboardPreviewPopup = checked;
                    }
                }
                ConfigSwitch {
                    buttonIcon: "folder_open"
                    text: Translation.tr("File search: type / followed by a path or name")
                    checked: Config.options.search.omni.enableFileSearch
                    onCheckedChanged: {
                        Config.options.search.omni.enableFileSearch = checked;
                    }
                    StyledToolTip {
                        text: Translation.tr("Lists folders and files on this PC only. With this on, / also lists files before the launcher actions")
                    }
                }
                ConfigSwitch {
                    buttonIcon: "language"
                    text: Translation.tr("Open typed websites directly (example.com)")
                    checked: Config.options.search.omni.enableDirectUrl
                    onCheckedChanged: {
                        Config.options.search.omni.enableDirectUrl = checked;
                    }
                }
                ConfigSwitch {
                    buttonIcon: "neurology"
                    text: Translation.tr("AI shortcuts (claude, gpt, ai)")
                    checked: Config.options.search.omni.enableAiShortcuts
                    onCheckedChanged: {
                        Config.options.search.omni.enableAiShortcuts = checked;
                    }
                    StyledToolTip {
                        text: Translation.tr("claude or gpt followed by text opens the app with the text in the message box. ai followed by text asks the sidebar chat. Nothing is sent until you press Enter")
                    }
                }
                ConfigSwitch {
                    buttonIcon: "content_paste"
                    text: Translation.tr("Save clipboard history")
                    checked: Config.options.search.saveClipboardHistory
                    onCheckedChanged: {
                        Config.options.search.saveClipboardHistory = checked;
                    }
                }
                RowLayout {
                    id: clipboardClearRow
                    property bool confirming: false
                    spacing: 10
                    Layout.bottomMargin: 6
                    Layout.leftMargin: 5
                    MaterialSymbol {
                        text: "history"
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colOnSecondaryContainer
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Clipboard history: %1 items").arg(Cliphist.entries.length)
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.colors.colOnSecondaryContainer
                    }
                    RippleButtonWithIcon {
                        materialIcon: clipboardClearRow.confirming ? "warning" : "delete_sweep"
                        mainText: clipboardClearRow.confirming ? Translation.tr("Click again to erase everything") : Translation.tr("Clear history")
                        enabled: Cliphist.entries.length > 0 || clipboardClearRow.confirming
                        onClicked: {
                            if (!clipboardClearRow.confirming) {
                                clipboardClearRow.confirming = true;
                                clipboardConfirmTimer.restart();
                            } else {
                                clipboardClearRow.confirming = false;
                                clipboardConfirmTimer.stop();
                                Cliphist.wipe();
                            }
                        }
                    }
                    Timer {
                        id: clipboardConfirmTimer
                        interval: 4000
                        onTriggered: clipboardClearRow.confirming = false
                    }
                }
            }

            ContentSubsection {
                title: Translation.tr("Prefixes")

                GroupedList {
                    ConfigRow {
                        uniform: true
                        ConfigTextArea {
                            Layout.fillWidth: true
                            buttonIcon: "bolt"
                            fieldWidth: 100
                            text: Translation.tr("Action")
                            value: Config.options.search.prefix.action
                            onValueChanged: {
                                Config.options.search.prefix.action = value;
                            }
                        }
                        ConfigTextArea {
                            Layout.fillWidth: true
                            buttonIcon: "content_paste"
                            fieldWidth: 100
                            text: Translation.tr("Clipboard")
                            value: Config.options.search.prefix.clipboard
                            onValueChanged: {
                                Config.options.search.prefix.clipboard = value;
                            }
                        }
                    }

                    ConfigRow {
                        uniform: true
                        ConfigTextArea {
                            Layout.fillWidth: true
                            buttonIcon: "mood"
                            fieldWidth: 100
                            text: Translation.tr("Emojis")
                            value: Config.options.search.prefix.emojis
                            onValueChanged: {
                                Config.options.search.prefix.emojis = value;
                            }
                        }
                        ConfigTextArea {
                            Layout.fillWidth: true
                            buttonIcon: "emoji_symbols"
                            fieldWidth: 100
                            text: Translation.tr("Icons")
                            value: Config.options.search.prefix.symbols
                            onValueChanged: {
                                Config.options.search.prefix.symbols = value;
                            }
                        }
                    }

                    ConfigRow {
                        uniform: true
                        ConfigTextArea {
                            Layout.fillWidth: true
                            buttonIcon: "terminal"
                            fieldWidth: 100
                            text: Translation.tr("Shell command")
                            value: Config.options.search.prefix.shellCommand
                            onValueChanged: {
                                Config.options.search.prefix.shellCommand = value;
                            }
                        }
                        ConfigTextArea {
                            Layout.fillWidth: true
                            fieldWidth: 100
                            buttonIcon: "travel_explore"
                            text: Translation.tr("Web search")
                            value: Config.options.search.prefix.webSearch
                            onValueChanged: {
                                Config.options.search.prefix.webSearch = value;
                            }
                        }
                    }

                    ConfigRow {
                        uniform: true
                        ConfigTextArea {
                            Layout.fillWidth: true
                            buttonIcon: "apps"
                            fieldWidth: 100
                            text: Translation.tr("Apps")
                            value: Config.options.search.prefix.app
                            onValueChanged: {
                                Config.options.search.prefix.app = value;
                            }
                        }
                    }
                }
            }
            ContentSubsection {
                title: Translation.tr("Web search")

                GroupedList {
                    ConfigTextArea {
                        id: baseUrlField
                        Layout.fillWidth: true
                        fieldWidth: 320
                        buttonIcon: "travel_explore"
                        text: Translation.tr("Base URL")
                        value: Config.options.search.engineBaseUrl
                        onValueChanged: {
                            baseUrlDebounceTimer.restart();
                        }

                        Timer {
                            id: baseUrlDebounceTimer
                            interval: 600
                            repeat: false
                            onTriggered: {
                                Config.options.search.engineBaseUrl = baseUrlField.value;
                            }
                        }
                    }
                }
            }
        }

        ContentSection {
            icon: "web_asset"
            title: Translation.tr("Webapps")

            GroupedList {
                ConfigRow {
                    Layout.fillWidth: true
                    MaterialSymbol {
                        Layout.leftMargin: 8
                        text: "public"
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colOnSecondaryContainer
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Browser")
                        color: Appearance.colors.colOnSecondaryContainer
                    }
                    StyledComboBox {
                        id: webappBrowserBox
                        Layout.preferredWidth: 220
                        readonly property var options: [{ id: "", name: Translation.tr("Automatic") }].concat(Webapps.browsers)
                        model: options.map(b => b.name)
                        currentIndex: Math.max(0, options.findIndex(b => b.id === (Config.options.webapps.browser ?? "")))
                        onActivated: index => Config.options.webapps.browser = options[index].id
                    }
                }
                ConfigSwitch {
                    buttonIcon: "shield_person"
                    text: Translation.tr("Isolated profile (separate logins and cookies)")
                    checked: Config.options.webapps.isolated
                    onCheckedChanged: Config.options.webapps.isolated = checked
                    StyledToolTip {
                        text: Translation.tr("Each webapp gets its own browser profile, apart from your main browser and from other webapps")
                    }
                }
                ConfigRow {
                    Layout.fillWidth: true
                    MaterialSymbol {
                        Layout.leftMargin: 8
                        text: "picture_in_picture"
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colOnSecondaryContainer
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Quick window (Super+Shift+D)")
                        color: Appearance.colors.colOnSecondaryContainer
                    }
                    StyledComboBox {
                        id: webappQuickBox
                        Layout.preferredWidth: 220
                        readonly property var options: [{ id: "", name: "Duck.ai" }].concat(
                            Webapps.items.filter(item => item.id !== Webapps.duckAiId).map(item => ({ id: item.id, name: item.name })))
                        model: options.map(o => o.name)
                        currentIndex: Math.max(0, options.findIndex(o => o.id === (Config.options.webapps.quickWebapp ?? "")))
                        onActivated: index => Config.options.webapps.quickWebapp = options[index].id
                        StyledToolTip {
                            text: Translation.tr("The shortcut shows/hides this webapp floating over any workspace. In the app menu, type \"%1\" and a question to ask Duck.ai").arg((Config.options.search.prefix.duckAi ?? "duck ").trim())
                        }
                    }
                }
                ConfigTextArea {
                    id: webappUrlField
                    Layout.fillWidth: true
                    fieldWidth: 320
                    fieldHeight: 64
                    multiline: true
                    buttonIcon: "language"
                    text: Translation.tr("Website URL")
                    placeholderText: Translation.tr("example.com (one per line)")
                    confirmButtonVisible: webappUrlField.value.trim() !== "" && !Webapps.busy
                    confirmButtonIcon: "add"
                    onConfirmClicked: {
                        Webapps.create(webappUrlField.value);
                        webappUrlField.value = "";
                    }
                }
            }

            StyledText {
                visible: Webapps.browsers.length === 0
                Layout.fillWidth: true
                Layout.leftMargin: 8
                text: Translation.tr("No Chromium-based browser found (Chromium, Chrome, Brave, Helium, Vivaldi, Edge)")
                color: Appearance.colors.colSubtext
                wrapMode: Text.Wrap
            }

            StyledText {
                visible: Webapps.error !== ""
                Layout.fillWidth: true
                Layout.leftMargin: 8
                text: Translation.tr("Could not create: %1").arg(Webapps.error)
                color: Appearance.colors.colSubtext
                wrapMode: Text.Wrap
            }

            ContentSubsection {
                title: Translation.tr("Your webapps")
                visible: Webapps.items.length > 0

                GroupedList {
                    ColumnLayout {
                        spacing: 10

                        Repeater {
                            model: Webapps.items

                            delegate: RowLayout {
                                id: webappRow
                                required property var modelData
                                property bool editing: false
                                Layout.fillWidth: true
                                Layout.leftMargin: 8
                                Layout.rightMargin: 8
                                spacing: 12

                                function startEditing() {
                                    webappNameField.text = webappRow.modelData.name;
                                    webappRow.editing = true;
                                    webappNameField.forceActiveFocus();
                                    webappNameField.selectAll();
                                }
                                function saveName() {
                                    const name = webappNameField.text.trim();
                                    if (name !== "" && name !== webappRow.modelData.name)
                                        Webapps.rename(webappRow.modelData.id, name);
                                    webappRow.editing = false;
                                }

                                // Click the icon to choose your own (theme icon or image)
                                RippleButton {
                                    id: webappIconButton
                                    implicitWidth: 40
                                    implicitHeight: 40
                                    buttonRadius: Appearance.rounding.small
                                    onClicked: Webapps.chooseIcon(webappRow.modelData.id)
                                    contentItem: Item {
                                        Image {
                                            anchors.centerIn: parent
                                            width: 28
                                            height: 28
                                            source: SystemAppearance.iconPath(webappRow.modelData.icon, "applications-internet")
                                            sourceSize: Qt.size(56, 56)
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                        }
                                        Rectangle {
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            width: 16
                                            height: 16
                                            radius: 8
                                            visible: webappIconButton.hovered
                                            color: Appearance.colors.colPrimary
                                            MaterialSymbol {
                                                anchors.centerIn: parent
                                                text: "edit"
                                                iconSize: 11
                                                color: Appearance.colors.colOnPrimary
                                            }
                                        }
                                    }
                                    StyledToolTip { text: Translation.tr("Change icon") }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    StyledText {
                                        Layout.fillWidth: true
                                        visible: !webappRow.editing
                                        text: webappRow.modelData.name
                                        color: Appearance.colors.colOnLayer1
                                        elide: Text.ElideRight
                                    }
                                    MaterialTextField {
                                        id: webappNameField
                                        Layout.fillWidth: true
                                        visible: webappRow.editing
                                        placeholderText: Translation.tr("Webapp name")
                                        maximumLength: 80
                                        onAccepted: webappRow.saveName()
                                        Keys.onEscapePressed: webappRow.editing = false
                                    }
                                    StyledText {
                                        Layout.fillWidth: true
                                        text: [webappRow.modelData.url, Webapps.browserName(webappRow.modelData.browser),
                                               webappRow.modelData.isolated ? Translation.tr("isolated") : ""].filter(t => t).join(" · ")
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        color: Appearance.colors.colSubtext
                                        elide: Text.ElideRight
                                    }
                                }

                                RippleButtonWithIcon {
                                    visible: webappRow.editing
                                    materialIcon: "check"
                                    mainText: Translation.tr("Save")
                                    onClicked: webappRow.saveName()
                                }
                                RippleButtonWithIcon {
                                    visible: webappRow.editing
                                    materialIcon: "close"
                                    mainText: Translation.tr("Cancel")
                                    onClicked: webappRow.editing = false
                                }
                                RippleButtonWithIcon {
                                    visible: !webappRow.editing && (webappRow.modelData.customIcon ?? false)
                                    materialIcon: "restart_alt"
                                    mainText: ""
                                    StyledToolTip { text: Translation.tr("Back to the automatic icon") }
                                    onClicked: Webapps.resetIcon(webappRow.modelData.id)
                                }
                                RippleButtonWithIcon {
                                    visible: !webappRow.editing
                                    materialIcon: "edit"
                                    mainText: Translation.tr("Rename")
                                    onClicked: webappRow.startEditing()
                                }
                                RippleButtonWithIcon {
                                    visible: !webappRow.editing
                                    materialIcon: "open_in_new"
                                    mainText: Translation.tr("Open")
                                    onClicked: Webapps.open(webappRow.modelData.id)
                                }
                                RippleButtonWithIcon {
                                    visible: !webappRow.editing
                                    materialIcon: "delete"
                                    mainText: Translation.tr("Remove")
                                    onClicked: Webapps.remove(webappRow.modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }

        ContentSection {
            icon: "deployed_code_update"
            title: Translation.tr("System updates (Arch only)")

            GroupedList {
                ConfigSwitch {
                    buttonIcon: "update"
                    text: Translation.tr("Enable update checks")
                    checked: Config.options.updates.enableCheck
                    onCheckedChanged: {
                        Config.options.updates.enableCheck = checked;
                    }
                }

                ConfigSpinBox {
                    icon: "av_timer"
                    text: Translation.tr("Check interval (mins)")
                    value: Config.options.updates.checkInterval
                    from: 60
                    to: 1440
                    stepSize: 60
                    onValueChanged: {
                        Config.options.updates.checkInterval = value;
                    }
                }
            }
        }

        ContentSection {
            icon: "sports_esports"
            shape: MaterialShape.Shape.Cookie6Sided
            title: Translation.tr("Gamepad")

            GroupedList {
                ConfigSwitch {
                    buttonIcon: "sports_esports"
                    text: Translation.tr("Open a panel with a controller button")
                    checked: Config.options.gamepad.enable
                    onCheckedChanged: { Config.options.gamepad.enable = checked }
                    StyledToolTip {
                        text: Translation.tr("Watches connected game controllers (USB or Bluetooth).\nGames still receive every button as usual.")
                    }
                }
                ConfigSwitch {
                    enabled: Config.options.gamepad.enable
                    buttonIcon: "gamepad"
                    text: Translation.tr("Navigate the widget overlay with the controller")
                    checked: Config.options.gamepad.navigateOverlay
                    onCheckedChanged: { Config.options.gamepad.navigateOverlay = checked }
                    StyledToolTip {
                        text: Translation.tr("While the overlay (Super + G) is open: d-pad / left stick to move,\nbottom button to select, right button to close, bumpers for volume.\nThe controller is reserved for the shell only while the overlay is open.")
                    }
                }
                ConfigSwitch {
                    enabled: Config.options.gamepad.enable && Config.options.gamepad.navigateOverlay
                    buttonIcon: "pause_circle"
                    text: Translation.tr("Pause the game: Xbox and standard controllers")
                    checked: Config.options.gamepad.pauseGameXbox
                    onCheckedChanged: { Config.options.gamepad.pauseGameXbox = checked }
                    StyledToolTip {
                        text: Translation.tr("Pauses the focused game while the overlay is open, when it was opened with an Xbox (or other standard) controller.\nThese controllers are already blocked from the game, so this is optional.")
                    }
                }
                ConfigSwitch {
                    enabled: Config.options.gamepad.enable && Config.options.gamepad.navigateOverlay
                    buttonIcon: "pause_circle"
                    text: Translation.tr("Pause the game: PlayStation and Nintendo controllers")
                    checked: Config.options.gamepad.pauseGameDirect
                    onCheckedChanged: { Config.options.gamepad.pauseGameDirect = checked }
                    StyledToolTip {
                        text: Translation.tr("Many games (emulators, Steam) read these controllers directly,\nso they would still react to the buttons behind the overlay.")
                    }
                }
                ConfigComboBox {
                    Layout.fillWidth: true
                    enabled: Config.options.gamepad.enable
                    buttonIcon: "open_in_new"
                    text: Translation.tr("Action")
                    textRole: "displayName"
                    model: GlobalStates.hotCornerOptions.filter(o => o.value !== "none")
                    currentValue: Config.options.gamepad.action
                    onSelected: newValue => { Config.options.gamepad.action = newValue }
                }
                ConfigSelectionArray {
                    text: Translation.tr("DualSense light bar")
                    icon: "lightbulb"
                    currentValue: Config.options.gamepad.lightMode
                    onSelected: newValue => { ControllerLight.setMode(newValue) }
                    options: [
                        { displayName: Translation.tr("Normal"), icon: "restart_alt", value: "default" },
                        { displayName: Translation.tr("Theme"),  icon: "palette",     value: "theme" },
                        { displayName: Translation.tr("Off"),    icon: "light_off",   value: "off" }
                    ]
                }
            }

            ContentSubsection {
                title: Translation.tr("Button")
                tooltip: Translation.tr("Click \"Pick\" and press the button you want on the controller")
                enabled: Config.options.gamepad.enable

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    MaterialSymbol {
                        text: "gamepad"
                        iconSize: 22
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: Gamepad.learning ? Translation.tr("Press a button on the controller…")
                            : Gamepad.buttonLabel(Config.options.gamepad.button)
                        color: Gamepad.learning ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1
                    }
                    RippleButtonWithIcon {
                        materialIcon: Gamepad.learning ? "close" : "ads_click"
                        mainText: Gamepad.learning ? Translation.tr("Cancel") : Translation.tr("Pick")
                        enabled: Gamepad.learning || Gamepad.devices.length > 0
                        onClicked: Gamepad.learning ? Gamepad.cancelLearning() : Gamepad.startLearning()
                    }
                    RippleButtonWithIcon {
                        visible: Config.options.gamepad.button !== "BTN_MODE" && !Gamepad.learning
                        materialIcon: "restart_alt"
                        mainText: Translation.tr("Default")
                        onClicked: Config.options.gamepad.button = "BTN_MODE"
                    }
                }
            }

            ContentSubsection {
                title: Translation.tr("Status")
                visible: Config.options.gamepad.enable
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    MaterialSymbol {
                        Layout.alignment: Qt.AlignTop
                        text: Gamepad.error !== "" ? "error" : Gamepad.devices.length > 0 ? "check_circle" : "videogame_asset_off"
                        iconSize: 22
                        color: Gamepad.error !== "" ? Appearance.colors.colError : Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: Appearance.colors.colOnLayer1
                        text: {
                            switch (Gamepad.error) {
                            case "no_evdev": return Translation.tr("The python-evdev package is missing. Install it (Arch: sudo pacman -S python-evdev) and toggle this off and on.");
                            case "no_permission": return Translation.tr("No permission to read controllers. Add your user to the \"input\" group (sudo usermod -aG input $USER) and log in again.");
                            case "crashed": return Translation.tr("The controller listener stopped unexpectedly; retrying…");
                            }
                            if (Gamepad.devices.length === 0) return Translation.tr("No controller connected. Plug one in or pair it; it's detected automatically.");
                            let s = Translation.tr("Connected: %1").arg(Gamepad.devices.map(d => `${d.name} (${Gamepad.brandNames[d.brand] ?? d.brand})`).join(", "));
                            if (Gamepad.lastPressed) s += "\n" + Translation.tr("Last press: %1").arg(Gamepad.lastPressed);
                            return s;
                        }
                    }
                }
            }
        }

        ContentSection {
            icon: "weather_mix"
            shape: MaterialShape.Shape.Pill
            title: Translation.tr("Weather")
            GroupedList {
                ConfigSwitch {
                    buttonIcon: "assistant_navigation"
                    text: Translation.tr("Enable GPS based location")
                    checked: Config.options.bar.weather.enableGPS
                    onCheckedChanged: {
                        Config.options.bar.weather.enableGPS = checked;
                    }
                }
                ConfigSwitch {
                    buttonIcon: "thermometer"
                    text: Translation.tr("Fahrenheit unit")
                    checked: Config.options.bar.weather.useUSCS
                    onCheckedChanged: {
                        Config.options.bar.weather.useUSCS = checked;
                    }
                }
                ConfigSpinBox {
                    icon: "av_timer"
                    text: Translation.tr("Polling interval (m)")
                    value: Config.options.bar.weather.fetchInterval
                    from: 5
                    to: 50
                    stepSize: 5
                    onValueChanged: {
                        Config.options.bar.weather.fetchInterval = value;
                    }
                }
                ConfigTextArea {
                    id: cityField
                    Layout.fillWidth: true
                    buttonIcon: "location_city"
                    text: Translation.tr("City name")
                    value: Config.options.bar.weather.city
                    onValueChanged: cityDebounceTimer.restart()

                    Timer {
                        id: cityDebounceTimer
                        interval: 1000
                        running: false
                        onTriggered: Config.options.bar.weather.city = cityField.value
                    }
                }
            }
        }
        WorldMap {
            Layout.fillWidth: true
            Layout.preferredHeight: 300
        }
    }
}
