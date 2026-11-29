import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io

MouseArea {
    id: root
    property int columns: Config.options.wallpaperSelector.columns || 4
    property real previewCellAspectRatio: 4 / 3
    property bool useDarkMode: Appearance.m3colors.darkmode
    property bool showControls: false
    property string source: "local"
    property string selectedResolution: "1080p"
    property string selectedColorGroup: ""
    property bool toolbarVisible: showControls || Config.options.wallpaperSelector.showSearchbar
    property bool filterFieldFocused: false
    property Item activeFilterField: null

    property var quickDirs: [
        { icon: "home",       name: "Home   ",       path: `${Directories.home}`,                alwaysVisible: Config.options.wallpaperSelector.showHomePath },
        { icon: "wallpaper",  name: "Wallpapers   ", path: `${Directories.pictures}/Wallpapers`, alwaysVisible: true },
        { icon: "imagesmode", name: "Homework   ",   path: `${Directories.pictures}/homework`,   alwaysVisible: Config.options.policies.weeb },
        { icon: "casino",     name: "Random   ",     path: `${Directories.pictures}/Random`,     alwaysVisible: true },
        { 
            icon: "image",     
            name: Config.options.wallpaperSelector.userPath?.trim().length > 0 
                ? Config.options.wallpaperSelector.userPath.split("/").filter(s => s.length > 0).pop() + "   "
                : "Custom   ",
            path: Config.options.wallpaperSelector.userPath, 
            alwaysVisible: Config.options.wallpaperSelector.userPath?.trim().length > 0 
        }
    ]

    // Wallhaven 9-color filter groups — surfaced in the header array like blapples' picker.
    readonly property var wallhavenColorGroups: [
        { hex: "cc0000", name: Translation.tr("Red"),       q: "660000,990000,cc0000,cc3333" },
        { hex: "ff6600", name: Translation.tr("Orange"),    q: "ffcc33,ff9900,ff6600" },
        { hex: "cccc33", name: Translation.tr("Yellow"),    q: "666600,999900,cccc33,ffff00" },
        { hex: "669900", name: Translation.tr("Green"),     q: "77cc33,669900,336600" },
        { hex: "66cccc", name: Translation.tr("Cyan"),      q: "66cccc,0099cc" },
        { hex: "0066cc", name: Translation.tr("Blue"),      q: "0066cc,0099cc,333399" },
        { hex: "663399", name: Translation.tr("Purple"),    q: "ea4c88,993399,663399,333399" },
        { hex: "996633", name: Translation.tr("Brown"),     q: "cc6633,996633,663300" },
        { hex: "999999", name: Translation.tr("Grayscale"), q: "000000,999999,cccccc,ffffff,424153" }
    ]

    function currentThumbnailSizeName() {
        const item = gridLoader.item;
        const totalImageMargin = (Appearance.sizes.wallpaperSelectorItemMargins + Appearance.sizes.wallpaperSelectorItemPadding) * 2;
        const cellW = item?.cellWidth ?? (wallpaperGridBackground.width / root.columns);
        const cellH = item?.cellHeight ?? (cellW / root.previewCellAspectRatio);
        return Images.thumbnailSizeNameForDimensions(cellW - totalImageMargin, cellH - totalImageMargin);
    }

    // Used after downloading an online wallpaper: jumps to the Wallpapers folder and builds its thumbnails.
    function updateThumbnails() {
        const thumbnailSizeName = root.currentThumbnailSizeName();
        Wallpapers.setDirectory(`${Directories.pictures}/Wallpapers`);
        Qt.callLater(() => Wallpapers.generateThumbnail(thumbnailSizeName));
    }

    // Automatic: only creates missing/outdated thumbnails of the folder being shown,
    // without leaving it. The generator skips thumbnails that are already up to date,
    // so running it on every visit is cheap.
    function autoUpdateThumbnails() {
        if (!Config.options.wallpaperSelector.autoThumbnails) return;
        root.refreshThumbnails();
    }

    // F5: same job, on demand (works even with the automatic mode turned off).
    function refreshThumbnails() {
        if (root.source !== "local" || !GlobalStates.wallpaperSelectorOpen) return;
        if (Wallpapers.thumbnailGenerationRunning) { autoThumbnailsTimer.restart(); return; }
        Wallpapers.generateThumbnail(root.currentThumbnailSizeName());
    }

    Timer {
        id: autoThumbnailsTimer
        interval: 1200 // lets the folder finish loading and batches several new files into one run
        onTriggered: root.autoUpdateThumbnails()
    }
    Component.onCompleted: autoThumbnailsTimer.restart()
    onSourceChanged: if (root.source === "local") autoThumbnailsTimer.restart()
    Connections {
        target: Wallpapers
        function onEffectiveDirectoryChanged() { autoThumbnailsTimer.restart() }
    }
    Connections {
        target: Wallpapers.folderModel
        function onCountChanged() { autoThumbnailsTimer.restart() } // a file was added or removed
    }

    function handleFilePasting(event) {
        const currentClipboardEntry = Cliphist.entries[0];
        if (/^\d+\tfile:\/\/\S+/.test(currentClipboardEntry)) {
            const url = StringUtils.cleanCliphistEntry(currentClipboardEntry);
            Wallpapers.setDirectory(FileUtils.trimFileProtocol(decodeURIComponent(url)));
            event.accepted = true;
        } else {
            event.accepted = false;
        }
    }

    function selectWallpaperPath(filePath) {
        if (filePath && filePath.length > 0) {
            if (GlobalStates.wallpaperSelectorTarget === "sddmWall") {
                Config.options.sddm.customImage = filePath;
                Config.options.sddm.useShellWallpaper = false;
                GlobalStates.wallpaperSelectorTarget = "wallpaper";
                GlobalStates.wallpaperSelectorOpen = false;
            } else if (GlobalStates.wallpaperSelectorTarget === "lockWall") {
                Wallpapers.select(filePath, root.useDarkMode, finalPath => {
                    Config.options.background.lockWall = finalPath;
                    GlobalStates.wallpaperSelectorTarget = "wallpaper";
                    GlobalStates.wallpaperSelectorOpen = false;
                });
            } else {
                // Stop preview FIRST so wallpaperPath reverts to the old wallpaper,
                // then select() sets confirmedPath to the new one — this causes
                // onWallpaperPathChanged to fire with the real transition animation.
                if (Config.options.background.enableWallpaperPreview)
                    Wallpapers.stopPreview();
                Wallpapers.select(filePath, root.useDarkMode);
            }
        }
    }

    acceptedButtons: Qt.BackButton | Qt.ForwardButton
    onPressed: event => {
        if (event.button === Qt.BackButton) {
            Wallpapers.navigateBack();
        } else if (event.button === Qt.ForwardButton) {
            Wallpapers.navigateForward();
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            Wallpapers.stopPreview();
            GlobalStates.wallpaperSelectorOpen = false;
            event.accepted = true;
        } else if (event.key === Qt.Key_F5) {
            root.refreshThumbnails();
            event.accepted = true;
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
            root.handleFilePasting(event);
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F) {
            if (Config.options.wallpaperSelector.showSearchbar) {
                Config.options.wallpaperSelector.showSearchbar = false
                showControls = false
            } else {
                showControls = !showControls
            }
            event.accepted = true;
        } else if (event.modifiers & Qt.AltModifier && event.key === Qt.Key_Up) {
            Wallpapers.navigateUp();
            event.accepted = true;
        } else if (event.modifiers & Qt.AltModifier && event.key === Qt.Key_Left) {
            Wallpapers.navigateBack();
            event.accepted = true;
        } else if (event.modifiers & Qt.AltModifier && event.key === Qt.Key_Right) {
            Wallpapers.navigateForward();
            event.accepted = true;
        } else if (event.key === Qt.Key_Left) {
            if (!root.filterFieldFocused) gridLoader.item?.moveSelection(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Right) {
            if (!root.filterFieldFocused) gridLoader.item?.moveSelection(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            if (!root.filterFieldFocused) gridLoader.item?.moveSelection(-root.columns);
            event.accepted = true;
        } else if (event.key === Qt.Key_Down) {
            if (!root.filterFieldFocused) gridLoader.item?.moveSelection(root.columns);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!root.filterFieldFocused) gridLoader.item?.activateCurrent();
            event.accepted = true;
        } else if (event.key === Qt.Key_Backspace) {
            if (!root.filterFieldFocused) {
                root.activeFilterField?.forceActiveFocus();
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Slash) {
            root.activeFilterField?.forceActiveFocus();
            event.accepted = true;
        } else {
            const field = root.activeFilterField;
            if (field && event.text.length > 0 && !root.filterFieldFocused) {
                field.text += event.text;
                field.cursorPosition = field.text.length;
                field.forceActiveFocus();
            }
            event.accepted = true;
        }
    }

    implicitHeight: mainLayout.implicitHeight
    implicitWidth: mainLayout.implicitWidth

    StyledRectangularShadow {
        target: wallpaperGridBackground
    }

    Rectangle {
        id: wallpaperGridBackground
        anchors {
            fill: parent
            margins: Appearance.sizes.elevationMargin
        }
        focus: true
        border.width: 1
        border.color: Appearance.colors.colLayer0Border
        color: ColorSchemes.current !== "" ? Qt.rgba(Appearance.colors.colUiBackground.r, Appearance.colors.colUiBackground.g, Appearance.colors.colUiBackground.b, 1) : Appearance.colors.colUiBackground
        radius: Appearance.rounding.screenRounding + 5

        implicitWidth: gridColumnLayout.implicitWidth
        implicitHeight: gridColumnLayout.implicitHeight

        Item {
            anchors { fill: parent; margins: 8 }
            z: 0

            Rectangle {
                anchors.fill: parent
                radius: wallpaperGridBackground.radius - 4
                color: ColorSchemes.current !== "" ? wallpaperGridBackground.color : Appearance.colors.colLayer2
                visible: !Config.options.wallpaperSelector.showBlurBackground
            }

            StyledImage {
                id: wallpaperBgImage
                anchors.fill: parent
                visible: Config.options.wallpaperSelector.showBlurBackground
                fillMode: Image.PreserveAspectCrop
                source: Config.options.wallpaperSelector.showBlurBackground ? Config.options.background.wallpaperPath : ""
                // Only shown under a radius 48 blur, so a small decode looks the same
                // and stays small enough for the pixmap cache to keep it between openings
                sourceSize: Qt.size(480, 480)
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: wallpaperGridBackground.width - 16
                        height: wallpaperGridBackground.height - 16
                        radius: wallpaperGridBackground.radius - 4
                    }
                }
            }

            FastBlur {
                anchors.fill: parent
                z: 0
                visible: Config.options.wallpaperSelector.showBlurBackground
                source: wallpaperBgImage
                radius: 48
                layer.enabled: visible
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: wallpaperGridBackground.width - 16
                        height: wallpaperGridBackground.height - 16
                        radius: wallpaperGridBackground.radius - 4
                    }
                }
            }
        }

        RowLayout {
            id: mainLayout
            anchors.fill: parent
            anchors.topMargin: 0
            anchors.bottomMargin: 8
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: -4
            z: 1

            ColumnLayout {
                id: gridColumnLayout
                Layout.fillWidth: true
                Layout.fillHeight: true

                Item {
                    id: topBar
                    Layout.fillWidth: true
                    Layout.margins: 16
                    Layout.leftMargin: 20
                    implicitHeight: 56

                    RowLayout {
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 8

                        MaterialShapeWrappedMaterialSymbol {
                            wrappedShape: MaterialShape.Shape.Gem
                            text: "image"
                            iconSize: Appearance.font.pixelSize.larger
                        }

                        StyledText {
                            text: Translation.tr("Wallpaper Selector")
                            font.pixelSize: Appearance.font.pixelSize.large
                        }
                    }

                    Toolbar {
                        anchors.centerIn: parent
                        visible: root.source !== "blapples" && root.source !== "naive" && root.source !== "wallhaven" && root.source !== "workshop"
                        colBackground: Appearance.colors.colLayer1
                        outerShadow: true

                        Loader {
                            active: root.source === "local"
                            visible: active
                            sourceComponent: RowLayout {
                                spacing: 4
                                Repeater {
                                    model: root.quickDirs
                                    delegate: RippleButton {
                                        id: dirBtn
                                        required property var modelData
                                        implicitHeight: 38
                                        buttonRadius: height / 2
                                        visible: modelData.alwaysVisible
                                        toggled: Wallpapers.directory === Qt.resolvedUrl(modelData.path)
                                        colBackgroundToggled: Appearance.colors.colSecondaryContainer
                                        colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                                        colRippleToggled: Appearance.colors.colSecondaryContainerActive
                                        onClicked: Wallpapers.setDirectory(modelData.path)
                                        contentItem: RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 12
                                            anchors.rightMargin: 12
                                            spacing: 6
                                            MaterialSymbol {
                                                text: dirBtn.modelData.icon
                                                iconSize: Appearance.font.pixelSize.larger
                                                color: dirBtn.toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                                                fill: dirBtn.toggled ? 1 : 0
                                            }
                                            StyledText {
                                                text: dirBtn.modelData.name
                                                color: dirBtn.toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Loader {
                            active: root.source !== "local" && root.source !== "blapples" && root.source !== "naive" && root.source !== "wallhaven" && root.source !== "workshop"
                            visible: active
                            sourceComponent: RowLayout {
                                spacing: 4
                                Repeater {
                                    model: ["1080p", "2K", "4K"]
                                    delegate: RippleButton {
                                        required property string modelData
                                        implicitHeight: 38
                                        buttonRadius: height / 2
                                        toggled: root.selectedResolution === modelData
                                        colBackgroundToggled: Appearance.colors.colSecondaryContainer
                                        colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                                        colRippleToggled: Appearance.colors.colSecondaryContainerActive
                                        onClicked: root.selectedResolution = modelData
                                        contentItem: StyledText {
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: parent.toggled
                                                ? Appearance.colors.colOnSecondaryContainer
                                                : Appearance.colors.colOnLayer2
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Loader {
                        active: root.source === "naive" || root.source === "blapples" || root.source === "wallhaven"
                        visible: active
                        anchors.centerIn: parent
                        sourceComponent: CustomColorSelectionArray {
                            currentValue: root.source === "wallhaven" ? WallhavenSearch.colors : root.selectedColorGroup
                            options: root.source === "wallhaven"
                                ? [{ value: "", displayName: Translation.tr("All colors"), color: "transparent", rainbow: true }]
                                    .concat(root.wallhavenColorGroups.map(g => ({ value: g.q, displayName: g.name, color: "#" + g.hex })))
                                : [
                                    { value: "",       displayName: Translation.tr("All colors"), color: "transparent", rainbow: true },
                                    { value: "red",    displayName: Translation.tr("Red"),        color: "#E0483E" },
                                    { value: "orange", displayName: Translation.tr("Orange"),     color: "#E08A3E" },
                                    { value: "yellow", displayName: Translation.tr("Yellow"),     color: "#E0C93E" },
                                    { value: "green",  displayName: Translation.tr("Green"),      color: "#6CBF5C" },
                                    { value: "blue",   displayName: Translation.tr("Blue"),       color: "#4C7FE0" },
                                    { value: "purple", displayName: Translation.tr("Purple"),     color: "#8A5CE0" },
                                ]
                            onSelected: newValue => {
                                if (root.source === "wallhaven") {
                                    // setColor toggles: picking the active color clears it.
                                    // Skip only the no-op "All colors" while already clear.
                                    if (newValue === "" && WallhavenSearch.colors === "") return
                                    WallhavenSearch.setColor(newValue)
                                } else {
                                    root.selectedColorGroup = newValue
                                }
                            }
                        }
                    }

                    RowLayout {
                        anchors {
                            right: parent.right
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 6

                        StyledComboBox {
                            id: sourceCombo
                            implicitWidth: 120
                            model: [
                                { value: "local",     displayName: Translation.tr("Local") },
                                { value: "wallhaven", displayName: Translation.tr("Wallhaven") },
                                { value: "workshop",  displayName: Translation.tr("Steam Workshop") },
                                { value: "blapples",  displayName: Translation.tr("Blapples") },
                                { value: "naive",     displayName: Translation.tr("NA-ive") },
                                { value: "unsplash",  displayName: Translation.tr("Unsplash") },
                                { value: "pexels",    displayName: Translation.tr("Pexels") },
                            ]
                            textRole: "displayName"
                            onCurrentIndexChanged: {
                                root.source = model[currentIndex].value
                                root.forceActiveFocus()
                            }
                        }

                        RippleButton {
                            implicitWidth: 36
                            implicitHeight: 36
                            buttonRadius: height / 2
                            toggled: root.toolbarVisible
                            colBackground: Appearance.colors.colSecondaryContainer
                            onClicked: {
                                if (Config.options.wallpaperSelector.showSearchbar) {
                                    Config.options.wallpaperSelector.showSearchbar = false
                                    showControls = false
                                } else {
                                    showControls = !showControls
                                }
                            }
                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                text: "search"
                                iconSize: Appearance.font.pixelSize.larger
                                color: root.toolbarVisible
                                    ? Appearance.colors.colOnPrimary
                                    : Appearance.colors.colOnSecondaryContainer
                            }
                            StyledToolTip {
                                text: Translation.tr("Toggle search toolbar (Ctrl+F)")
                            }
                        }
                    }
                }

                Item {
                    id: gridDisplayRegion
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Loader {
                        id: gridLoader
                        anchors.fill: parent
                        sourceComponent: root.source === "local" ? localGridComponent
                            : root.source === "wallhaven" ? wallhavenGridComponent
                            : root.source === "workshop" ? workshopGridComponent
                            : onlineGridComponent
                    }

                    Component {
                        id: localGridComponent
                        LocalWallpaperGrid {
                            columns: root.columns
                            previewCellAspectRatio: root.previewCellAspectRatio
                            onWallpaperSelected: path => root.selectWallpaperPath(path)
                        }
                    }

                    Component {
                        id: workshopGridComponent
                        WorkshopGrid {
                            columns: root.columns
                            previewCellAspectRatio: root.previewCellAspectRatio
                            useDarkMode: root.useDarkMode
                            onWallpaperApplied: {
                                if (Config.options.wallpaperSelector.closeAfterSelection)
                                    GlobalStates.wallpaperSelectorOpen = false;
                            }
                        }
                    }

                    Component {
                        id: wallhavenGridComponent
                        WallhavenSearchGrid {
                            columns: root.columns
                            previewCellAspectRatio: root.previewCellAspectRatio
                            useDarkMode: root.useDarkMode
                            onWallpaperApplied: {
                                if (Config.options.wallpaperSelector.closeAfterSelection)
                                    GlobalStates.wallpaperSelectorOpen = false;
                            }
                        }
                    }

                    Component {
                        id: onlineGridComponent
                        OnlineWallpaperGrid {
                            provider: root.source
                            resolution: root.selectedResolution
                            colorGroup: root.selectedColorGroup
                            onWallpaperSelected: path => root.selectWallpaperPath(path)
                            onUpdateThumbnailsRequested: root.updateThumbnails()
                        }
                    }

                    MouseArea {
                        id: sortMenuDismissArea
                        anchors.fill: parent
                        visible: sortMenuPopup.open
                        z: 9
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: sortMenuPopup.open = false
                    }

                    BouncyPopup {
                        id: sortMenuPopup
                        transformOrigin: Item.Bottom
                        z: 10
                        anchors.bottom: extraOptions.top
                        anchors.horizontalCenter: extraOptions.horizontalCenter
                        anchors.bottomMargin: 8
                        implicitWidth: sortMenuContent.implicitWidth + 24
                        implicitHeight: sortMenuContent.implicitHeight + 20

                        StyledRectangularShadow {
                            target: sortMenuBackground
                        }

                        Rectangle {
                            id: sortMenuBackground
                            anchors.fill: parent
                            radius: Appearance.rounding.normal
                            color: Appearance.m3colors.m3surfaceContainer
                            border.width: 1
                            border.color: Appearance.colors.colLayer0Border

                            ColumnLayout {
                                id: sortMenuContent
                                anchors.centerIn: parent
                                spacing: 3

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 10
                                    Layout.rightMargin: 10
                                    Layout.topMargin: 4
                                    Layout.bottomMargin: 2
                                    text: Translation.tr("Sort wallpapers")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }

                                Repeater {
                                    model: [
                                        { id: "custom",   name: Translation.tr("Custom (manual order)"), icon: "dashboard_customize" },
                                        { id: "time",     name: Translation.tr("Date added (newest first)"), icon: "schedule" },
                                        { id: "time_rev", name: Translation.tr("Date added (oldest first)"), icon: "history" },
                                        { id: "name",     name: Translation.tr("Name (A to Z)"), icon: "sort_by_alpha" },
                                        { id: "name_rev", name: Translation.tr("Name (Z to A)"), icon: "sort_by_alpha" },
                                        { id: "size",     name: Translation.tr("Size (largest first)"), icon: "straighten" },
                                        { id: "size_rev", name: Translation.tr("Size (smallest first)"), icon: "straighten" },
                                    ]

                                    delegate: RippleButton {
                                        id: sortItemBtn
                                        required property var modelData
                                        implicitHeight: 32
                                        implicitWidth: 230
                                        buttonRadius: Appearance.rounding.small
                                        toggled: Wallpapers.sortMode === modelData.id
                                        colBackgroundToggled: Appearance.colors.colSecondaryContainer
                                        colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                                        colRippleToggled: Appearance.colors.colSecondaryContainerActive
                                        onClicked: {
                                            Wallpapers.setSortMode(modelData.id);
                                            sortMenuPopup.open = false;
                                        }

                                        contentItem: RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 8

                                            MaterialSymbol {
                                                text: sortItemBtn.modelData.icon
                                                iconSize: Appearance.font.pixelSize.normal
                                                color: sortItemBtn.toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: sortItemBtn.modelData.name
                                                font.pixelSize: Appearance.font.pixelSize.small
                                                color: sortItemBtn.toggled ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                                            }

                                            MaterialSymbol {
                                                visible: sortItemBtn.toggled
                                                text: "check"
                                                iconSize: Appearance.font.pixelSize.small
                                                color: Appearance.colors.colPrimary
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        id: extraOptions
                        anchors {
                            bottom: parent.bottom
                            horizontalCenter: parent.horizontalCenter
                            bottomMargin: 8
                        }
                        spacing: 6
                        z: root.toolbarVisible ? 2 : -1
                        opacity: root.toolbarVisible ? 1 : 0
                        transform: Translate {
                            y: root.toolbarVisible ? 0 : 20
                            Behavior on y {
                                NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                            }
                        }
                        Behavior on opacity {
                            NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                        }

                        Loader {
                            active: root.source === "local"
                            visible: active
                            sourceComponent: Toolbar {
                                IconToolbarButton {
                                    implicitWidth: height
                                    onClicked: {
                                        Wallpapers.openFallbackPicker(root.useDarkMode);
                                        GlobalStates.wallpaperSelectorOpen = false;
                                    }
                                    altAction: () => {
                                        Wallpapers.openFallbackPicker(root.useDarkMode);
                                        GlobalStates.wallpaperSelectorOpen = false;
                                        Config.options.wallpaperSelector.useSystemFileDialog = true;
                                    }
                                    text: "open_in_new"
                                    StyledToolTip {
                                        text: Translation.tr("Use the system file picker instead\nRight-click to make this the default behavior")
                                    }
                                }
                                IconToolbarButton {
                                    implicitWidth: height
                                    onClicked: Wallpapers.randomFromCurrentFolder()
                                    text: "ifl"
                                    StyledToolTip {
                                        text: Translation.tr("Random wallpaper from current folder")
                                    }
                                }
                                IconToolbarButton {
                                    implicitWidth: height
                                    onClicked: root.useDarkMode = !root.useDarkMode
                                    text: root.useDarkMode ? "dark_mode" : "light_mode"
                                    StyledToolTip {
                                        text: root.useDarkMode
                                            ? Translation.tr("Switch to light mode")
                                            : Translation.tr("Switch to dark mode")
                                    }
                                }
                                IconToolbarButton {
                                    implicitWidth: height
                                    toggled: sortMenuPopup.open
                                    onClicked: sortMenuPopup.open = !sortMenuPopup.open
                                    text: "sort"
                                    StyledToolTip {
                                        text: Translation.tr("Sort wallpapers")
                                    }
                                }
                                ToolbarTextField {
                                    id: filterField
                                    Component.onCompleted: {
                                        root.activeFilterField = filterField
                                        Wallpapers.searchQuery = text
                                    }
                                    Component.onDestruction: if (root.activeFilterField === filterField) root.activeFilterField = null
                                    placeholderText: focus
                                        ? Translation.tr("Search wallpapers")
                                        : Translation.tr("Search wallpapers")
                                    clip: true
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    onTextChanged: Wallpapers.searchQuery = text
                                    onActiveFocusChanged: root.filterFieldFocused = activeFocus
                                    Keys.onPressed: event => {
                                        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                                            root.handleFilePasting(event);
                                            event.accepted = true;
                                            return;
                                        }
                                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                            event.accepted = true;
                                            return;
                                        }
                                        if (text.length !== 0) {
                                            if (event.key === Qt.Key_Down) { event.accepted = true; return; }
                                            if (event.key === Qt.Key_Up)   { event.accepted = true; return; }
                                        }
                                        event.accepted = false;
                                    }
                                }
                            }
                        }

                        Loader {
                            active: root.source !== "local" && root.source !== "wallhaven" && root.source !== "workshop"
                            visible: active
                            sourceComponent: Toolbar {
                                ToolbarTextField {
                                    id: onlineSearchField
                                    Component.onCompleted: {
                                        root.activeFilterField = onlineSearchField
                                        OnlineWallpapers.query = text
                                    }
                                    Component.onDestruction: if (root.activeFilterField === onlineSearchField) root.activeFilterField = null
                                    placeholderText: Translation.tr("Search online wallpapers")
                                    clip: true
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    onTextChanged: OnlineWallpapers.query = text
                                    onAccepted: OnlineWallpapers.fetch()
                                    onActiveFocusChanged: root.filterFieldFocused = activeFocus
                                    Connections {
                                        target: GlobalStates
                                        function onWallpaperSelectorOpenChanged() {
                                            if (!GlobalStates.wallpaperSelectorOpen) onlineSearchField.text = ""
                                        }
                                    }
                                    Keys.onPressed: event => {
                                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                            event.accepted = true;
                                            return;
                                        }
                                        event.accepted = false;
                                    }
                                }
                                IconToolbarButton {
                                    implicitWidth: height
                                    text: "refresh"
                                    onClicked: OnlineWallpapers.fetch()
                                }
                            }
                        }

                        Loader {
                            active: root.source === "workshop"
                            visible: active
                            sourceComponent: Toolbar {
                                id: workshopToolbar

                                readonly property var sorts: [
                                    { value: "trend",   icon: "trending_up", label: Translation.tr("Trending") },
                                    { value: "recent",  icon: "schedule",    label: Translation.tr("Most recent") },
                                    { value: "popular", icon: "star",        label: Translation.tr("Most subscribed") },
                                    { value: "updated", icon: "update",      label: Translation.tr("Recently updated") }
                                ]
                                readonly property var currentSort: sorts.find(x => x.value === WorkshopWallpapers.sort) ?? sorts[0]
                                readonly property bool online: WorkshopWallpapers.mode === "online"

                                Timer {
                                    id: workshopDebounce
                                    interval: 600
                                    onTriggered: WorkshopWallpapers.search(workshopSearchField.text)
                                }

                                // Online / Library
                                IconToolbarButton {
                                    implicitWidth: height
                                    text: "cloud"
                                    toggled: workshopToolbar.online
                                    onClicked: if (!workshopToolbar.online) WorkshopWallpapers.setMode("online")
                                    StyledToolTip { text: Translation.tr("Browse the Workshop online") }
                                }
                                IconToolbarButton {
                                    implicitWidth: height
                                    text: "video_library"
                                    toggled: !workshopToolbar.online
                                    onClicked: if (workshopToolbar.online) WorkshopWallpapers.setMode("library")
                                    StyledToolTip { text: Translation.tr("My library: subscribed, downloaded and not downloaded") }
                                }

                                ToolbarTextField {
                                    id: workshopSearchField
                                    Layout.preferredWidth: 200
                                    placeholderText: workshopToolbar.online ? Translation.tr("Search the Workshop...") : Translation.tr("Search my library...")
                                    Component.onCompleted: root.activeFilterField = workshopSearchField
                                    Component.onDestruction: if (root.activeFilterField === workshopSearchField) root.activeFilterField = null
                                    onTextChanged: if (activeFocus) workshopDebounce.restart()
                                    onAccepted: { workshopDebounce.stop(); WorkshopWallpapers.search(text) }
                                    onActiveFocusChanged: root.filterFieldFocused = activeFocus
                                    Keys.onPressed: event => {
                                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                            event.accepted = true
                                            workshopDebounce.stop()
                                            WorkshopWallpapers.search(text)
                                            return
                                        }
                                        event.accepted = false
                                    }
                                    Connections {
                                        target: WorkshopWallpapers
                                        function onModeChanged() { workshopSearchField.text = "" }
                                    }
                                }

                                RowLayout {
                                    visible: workshopToolbar.online && WorkshopWallpapers.results.length > 0
                                    spacing: 4
                                    IconToolbarButton {
                                        implicitWidth: height
                                        enabled: !WorkshopWallpapers.fetching && WorkshopWallpapers.page > 1
                                        text: "chevron_left"
                                        onClicked: WorkshopWallpapers.previousPage()
                                    }
                                    StyledText {
                                        text: WorkshopWallpapers.page + " / " + WorkshopWallpapers.totalPages
                                        font.pixelSize: Appearance.font.pixelSize.small
                                        color: Appearance.colors.colOnLayer1
                                    }
                                    IconToolbarButton {
                                        implicitWidth: height
                                        enabled: !WorkshopWallpapers.fetching && WorkshopWallpapers.page < WorkshopWallpapers.totalPages
                                        text: "chevron_right"
                                        onClicked: WorkshopWallpapers.nextPage()
                                    }
                                }

                                // Sort (click to cycle)
                                IconToolbarButton {
                                    visible: workshopToolbar.online
                                    implicitWidth: height
                                    text: workshopToolbar.currentSort.icon
                                    onClicked: {
                                        const i = workshopToolbar.sorts.findIndex(x => x.value === WorkshopWallpapers.sort)
                                        WorkshopWallpapers.setSort(workshopToolbar.sorts[(i + 1) % workshopToolbar.sorts.length].value)
                                    }
                                    StyledToolTip {
                                        text: Translation.tr("Sort: %1 (click to change)").arg(workshopToolbar.currentSort.label)
                                    }
                                }

                                // Wallpaper type (click to cycle): Video / Scene / both
                                IconToolbarButton {
                                    id: kindButton
                                    readonly property var kinds: [
                                        { value: "video", icon: "movie", label: Translation.tr("Video") },
                                        { value: "scene", icon: "landscape", label: Translation.tr("Scene") },
                                        { value: "all", icon: "category", label: Translation.tr("Video and Scene") }
                                    ]
                                    readonly property var current: kinds.find(k => k.value === WorkshopWallpapers.kind) ?? kinds[0]
                                    visible: workshopToolbar.online
                                    implicitWidth: height
                                    text: current.icon
                                    onClicked: {
                                        const i = kinds.findIndex(k => k.value === WorkshopWallpapers.kind)
                                        WorkshopWallpapers.setKind(kinds[(i + 1) % kinds.length].value)
                                    }
                                    StyledToolTip {
                                        text: Translation.tr("Type: %1 (click to change)").arg(kindButton.current.label)
                                    }
                                }

                                // Anime only
                                IconToolbarButton {
                                    visible: workshopToolbar.online
                                    implicitWidth: height
                                    text: "face_3"
                                    toggled: WorkshopWallpapers.tag === "Anime"
                                    onClicked: WorkshopWallpapers.setTag(WorkshopWallpapers.tag === "Anime" ? "" : "Anime")
                                    StyledToolTip {
                                        text: WorkshopWallpapers.tag === "Anime" ? Translation.tr("Anime only: on") : Translation.tr("Anime only: off")
                                    }
                                }

                                // Mature content filter (NSFW)
                                IconToolbarButton {
                                    implicitWidth: height
                                    text: "18_up_rating"
                                    toggled: WorkshopWallpapers.mature
                                    onClicked: WorkshopWallpapers.setMature(!WorkshopWallpapers.mature)
                                    StyledToolTip {
                                        text: WorkshopWallpapers.mature
                                            ? Translation.tr("Mature content: shown (click to hide)")
                                            : Translation.tr("Mature content: hidden (click to show)")
                                    }
                                }

                                IconToolbarButton {
                                    implicitWidth: height
                                    text: root.useDarkMode ? "dark_mode" : "light_mode"
                                    onClicked: root.useDarkMode = !root.useDarkMode
                                    StyledToolTip {
                                        text: Translation.tr("Toggle light/dark mode for applied wallpaper")
                                    }
                                }

                                // Requirements checklist (warning icon when something required is missing)
                                IconToolbarButton {
                                    implicitWidth: height
                                    text: WorkshopWallpapers.requiredFailing > 0 ? "warning" : "fact_check"
                                    toggled: gridLoader.item?.showRequirements ?? false
                                    onClicked: { if (gridLoader.item) gridLoader.item.toggleRequirements() }
                                    StyledToolTip {
                                        text: WorkshopWallpapers.requiredFailing > 0
                                            ? Translation.tr("Requirements: %1 missing (click to see)").arg(WorkshopWallpapers.requiredFailing)
                                            : Translation.tr("Requirements")
                                    }
                                }

                                IconToolbarButton {
                                    implicitWidth: height
                                    text: "refresh"
                                    onClicked: { WorkshopWallpapers.refreshLibraryInfo(); WorkshopWallpapers.refresh() }
                                    StyledToolTip { text: Translation.tr("Refresh") }
                                }
                            }
                        }

                        Loader {
                            active: root.source === "wallhaven"
                            visible: active
                            sourceComponent: Toolbar {
                                id: wallhavenToolbar

                                property bool _searchFieldReady: false

                                Timer {
                                    id: searchDebounce
                                    interval: 500
                                    onTriggered: WallhavenSearch.search(wallhavenSearchField.text, 1)
                                }

                                ToolbarTextField {
                                    id: wallhavenSearchField
                                    Component.onDestruction: if (root.activeFilterField === wallhavenSearchField) root.activeFilterField = null
                                    text: WallhavenSearch.currentQuery
                                    placeholderText: Translation.tr("Search Wallhaven...")
                                    Layout.preferredWidth: 220
                                    onTextChanged: {
                                        if (wallhavenToolbar._searchFieldReady)
                                            searchDebounce.restart()
                                    }
                                    onAccepted: {
                                        searchDebounce.stop()
                                        WallhavenSearch.search(text, 1)
                                    }
                                    onActiveFocusChanged: root.filterFieldFocused = activeFocus
                                    Keys.onPressed: event => {
                                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                            event.accepted = true
                                            return
                                        }
                                        event.accepted = false
                                    }
                                    Component.onCompleted: {
                                        root.activeFilterField = wallhavenSearchField
                                        Qt.callLater(() => wallhavenToolbar._searchFieldReady = true)
                                    }
                                }

                                RowLayout {
                                    visible: WallhavenSearch.currentResults.length > 0
                                    spacing: 4

                                    IconToolbarButton {
                                        implicitWidth: height
                                        enabled: !WallhavenSearch.fetching && WallhavenSearch.currentPage > 1
                                        text: "chevron_left"
                                        onClicked: WallhavenSearch.previousPage()
                                    }

                                    ToolbarTextField {
                                        id: wallhavenPageField
                                        implicitWidth: Math.max(40, wallhavenPageField.contentWidth + 24)
                                        horizontalAlignment: Text.AlignHCenter
                                        text: WallhavenSearch.currentPage.toString()
                                        font.pixelSize: Appearance.font.pixelSize.small
                                        inputMethodHints: Qt.ImhDigitsOnly
                                        validator: IntValidator { bottom: 1; top: WallhavenSearch.lastPage }
                                        onAccepted: {
                                            const p = parseInt(text);
                                            if (p > 0 && p <= WallhavenSearch.lastPage) {
                                                WallhavenSearch.search(WallhavenSearch.currentQuery, p);
                                            } else {
                                                text = WallhavenSearch.currentPage.toString();
                                            }
                                        }
                                        Connections {
                                            target: WallhavenSearch
                                            function onSearchCompleted() {
                                                wallhavenPageField.text = WallhavenSearch.currentPage.toString();
                                            }
                                        }
                                    }

                                    StyledText {
                                        text: "/ " + WallhavenSearch.lastPage
                                        font.pixelSize: Appearance.font.pixelSize.small
                                        color: Appearance.colors.colSubtext
                                    }

                                    IconToolbarButton {
                                        implicitWidth: height
                                        enabled: !WallhavenSearch.fetching && WallhavenSearch.currentPage < WallhavenSearch.lastPage
                                        text: "chevron_right"
                                        onClicked: WallhavenSearch.nextPage()
                                    }
                                }

                                IconToolbarButton {
                                    implicitWidth: height
                                    text: "tune"
                                    toggled: gridLoader.item?.showSettings
                                    onClicked: { if (gridLoader.item) gridLoader.item.toggleSettings() }
                                    StyledToolTip {
                                        text: Translation.tr("Wallhaven search settings")
                                    }
                                }

                                IconToolbarButton {
                                    implicitWidth: height
                                    text: root.useDarkMode ? "dark_mode" : "light_mode"
                                    onClicked: root.useDarkMode = !root.useDarkMode
                                    StyledToolTip {
                                        text: Translation.tr("Toggle light/dark mode for applied wallpaper")
                                    }
                                }

                                IconToolbarButton {
                                    implicitWidth: height
                                    text: "refresh"
                                    onClicked: WallhavenSearch.search(WallhavenSearch.currentQuery, 1)
                                    StyledToolTip {
                                        text: Translation.tr("Refresh search results")
                                    }
                                }
                            }
                        }

                        ToolbarPairedFab {
                            iconText: "close"
                            onClicked: {
                                Wallpapers.stopPreview();
                                GlobalStates.wallpaperSelectorOpen = false;
                            }
                        }
                    }
                }
            }
        }
    }

    Connections {
        target: GlobalStates
        function onWallpaperSelectorOpenChanged() {
            if (GlobalStates.wallpaperSelectorOpen && monitorIsFocused) {
                if (root.source === "local")
                    root.activeFilterField?.forceActiveFocus()
                else
                    root.forceActiveFocus()
            } else if (!GlobalStates.wallpaperSelectorOpen) {
                sortMenuPopup.open = false;
                Wallpapers.stopPreview();
                WallhavenSearch.clearQuery();
            }
        }
    }

    Connections {
        target: Wallpapers
        function onChanged() {
            if (Config.options.wallpaperSelector.closeAfterSelection)
                GlobalStates.wallpaperSelectorOpen = false;
        }
    }
}
