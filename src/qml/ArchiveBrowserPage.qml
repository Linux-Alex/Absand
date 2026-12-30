// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Dialogs
import QtQuick.Layouts

WorkspacePage {
    id: page

    objectName: "archiveBrowser"

    // Paths of the entries the user ticked.
    property var selectedPaths: []
    property string message: ""
    property string pendingArchive: ""

    function togglePath(path) {
        var list = page.selectedPaths.slice();
        var index = list.indexOf(path);
        if (index >= 0) {
            list.splice(index, 1);
        } else {
            list.push(path);
        }
        page.selectedPaths = list;
    }

    function isSelected(path) {
        return page.selectedPaths.indexOf(path) >= 0;
    }

    function clearSelection() {
        page.selectedPaths = [];
    }

    function openPath(path) {
        page.clearSelection();
        page.pendingArchive = "";
        page.message = Browser.openArchive(path, "");
        if (Browser.passwordRequired)
            page.askPassword(path);
    }

    function askPassword(path) {
        page.pendingArchive = path;
        passwordDialog.errorText = "";
        passwordField.clear();
        passwordDialog.open();
    }

    function applyPassword() {
        if (!passwordField.length)
            return;
        const error = Browser.openArchive(page.pendingArchive, passwordField.text);
        passwordField.clear();
        if (error.length) {
            passwordDialog.errorText = error;
            passwordField.forceActiveFocus();
        } else {
            page.message = "";
            page.pendingArchive = "";
            page.clearSelection();
            passwordDialog.close();
        }
    }

    FileDialog {
        id: openDialog
        title: qsTr("Open archive")
        nameFilters: [ qsTr("Archives (*.7z *.zip)"), qsTr("All files (*)") ]
        onAccepted: page.openPath(Backend.localPath(selectedFile))
    }

    FileDialog {
        id: addDialog
        title: qsTr("Select files to add")
        fileMode: FileDialog.OpenFiles
        onAccepted: {
            page.message = Browser.addFiles(selectedFiles.map(url => Backend.localPath(url)));
            page.clearSelection();
        }
    }

    FolderDialog {
        id: extractDialog
        title: qsTr("Choose the extraction folder")
        currentFolder: Browser.archiveFolder
        onAccepted: {
            page.message = Browser.extractPaths(page.selectedPaths,
                                                Backend.localPath(selectedFolder));
        }
    }

    QQC.Dialog {
        id: passwordDialog
        property string errorText: ""
        title: qsTr("Archive password")
        modal: true
        parent: QQC.Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 440)
        onOpened: passwordField.forceActiveFocus()
        onClosed: passwordField.clear()

        footer: QQC.DialogButtonBox {
            ActionButton {
                text: qsTr("Cancel")
                onClicked: passwordDialog.close()
            }
            ActionButton {
                text: qsTr("Unlock")
                highlighted: true
                enabled: passwordField.length > 0
                onClicked: page.applyPassword()
            }
        }

        contentItem: ColumnLayout {
            QQC.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("This archive is encrypted. Enter its password.")
            }
            InputField {
                id: passwordField
                Layout.fillWidth: true
                echoMode: TextInput.Password
                placeholderText: qsTr("Password")
                Accessible.name: qsTr("Password")
                onAccepted: page.applyPassword()
            }
            QQC.Label {
                Layout.fillWidth: true
                visible: passwordDialog.errorText.length > 0
                text: passwordDialog.errorText
                color: "#9b3228"
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
        }
    }

    ColumnLayout {
        width: parent.width
        spacing: 14

        QQC.Label {
            Layout.fillWidth: true
            text: qsTr("Archive browser")
            font.pixelSize: 30
            font.weight: Font.Bold
        }

        Flow {
            Layout.fillWidth: true
            spacing: 6

            ActionButton {
                text: qsTr("Open archive")
                highlighted: true
                onClicked: openDialog.open()
            }
            ActionButton {
                text: qsTr("Add files")
                visible: Browser.archiveOpen
                enabled: Browser.archiveOpen && !Browser.passwordRequired
                onClicked: addDialog.open()
            }
            ActionButton {
                text: qsTr("Extract")
                visible: Browser.archiveOpen
                enabled: page.selectedPaths.length > 0 && !Browser.passwordRequired
                onClicked: extractDialog.open()
            }
            ActionButton {
                text: qsTr("Copy paths")
                visible: Browser.archiveOpen
                enabled: page.selectedPaths.length > 0
                onClicked: Browser.copyPaths(page.selectedPaths)
            }
            ActionButton {
                text: qsTr("Set password")
                visible: Browser.archiveEncrypted || page.pendingArchive.length > 0
                onClicked: page.askPassword(page.pendingArchive || Browser.archivePath)
            }
            ActionButton {
                text: qsTr("Refresh")
                visible: Browser.archiveOpen
                enabled: Browser.archiveOpen
                onClicked: {
                    page.message = Browser.refresh();
                    page.clearSelection();
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true

            InputField {
                Layout.fillWidth: true
                readOnly: true
                text: Browser.archivePath
                placeholderText: qsTr("Open an archive to browse its contents")
            }
            InputField {
                Layout.preferredWidth: 156
                placeholderText: qsTr("Filter")
                visible: Browser.archiveOpen
                text: Browser.filterText
                Accessible.name: qsTr("Filter")
                onTextEdited: Browser.filterText = text
            }
        }

        QQC.Label {
            Layout.fillWidth: true
            visible: Browser.archiveOpen
            opacity: 0.7
            text: Browser.statusText
            textFormat: Text.PlainText
        }

        QQC.Label {
            Layout.fillWidth: true
            visible: page.message.length > 0
            text: page.message
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
        }

        ListView {
            id: entryList
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(225, page.height - 230)
            visible: Browser.archiveOpen
            clip: true
            model: Browser.entries
            QQC.ScrollBar.vertical: QQC.ScrollBar {}

            delegate: QQC.ItemDelegate {
                id: entry
                width: ListView.view.width
                highlighted: page.isSelected(model.path)
                onClicked: page.togglePath(model.path)

                background: Rectangle {
                    color: entry.highlighted || entry.hovered ? entry.palette.alternateBase : entry.palette.base
                    border.color: entry.palette.highlight
                    border.width: entry.visualFocus ? 1 : 0
                }

                contentItem: RowLayout {
                    spacing: 6

                    QQC.CheckBox {
                        checked: page.isSelected(model.path)
                        Accessible.name: model.name
                        onToggled: page.togglePath(model.path)
                    }

                    QQC.Label {
                        Layout.fillWidth: true
                        text: model.name
                        textFormat: Text.PlainText
                        elide: Text.ElideMiddle
                        leftPadding: model.depth * 14
                    }

                    QQC.Label {
                        text: model.sizeText
                        opacity: 0.6
                    }
                    QQC.Label {
                        visible: page.width >= 680
                        text: model.modifiedText
                        opacity: 0.6
                    }
                }
            }
        }

        QQC.Label {
            Layout.fillWidth: true
            visible: Browser.archiveOpen && Browser.matchingCount === 0
            text: qsTr("No matching entries.")
            opacity: 0.7
        }


    }
}
