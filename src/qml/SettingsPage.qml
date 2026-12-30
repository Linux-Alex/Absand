// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts

WorkspacePage {
    id: page
    objectName: "settings"
    property string initialKey: ""

    property bool sendMode: true
    property var plugins: []
    property int pluginIndex: 0
    property var profiles: []
    property string profile: ""
    property var values: ({})
    property string message: ""
    property bool messageIsError: false

    function reload() {
        plugins = Backend.pluginSettings(sendMode);
        if (plugins.length === 0) {
            return;
        }
        if (pluginIndex >= plugins.length) {
            pluginIndex = 0;
        }

        var current = plugins[pluginIndex];
        profiles = current.profiles;
        profile = current.activeProfile;
        values = current.values;
        message = "";
    }

    function loadValues() {
        if (plugins.length === 0) {
            return;
        }
        values = Backend.profileValues(sendMode, plugins[pluginIndex].key, profile);
    }

    Component.onCompleted: {
        const options = Backend.pluginSettings(sendMode);
        const initialIndex = options.findIndex(option => option.key === initialKey);
        pluginIndex = Math.max(0, initialIndex);
        reload();
    }

    function save() {
        if (plugins.length === 0) {
            return;
        }
        var error = Backend.saveProfileValues(sendMode, plugins[pluginIndex].key, profile, values);
        if (error.length > 0) {
            page.message = error;
            page.messageIsError = true;
        } else {
            page.reload();
            page.message = qsTr("Settings saved.");
            page.messageIsError = false;
        }
    }

    ColumnLayout {
        width: parent.width
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            QQC.Label {
                Layout.fillWidth: true
                text: page.sendMode ? qsTr("Password delivery settings") : qsTr("Destination settings")
                font.family: "serif"
                font.pixelSize: 32
                wrapMode: Text.WordWrap
            }
            ActionButton {
                text: qsTr("Save")
                highlighted: true
                enabled: page.plugins.length > 0
                onClicked: page.save()
            }
        }

        QQC.Label {
            Layout.fillWidth: true
            visible: page.message.length > 0
            color: page.messageIsError ? "#9b3228" : "#365b48"
            text: page.message
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
        }

        RowLayout {
            Layout.fillWidth: true
            QQC.Label { text: page.sendMode ? qsTr("Channel") : qsTr("Destination") }
            ChoiceField {
                Layout.fillWidth: true
                model: page.plugins
                textRole: "name"
                currentIndex: page.pluginIndex
                onActivated: (index) => {
                    page.pluginIndex = index;
                    page.reload();
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            QQC.Label { text: qsTr("Profile") }
            ChoiceField {
                Layout.fillWidth: true
                model: page.profiles
                currentIndex: Math.max(0, page.profiles.indexOf(page.profile))
                onActivated: (index) => {
                    page.profile = page.profiles[index];
                    Backend.selectProfile(page.sendMode, page.plugins[page.pluginIndex].key, page.profile);
                    page.loadValues();
                    page.message = "";
                }
            }
            ActionButton {
                text: qsTr("New")
                icon.name: "list-add"
                onClicked: {
                    nameDialog.renaming = false;
                    nameDialog.open();
                }
            }
            ActionButton {
                text: qsTr("Rename")
                icon.name: "edit-rename"
                enabled: page.profiles.length > 0
                onClicked: {
                    nameDialog.renaming = true;
                    nameDialog.open();
                }
            }
            ActionButton {
                text: qsTr("Delete")
                icon.name: "edit-delete"
                enabled: page.profiles.length > 1
                onClicked: deleteDialog.open()
            }
        }

        QQC.MenuSeparator { Layout.fillWidth: true }

        SchemaForm {
            id: form
            Layout.fillWidth: true
            schema: page.plugins.length > 0 ? page.plugins[page.pluginIndex].schema : []
            values: page.values
            onEdited: (key, value) => {
                page.values = Object.assign({}, page.values, { [key]: value });
                page.message = "";
            }
        }


    }

    QQC.Dialog {
        id: nameDialog
        property bool renaming: false
        title: renaming ? qsTr("Rename profile") : qsTr("New profile")
        modal: true
        parent: QQC.Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 400)
        standardButtons: QQC.Dialog.Ok | QQC.Dialog.Cancel

        onOpened: {
            nameField.text = nameDialog.renaming ? page.profile : "";
            nameField.forceActiveFocus();
        }
        onAccepted: {
            if (page.plugins.length === 0) {
                return;
            }
            var key = page.plugins[page.pluginIndex].key;
            var error = nameDialog.renaming
                ? Backend.renameProfile(page.sendMode, key, page.profile, nameField.text)
                : Backend.createProfile(page.sendMode, key, nameField.text, page.profile);
            if (error.length > 0) {
                page.message = error;
                page.messageIsError = true;
            } else {
                page.reload();
            }
        }

        contentItem: ColumnLayout {
            InputField {
                id: nameField
                Layout.fillWidth: true
                placeholderText: qsTr("Profile name")
            }
        }
    }

    QQC.Dialog {
        id: deleteDialog
        title: qsTr("Delete profile")
        modal: true
        parent: QQC.Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 400)
        standardButtons: QQC.Dialog.Ok | QQC.Dialog.Cancel

        onAccepted: {
            if (page.plugins.length === 0) {
                return;
            }
            var error = Backend.deleteProfile(page.sendMode, page.plugins[page.pluginIndex].key, page.profile);
            if (error.length > 0) {
                page.message = error;
                page.messageIsError = true;
            } else {
                page.reload();
            }
        }

        contentItem: QQC.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: qsTr("Delete the profile \"%1\"?").arg(page.profile)
        }
    }
}
