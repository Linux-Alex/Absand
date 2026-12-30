// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Dialogs
import QtQuick.Layouts

QQC.ApplicationWindow {
    id: window

    title: qsTr("Absand %1").arg(Backend.applicationVersion)
    visible: true
    width: 1080
    height: 860
    minimumWidth: 560
    minimumHeight: 520
    color: "#f5f2eb"

    readonly property color ink: "#1d2c34"
    readonly property color muted: "#52616a"
    readonly property color line: "#dad5cb"
    readonly property color paper: "#fffcf6"
    readonly property color accent: "#994324"
    readonly property color mist: "#eaf0ec"
    readonly property color danger: "#9b3228"

    palette.window: window.color
    palette.windowText: ink
    palette.base: "#ffffff"
    palette.alternateBase: mist
    palette.text: ink
    palette.button: paper
    palette.buttonText: ink
    palette.highlight: accent
    palette.highlightedText: "#ffffff"
    palette.mid: line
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

    header: Rectangle {
        color: window.ink
        implicitHeight: 70

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            spacing: 10
            enabled: !Backend.busy

            Image {
                source: "qrc:/icons/absand.png"
                sourceSize.width: 42
                sourceSize.height: 42
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                fillMode: Image.PreserveAspectFit
            }

            QQC.Label {
                text: qsTr("Absand")
                color: "#fff6e8"
                font.pixelSize: 24
                font.weight: Font.DemiBold
            }

            Item { Layout.fillWidth: true }

            NavButton {
                text: qsTr("Prepare")
                selected: pages.depth === 1
                onClicked: window.navigate(null)
            }

            NavButton {
                text: qsTr("Archive browser")
                selected: pages.depth > 1 && pages.currentItem.objectName === "archiveBrowser"
                onClicked: {
                    if (!selected)
                        window.navigate(browserPage);
                }
            }

            NavButton {
                id: settingsButton
                text: qsTr("Settings")
                selected: menu.visible || (pages.depth > 1 && pages.currentItem.objectName === "settings")
                onClicked: menu.open()

                QQC.Menu {
                    id: menu
                    y: parent.height + 4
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
        anchors.fill: parent
        initialItem: composer
    }

    Component {
        id: composer

        Item {
            id: draft

            readonly property bool wide: width >= 820
            readonly property int sideMargin: wide ? 34 : 24

            QQC.ScrollView {
                id: draftScroll
                anchors.fill: parent
                anchors.bottomMargin: footer.height
                contentWidth: availableWidth
                QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff

                ColumnLayout {
                    width: Math.min(draftScroll.availableWidth - 2 * draft.sideMargin, 1120)
                    x: (draftScroll.availableWidth - width) / 2
                    spacing: 18
                    enabled: !Backend.busy

                    Item { Layout.preferredHeight: 8 }

                    QQC.Label {
                        Layout.fillWidth: true
                        text: qsTr("Prepare a delivery")
                        color: window.ink
                        font.family: "serif"
                        font.pixelSize: 42
                        font.weight: Font.DemiBold
                        wrapMode: Text.WordWrap
                    }

                    QQC.Label {
                        Layout.fillWidth: true
                        text: qsTr("Package your files, then share the archive password through a separate channel.")
                        color: window.muted
                        font.pixelSize: 15
                        wrapMode: Text.WordWrap
                    }

                    GridLayout {
                        id: cards
                        Layout.fillWidth: true
                        columns: draft.wide ? 2 : 1
                        columnSpacing: 18
                        rowSpacing: 18

                        Panel {
                            Layout.fillWidth: true
                            Layout.preferredWidth: draft.wide ? 510 : 0
                            Layout.alignment: Qt.AlignTop

                            SectionHeading { text: qsTr("Files to archive") }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Backend.inputCount ? 58 : 182
                                radius: 8
                                color: dropTarget.containsDrag ? "#f8e5d4" : window.mist
                                border.width: 1
                                border.color: dropTarget.containsDrag ? window.accent : "#cddad1"

                                Column {
                                    anchors.centerIn: parent
                                    width: parent.width - 28
                                    spacing: 8

                                    Image {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        visible: !Backend.inputCount
                                        width: 60
                                        height: 60
                                        source: "qrc:/icons/absand.png"
                                        fillMode: Image.PreserveAspectFit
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
                                    onClicked: filesDialog.open()
                                }
                                ActionButton {
                                    text: qsTr("Add folder...")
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
                            Layout.preferredWidth: draft.wide ? 455 : 0

                            Layout.alignment: Qt.AlignTop

                            SectionHeading { text: qsTr("Archive protection") }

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

                            QQC.CheckBox {
                                text: qsTr("Encrypt the archive")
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
                                        checkable: true
                                        text: checked ? qsTr("Hide") : qsTr("Show")
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    ActionButton {
                                        text: qsTr("Generate")
                                        onClicked: {
                                            reveal.checked = false;
                                            Backend.generatePassword();
                                        }
                                    }
                                    ActionButton {
                                        text: qsTr("Copy")
                                        enabled: Backend.password.length > 0
                                        onClicked: Backend.copyPassword()
                                    }
                                    Item { Layout.fillWidth: true }
                                    QQC.Label {
                                        text: Backend.encryptionMethods.join(", ")
                                        color: window.muted
                                    }
                                }
                            }
                        }

                        Panel {
                            Layout.fillWidth: true
                            Layout.preferredWidth: draft.wide ? 455 : 0

                            RowLayout {
                                Layout.fillWidth: true
                                SectionHeading { text: qsTr("Archive destination") }
                                Item { Layout.fillWidth: true }
                                QQC.ToolButton {
                                    text: qsTr("Configure...")
                                    enabled: Backend.destinationIndex >= 0
                                    onClicked: window.openSettings(false, destinationSelect.currentValue)
                                }
                            }

                            ChoiceField {
                                id: destinationSelect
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
                            Layout.preferredWidth: draft.wide ? 455 : 0
                            Layout.alignment: Qt.AlignTop

                            RowLayout {
                                Layout.fillWidth: true
                                SectionHeading { text: qsTr("Separate password delivery") }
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

                    Item { Layout.preferredHeight: 6 }
                }
            }

            Rectangle {
                id: footer
                anchors.bottom: parent.bottom
                width: parent.width
                height: footerContent.implicitHeight + 24
                color: window.paper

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
        topPadding: 17
        bottomPadding: 17
        leftPadding: 18
        rightPadding: 18
        background: Rectangle {
            radius: 10
            color: window.paper
            border.color: window.line
        }
        default property alias fields: panelContent.data
        contentItem: ColumnLayout {
            id: panelContent
            spacing: 9
        }
    }

    component SectionHeading: QQC.Label {
        color: window.ink
        font.pixelSize: 19
        font.weight: Font.DemiBold
    }

    component FieldLabel: QQC.Label {
        color: window.muted
        font.weight: Font.DemiBold
    }

    component NavButton: QQC.Button {
        id: nav
        property bool selected: false
        horizontalPadding: 12
        verticalPadding: 7
        implicitHeight: 36
        contentItem: Text {
            text: nav.text
            color: "#fff6e8"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.weight: nav.selected ? Font.DemiBold : Font.Normal
            font.pixelSize: 13
        }
        background: Rectangle {
            radius: 6
            color: nav.down || nav.selected ? "#40525a" : nav.hovered ? "#30444f" : "transparent"
            border.width: nav.visualFocus ? 2 : 0
            border.color: "#ffce94"
        }
    }

    component PrimaryButton: QQC.Button {
        id: action
        horizontalPadding: 22
        verticalPadding: 10
        implicitHeight: 42
        contentItem: Text {
            text: action.text
            color: action.enabled ? "#ffffff" : "#50565a"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
        background: Rectangle {
            radius: 6
            color: !action.enabled ? "#e5ded2" : action.down ? "#793419"
                : action.hovered ? "#87391b" : window.accent
            border.width: action.visualFocus ? 2 : 0
            border.color: window.ink
        }
    }
}
