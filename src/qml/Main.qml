// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Dialogs
import QtQuick.Layouts

QQC.ApplicationWindow {
    id: window

    title: qsTr("Absand %1").arg(Backend.applicationVersion)
    visible: true
    width: 1280
    height: 850
    minimumWidth: 560
    minimumHeight: 520
    color: "#e9eef5"

    readonly property color ink: "#171f32"
    readonly property color muted: "#49556d"
    readonly property color line: "#c5cfdd"
    readonly property color paper: "#f8fafd"
    readonly property color accent: "#433fc4"
    readonly property color mist: "#e9eaff"
    readonly property color danger: "#9b3228"
    readonly property bool fullSidebar: width >= 1120

    palette.window: window.color
    palette.windowText: ink
    palette.base: "#ffffff"
    palette.alternateBase: mist
    palette.text: ink
    palette.button: "#f1f4f9"
    palette.buttonText: ink
    palette.highlight: accent
    palette.highlightedText: "#ffffff"
    palette.mid: "#98a7be"
    palette.placeholderText: muted

    function navigate(view, settings) {
        while (pages.depth > 1)
            pages.pop(QQC.StackView.Immediate);
        if (view)
            pages.push(view, settings || {}, QQC.StackView.Immediate);
    }

    function openSettings(sendMode, key) {
        navigate(settingsPage, { sendMode: sendMode, initialKey: key || "" });
    }

    onClosing: (event) => {
        if (Backend.busy)
            event.accepted = false;
    }

    Shortcut {
        sequence: "Alt+Left"
        enabled: pages.depth > 1 && !Backend.busy
        onActivated: window.navigate(null)
    }

    Rectangle {
        id: sidebar
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        width: window.fullSidebar ? 214 : 62
        gradient: Gradient {
            GradientStop { position: 0; color: "#1d2739" }
            GradientStop { position: 1; color: "#151d2b" }
        }

        ColumnLayout {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: window.fullSidebar ? 12 : 7
            spacing: 6
            enabled: !Backend.busy

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 7
                Layout.bottomMargin: 10
                Layout.leftMargin: window.fullSidebar ? 6 : 0
                spacing: 9

                Image {
                    source: "qrc:/icons/absand-mark.png"
                    Layout.preferredWidth: window.fullSidebar ? 55 : 48
                    Layout.preferredHeight: window.fullSidebar ? 55 : 48
                    fillMode: Image.PreserveAspectFit
                    Accessible.name: qsTr("Absand")
                }

                QQC.Label {
                    visible: window.fullSidebar
                    text: qsTr("Absand")
                    color: "#f8faff"
                    font.pixelSize: 26
                    font.weight: Font.Bold
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 3
                Layout.bottomMargin: 13
                Layout.preferredHeight: 1
                color: "#506079"
            }

            NavButton {
                text: qsTr("Prepare")
                glyph: WorkspaceIcon.NavigationBox
                selected: pages.depth === 1
                onClicked: window.navigate(null)
            }

            NavButton {
                text: qsTr("Archive browser")
                glyph: WorkspaceIcon.NavigationFolder
                selected: pages.depth > 1 && pages.currentItem.objectName === "archiveBrowser"
                onClicked: {
                    if (!selected)
                        window.navigate(browserPage);
                }
            }

            NavButton {
                id: settingsButton
                text: qsTr("Settings")
                glyph: WorkspaceIcon.Settings
                selected: pages.depth > 1 && pages.currentItem.objectName === "settings"
                onClicked: menu.open()

                QQC.Menu {
                    id: menu
                    x: parent.width + 8
                    QQC.MenuItem {
                        text: qsTr("Destination settings")
                        onTriggered: window.openSettings(false)
                    }
                    QQC.MenuItem {
                        text: qsTr("Password delivery settings")
                        onTriggered: window.openSettings(true)
                    }
                    QQC.MenuSeparator {}
                    Repeater {
                        model: Backend.languages
                        delegate: QQC.MenuItem {
                            required property int index
                            required property string modelData
                            text: modelData
                            checkable: true
                            checked: Backend.languageIndex === index
                            onTriggered: Backend.languageIndex = index
                        }
                    }
                }
            }
        }
    }

    QQC.StackView {
        id: pages
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: sidebar.right
        anchors.right: parent.right
        initialItem: composer
    }

    Component {
        id: composer

        Item {
            id: draft

            readonly property bool wide: width >= 870
            readonly property int sideMargin: wide ? 22 : 15

            QQC.ScrollView {
                id: draftScroll
                anchors.fill: parent
                anchors.bottomMargin: footer.height
                contentWidth: availableWidth
                QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff

                ColumnLayout {
                    width: Math.min(draftScroll.availableWidth - 2 * draft.sideMargin, 1320)
                    x: (draftScroll.availableWidth - width) / 2
                    spacing: 15
                    enabled: !Backend.busy

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 17
                        Layout.bottomMargin: 7
                        spacing: 14

                        Rectangle {
                            Layout.preferredWidth: 50
                            Layout.preferredHeight: 50
                            radius: 11
                            color: "#dfe4ff"

                            WorkspaceIcon {
                                anchors.centerIn: parent
                                glyph: WorkspaceIcon.Box
                                size: 33
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            QQC.Label {
                                Layout.fillWidth: true
                                text: qsTr("Prepare a delivery")
                                color: window.ink
                                font.pixelSize: draft.wide ? 36 : 28
                                font.weight: Font.Bold
                                wrapMode: Text.WordWrap
                            }

                            QQC.Label {
                                Layout.fillWidth: true
                                text: qsTr("Package your files, then share the archive password through a separate channel.")
                                color: window.muted
                                font.pixelSize: 14
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    GridLayout {
                        id: cards
                        Layout.fillWidth: true
                        columns: draft.wide ? 2 : 1
                        columnSpacing: 15
                        rowSpacing: 15

                        Panel {
                            Layout.fillWidth: true
                            Layout.preferredWidth: draft.wide ? 480 : 0
                            Layout.fillHeight: draft.wide

                            SectionHeading { text: qsTr("Files to archive"); glyph: WorkspaceIcon.Folder }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Backend.inputCount ? 54 : 157
                                radius: 9
                                color: dropTarget.containsDrag ? "#dce1ff" : "#eef0ff"

                                Canvas {
                                    anchors.fill: parent
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const radius = 9;
                                        const right = width - 1;
                                        const bottom = height - 1;
                                        ctx.beginPath();
                                        ctx.moveTo(radius, 1);
                                        ctx.lineTo(right - radius, 1);
                                        ctx.quadraticCurveTo(right, 1, right, radius);
                                        ctx.lineTo(right, bottom - radius);
                                        ctx.quadraticCurveTo(right, bottom, right - radius, bottom);
                                        ctx.lineTo(radius, bottom);
                                        ctx.quadraticCurveTo(1, bottom, 1, bottom - radius);
                                        ctx.lineTo(1, radius);
                                        ctx.quadraticCurveTo(1, 1, radius, 1);
                                        ctx.setLineDash([6, 4]);
                                        ctx.strokeStyle = "#777ed5";
                                        ctx.lineWidth = 1;
                                        ctx.stroke();
                                    }
                                }

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 28
                                    spacing: 8

                                    WorkspaceIcon {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        visible: !Backend.inputCount
                                        glyph: WorkspaceIcon.DropArchive
                                        size: 58
                                    }

                                    QQC.Label {
                                        width: parent.width
                                        text: dropTarget.containsDrag ? qsTr("Release to add")
                                            : Backend.inputCount ? Backend.inputSummary
                                            : qsTr("Drop files or folders here")
                                        color: window.ink
                                        font.weight: Font.DemiBold
                                        font.pixelSize: 16
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap
                                    }

                                    QQC.Label {
                                        width: parent.width
                                        visible: !Backend.inputCount && !dropTarget.containsDrag
                                        text: qsTr("Or use the buttons below.")
                                        color: window.muted
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                }

                                DropArea {
                                    id: dropTarget
                                    objectName: "fileDropArea"
                                    anchors.fill: parent
                                    property var incomingUrls: []

                                    onEntered: (drag) => {
                                        // Some desktop drag sources only supply the URLs during hover.
                                        incomingUrls = Array.from(drag.urls);
                                        drag.accepted = drag.hasUrls;
                                    }
                                    onExited: incomingUrls = []
                                    onDropped: (drop) => {
                                        const urls = Array.from(drop.urls);
                                        const paths = urls.length ? urls : incomingUrls;
                                        incomingUrls = [];
                                        if (paths.length) {
                                            Backend.addLocalUrls(paths);
                                            drop.acceptProposedAction();
                                        } else {
                                            drop.accepted = false;
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                ActionButton {
                                    text: qsTr("Add files...")
                                    glyph: WorkspaceIcon.Add
                                    onClicked: filesDialog.open()
                                }
                                ActionButton {
                                    text: qsTr("Add folder...")
                                    glyph: WorkspaceIcon.Browse
                                    onClicked: folderDialog.open()
                                }
                                Item { Layout.fillWidth: true }
                                ActionButton {
                                    text: qsTr("Clear all")
                                    visible: Backend.inputCount > 1
                                    onClicked: Backend.clearFiles()
                                }
                            }

                            ListView {
                                id: fileList
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.min(280, Backend.inputCount * 52)
                                visible: Backend.inputCount > 0
                                clip: true
                                model: Backend.inputModel
                                QQC.ScrollBar.vertical: QQC.ScrollBar {}

                                delegate: QQC.ItemDelegate {
                                    id: fileRow
                                    required property int index
                                    required property string name
                                    required property string path
                                    width: fileList.width
                                    height: 52
                                    text: name
                                    onClicked: fileList.currentIndex = index
                                    background: Rectangle {
                                        radius: 5
                                        color: fileRow.visualFocus || fileRow.hovered ? window.mist : "transparent"
                                        border.color: window.accent
                                        border.width: fileRow.visualFocus ? 1 : 0
                                    }
                                    QQC.ToolTip.visible: hovered
                                    QQC.ToolTip.text: path
                                    Keys.onDeletePressed: Backend.removeFile(index)

                                    contentItem: RowLayout {
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2
                                            QQC.Label {
                                                Layout.fillWidth: true
                                                text: fileRow.name
                                                textFormat: Text.PlainText
                                                elide: Text.ElideMiddle
                                            }
                                            QQC.Label {
                                                Layout.fillWidth: true
                                                text: fileRow.path
                                                textFormat: Text.PlainText
                                                color: window.muted
                                                font.pixelSize: 11
                                                elide: Text.ElideMiddle
                                            }
                                        }
                                        QQC.ToolButton {
                                            text: "×"
                                            font.pixelSize: 20
                                            Accessible.name: qsTr("Remove %1").arg(fileRow.name)
                                            QQC.ToolTip.text: qsTr("Remove")
                                            QQC.ToolTip.visible: hovered
                                            onClicked: Backend.removeFile(fileRow.index)
                                        }
                                    }
                                }
                            }

                            QQC.Label {
                                visible: text.length > 0
                                text: Backend.totalSizeText
                                color: window.muted
                            }
                        }

                        Panel {
                            Layout.fillWidth: true
                            Layout.preferredWidth: draft.wide ? 480 : 0

                            Layout.fillHeight: draft.wide

                            SectionHeading { text: qsTr("Archive protection"); glyph: WorkspaceIcon.Shield }

                            RowLayout {
                                Layout.fillWidth: true
                                FieldLabel { text: qsTr("Format") }
                                ChoiceField {
                                    Layout.fillWidth: true
                                    model: Backend.formats
                                    textRole: "name"
                                    currentIndex: Backend.formatIndex
                                    onActivated: (index) => Backend.chooseArchiveFormat(index)
                                    Accessible.name: qsTr("Format")
                                }
                            }

                            QQC.Switch {
                                id: encryptionSwitch
                                spacing: 9
                                text: qsTr("Encrypt the archive")
                                indicator: Rectangle {
                                    x: encryptionSwitch.leftPadding
                                    y: (encryptionSwitch.height - height) / 2
                                    implicitWidth: 42
                                    implicitHeight: 23
                                    radius: height / 2
                                    color: encryptionSwitch.checked ? window.accent : "#a8b2c5"
                                    opacity: encryptionSwitch.enabled ? 1 : 0.55
                                    border.color: window.ink
                                    border.width: encryptionSwitch.visualFocus ? 1 : 0

                                    Rectangle {
                                        x: encryptionSwitch.checked ? parent.width - width - 3 : 3
                                        y: 3
                                        width: 17
                                        height: 17
                                        radius: width / 2
                                        color: "#ffffff"
                                    }
                                }
                                checked: Backend.encrypt
                                enabled: Backend.formatSupportsEncryption
                                onToggled: Backend.encrypt = checked
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                visible: Backend.encrypt
                                spacing: 6

                                FieldLabel {
                                    text: qsTr("Archive password")
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    InputField {
                                        Layout.fillWidth: true
                                        text: Backend.password
                                        echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
                                        Accessible.name: qsTr("Archive password")
                                        onTextEdited: Backend.password = text
                                    }
                                    ActionButton {
                                        id: reveal
                                        glyph: WorkspaceIcon.Eye
                                        checkable: true
                                        text: checked ? qsTr("Hide") : qsTr("Show")
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    ActionButton {
                                        text: qsTr("Generate")
                                        glyph: WorkspaceIcon.Refresh
                                        onClicked: {
                                            reveal.checked = false;
                                            Backend.generatePassword();
                                        }
                                    }
                                    ActionButton {
                                        text: qsTr("Copy")
                                        glyph: WorkspaceIcon.Copy
                                        enabled: Backend.password.length > 0
                                        onClicked: Backend.copyPassword()
                                    }
                                    Item { Layout.fillWidth: true }
                                    RowLayout {
                                        spacing: 4
                                        WorkspaceIcon { glyph: WorkspaceIcon.Lock; size: 16 }
                                        QQC.Label {
                                            text: Backend.encryptionMethods.join(", ")
                                            color: window.muted
                                        }
                                    }
                                }
                            }
                        }

                        Panel {
                            Layout.fillWidth: true
                            Layout.preferredWidth: draft.wide ? 480 : 0

                            RowLayout {
                                Layout.fillWidth: true
                                SectionHeading { text: qsTr("Archive destination"); glyph: WorkspaceIcon.Download }
                                Item { Layout.fillWidth: true }
                                QQC.ToolButton {
                                    text: qsTr("Configure...")
                                    enabled: Backend.destinationIndex >= 0
                                    onClicked: window.openSettings(false, destinationSelect.currentValue)
                                }
                            }

                            ChoiceField {
                                id: destinationSelect
                                glyph: WorkspaceIcon.Drive
                                Layout.fillWidth: true
                                model: Backend.destinations
                                textRole: "name"
                                valueRole: "key"
                                currentIndex: Backend.destinationIndex
                                onActivated: (index) => Backend.destinationIndex = index
                                Accessible.name: qsTr("Archive destination")
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                visible: Backend.destinationProfiles.length > 1
                                FieldLabel { text: qsTr("Profile") }
                                ChoiceField {
                                    Layout.fillWidth: true
                                    model: Backend.destinationProfiles
                                    currentIndex: Backend.destinationProfiles.indexOf(Backend.destinationProfile)
                                    onActivated: (index) => Backend.destinationProfile = Backend.destinationProfiles[index]
                                    Accessible.name: qsTr("Profile")
                                }
                            }

                            FieldLabel {
                                visible: Backend.destinationHasTarget
                                text: Backend.destinationTargetLabel
                            }
                            InputField {
                                Layout.fillWidth: true
                                visible: Backend.destinationHasTarget
                                text: Backend.destinationTarget
                                placeholderText: Backend.destinationTargetPlaceholder
                                Accessible.name: Backend.destinationTargetLabel
                                onTextEdited: Backend.destinationTarget = text
                            }

                            FieldLabel {
                                text: destinationSelect.currentValue === "local_folder"
                                    ? qsTr("Save folder") : qsTr("Local copy folder")
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                InputField {
                                    id: saveFolder
                                    Layout.fillWidth: true
                                    text: Backend.destinationFolder
                                    Accessible.name: qsTr("Save folder")
                                    onEditingFinished: Backend.destinationFolder = text
                                }
                                ActionButton {
                                    text: qsTr("Browse...")
                                    glyph: WorkspaceIcon.Browse
                                    onClicked: outputFolderDialog.open()
                                }
                            }

                            FieldLabel { text: qsTr("File name") }
                            InputField {
                                Layout.fillWidth: true
                                text: Backend.outputFileName
                                placeholderText: qsTr("Archive name")
                                Accessible.name: qsTr("File name")
                                onTextEdited: Backend.outputFileName = text
                            }
                        }

                        Panel {
                            Layout.fillWidth: true
                            Layout.preferredWidth: draft.wide ? 480 : 0
                            Layout.fillHeight: draft.wide

                            RowLayout {
                                Layout.fillWidth: true
                                SectionHeading { text: qsTr("Separate password delivery"); glyph: WorkspaceIcon.Key }
                                Item { Layout.fillWidth: true }
                                QQC.ToolButton {
                                    text: qsTr("Configure...")
                                    visible: Backend.encrypt && Backend.channelIndex > 0
                                             && channelSelect.currentValue !== "clipboard"
                                    onClicked: window.openSettings(true, channelSelect.currentValue)
                                }
                            }

                            QQC.Label {
                                Layout.fillWidth: true
                                color: window.muted
                                wrapMode: Text.WordWrap
                                text: Backend.encrypt
                                    ? qsTr("Choose a different channel from the one carrying the archive.")
                                    : qsTr("Turn on archive encryption to choose a password channel.")
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                visible: Backend.encrypt
                                ChoiceField {
                                    id: channelSelect
                                    glyph: WorkspaceIcon.Plane
                                    Layout.fillWidth: true
                                    model: Backend.channels
                                    textRole: "name"
                                    valueRole: "key"
                                    currentIndex: Backend.channelIndex
                                    onActivated: (index) => Backend.channelIndex = index
                                    Accessible.name: qsTr("Password channel")
                                }
                                ChoiceField {
                                    Layout.fillWidth: true
                                    visible: Backend.channelProfiles.length > 1
                                    model: Backend.channelProfiles
                                    currentIndex: Backend.channelProfiles.indexOf(Backend.channelProfile)
                                    onActivated: (index) => Backend.channelProfile = Backend.channelProfiles[index]
                                    Accessible.name: qsTr("Profile")
                                }
                            }

                            FieldLabel {
                                visible: Backend.encrypt && Backend.channelHasRecipient
                                text: Backend.channelRecipientLabel
                            }
                            InputField {
                                Layout.fillWidth: true
                                visible: Backend.encrypt && Backend.channelHasRecipient
                                text: Backend.channelRecipient
                                placeholderText: Backend.channelRecipientPlaceholder
                                Accessible.name: Backend.channelRecipientLabel
                                onTextEdited: Backend.channelRecipient = text
                            }
                        }
                    }

                    Panel {
                        Layout.fillWidth: true

                        GridLayout {
                            Layout.fillWidth: true
                            columns: draft.wide ? 2 : 1
                            columnSpacing: 12
                            rowSpacing: 8

                            Route {
                                text: qsTr("Route 1 · Archive")
                                detail: Backend.destinationName || qsTr("Choose an archive destination")
                                glyph: WorkspaceIcon.RouteArchive
                                tint: "#ddf3f0"
                            }

                            Route {
                                text: qsTr("Route 2 · Password")
                                detail: Backend.encrypt ? Backend.channelName : qsTr("Encryption off")
                                glyph: WorkspaceIcon.Key
                                tint: "#e9e8fc"
                            }
                        }
                    }

                    Item { Layout.preferredHeight: 6 }
                }
            }

            Rectangle {
                id: footer
                anchors.bottom: parent.bottom
                width: parent.width
                height: footerContent.implicitHeight + 24
                color: "#eef2f8"

                Rectangle {
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    color: window.line
                }

                ColumnLayout {
                    id: footerContent
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: draft.sideMargin
                    anchors.rightMargin: draft.sideMargin
                    spacing: 6

                    QQC.ProgressBar {
                        Layout.fillWidth: true
                        visible: Backend.busy
                        from: 0
                        to: 100
                        value: Backend.progress
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 18

                        WorkspaceIcon {
                            glyph: WorkspaceIcon.Check
                            size: 22
                            visible: Backend.encrypt && !Backend.busy && !Backend.statusText.length
                        }

                        QQC.Label {
                            Layout.fillWidth: true
                            text: Backend.statusText.length ? Backend.statusText
                                : (Backend.encrypt ? qsTr("Encryption on  ·  %1").arg(Backend.channelIndex
                                                    ? Backend.channelName : qsTr("Share password manually"))
                                                   : qsTr("Encryption off"))
                            color: !Backend.busy && !Backend.encrypt ? window.danger : window.ink
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                        }

                        PrimaryButton {
                            Layout.minimumWidth: draft.wide ? 202 : 0
                            glyph: WorkspaceIcon.BoxAdd
                            text: Backend.busy ? qsTr("Working...") : qsTr("Create archive")
                            enabled: !Backend.busy && Backend.inputCount > 0 && Backend.formats.length > 0
                            onClicked: {
                                Backend.destinationFolder = saveFolder.text;
                                Backend.startArchive();
                            }
                            QQC.ToolTip.text: qsTr("Add files or folders first.")
                            QQC.ToolTip.visible: hovered && Backend.inputCount === 0
                        }
                    }
                }
            }
        }
    }

    Component { id: settingsPage; SettingsPage {} }
    Component { id: browserPage; ArchiveBrowserPage {} }

    FileDialog {
        id: filesDialog
        title: qsTr("Select files to archive")
        fileMode: FileDialog.OpenFiles
        onAccepted: Backend.addLocalUrls(selectedFiles)
    }

    FolderDialog {
        id: folderDialog
        title: qsTr("Select a folder to archive")
        onAccepted: Backend.addLocalUrls([selectedFolder])
    }

    FolderDialog {
        id: outputFolderDialog
        title: qsTr("Select the folder for the archive")
        onAccepted: Backend.destinationFolder = Backend.localPath(selectedFolder)
    }

    QQC.Dialog {
        id: resultDialog
        property string copied: ""

        modal: true
        title: Backend.resultTitle
        parent: QQC.Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(window.width - 56, 590)
        padding: 18
        background: Rectangle {
            radius: 10
            color: window.paper
            border.color: window.line
        }
        header: QQC.Label {
            text: resultDialog.title
            padding: 18
            bottomPadding: 2
            color: window.ink
            font.pixelSize: 22
            font.weight: Font.DemiBold
        }
        visible: Backend.resultVisible
        closePolicy: QQC.Popup.CloseOnEscape
        onClosed: {
            copied = "";
            Backend.dismissResult();
        }

        contentItem: ColumnLayout {
            spacing: 14
            QQC.Label {
                Layout.fillWidth: true
                text: Backend.resultDetails
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
            QQC.Label {
                Layout.fillWidth: true
                visible: Backend.resultProblems.length > 0
                text: Backend.resultProblems
                color: window.danger
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
            QQC.Label {
                Layout.fillWidth: true
                visible: resultDialog.copied.length > 0
                text: resultDialog.copied
                color: window.muted
            }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                ActionButton {
                    text: qsTr("Open save folder")
                    onClicked: Backend.openResultFolder()
                }
                ActionButton {
                    text: qsTr("Copy password")
                    visible: Backend.resultHasPassword
                    onClicked: {
                        Backend.copyPassword();
                        resultDialog.copied = Backend.statusText;
                    }
                }
                ActionButton {
                    text: qsTr("Copy link")
                    visible: Backend.resultShareLink.length > 0
                    onClicked: {
                        Backend.copyShareLink();
                        resultDialog.copied = Backend.statusText;
                    }
                }
                PrimaryButton {
                    text: qsTr("Close")
                    onClicked: resultDialog.close()
                }
            }
        }
    }

    component Panel: QQC.Pane {
        padding: 16
        background: Rectangle {
            radius: 9
            border.color: window.line
            gradient: Gradient {
                GradientStop { position: 0; color: "#fcfdff" }
                GradientStop { position: 1; color: "#f1f5fa" }
            }
        }
        default property alias fields: panelContent.data
        contentItem: Item {
            implicitWidth: panelContent.implicitWidth
            implicitHeight: panelContent.implicitHeight
            ColumnLayout {
                id: panelContent
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: 9
            }
        }
    }

    component SectionHeading: RowLayout {
        id: heading
        property alias text: caption.text
        required property int glyph
        spacing: 8

        WorkspaceIcon { glyph: heading.glyph; size: 25 }
        QQC.Label {
            id: caption
            Layout.fillWidth: true
            color: window.ink
            font.pixelSize: 20
            font.weight: Font.Bold
            wrapMode: Text.WordWrap
        }
    }

    component FieldLabel: QQC.Label {
        color: window.ink
        font.weight: Font.DemiBold
    }

    component Route: QQC.Pane {
        id: route
        required property string text
        required property string detail
        required property color tint
        required property int glyph
        Layout.fillWidth: true
        Layout.preferredWidth: 440
        Layout.fillHeight: true
        padding: 10

        background: Rectangle { radius: 8; color: route.tint }
        contentItem: RowLayout {
            spacing: 10
            WorkspaceIcon { glyph: route.glyph; size: 33 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                QQC.Label {
                    Layout.fillWidth: true
                    text: route.text
                    color: window.ink
                    font.weight: Font.Bold
                    font.pixelSize: 16
                }
                QQC.Label {
                    Layout.fillWidth: true
                    text: route.detail
                    color: window.muted
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                }
            }
        }
    }

    component NavButton: QQC.Button {
        id: nav
        required property int glyph
        property bool selected: false
        Layout.fillWidth: true
        horizontalPadding: window.fullSidebar ? 11 : 0
        implicitHeight: 42
        QQC.ToolTip.visible: hovered && !window.fullSidebar
        QQC.ToolTip.text: text

        contentItem: RowLayout {
            spacing: 10

            WorkspaceIcon {
                glyph: nav.glyph
                size: 22
                Layout.alignment: window.fullSidebar ? Qt.AlignLeft : Qt.AlignHCenter
            }

            QQC.Label {
                visible: window.fullSidebar
                Layout.fillWidth: true
                text: nav.text
                color: "#f2f5ff"
                elide: Text.ElideRight
                font.weight: nav.selected ? Font.DemiBold : Font.Normal
                font.pixelSize: 14
            }
        }
        background: Rectangle {
            radius: 8
            color: nav.down ? "#3835ab" : nav.selected ? "#4948c0" : nav.hovered ? "#2a3650" : "transparent"
            border.width: nav.visualFocus || nav.selected ? 1 : 0
            border.color: nav.visualFocus ? "#c4caff" : "#686bd4"
        }
    }

    component PrimaryButton: ActionButton {
        id: action
        highlighted: true
        glyphSize: 21
        disabledTextColor: "#ffffff"
        horizontalPadding: 17
        verticalPadding: 8
        implicitHeight: 43
        font.pixelSize: 15
        font.weight: Font.Bold

        background: Rectangle {
            radius: 8
            color: !action.enabled ? "#7075ad" : action.down ? "#332f9c"
                : action.hovered ? "#504dd3" : window.accent
            border.width: action.visualFocus ? 2 : 1
            border.color: action.visualFocus ? window.ink : action.enabled ? "#3530a8" : "#6b70a6"
        }
    }
}
