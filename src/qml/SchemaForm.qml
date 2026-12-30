// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Dialogs
import QtQuick.Layouts

/**
 * Renders a plugin configuration schema (the ConfigField list the plugins
 * declare) with native Qt Quick controls. Because the plugins describe their
 * settings instead of building widgets, both front ends share one definition.
 */
ColumnLayout {
    id: form

    property var schema: []
    property var values: ({})

    signal edited(string key, var value)

    spacing: 7

    function valueOf(key, fallback) {
        if (form.values === undefined || form.values === null) {
            return fallback;
        }
        var value = form.values[key];
        return (value === undefined || value === null) ? fallback : value;
    }

    FolderDialog {
        id: directoryDialog
        property string targetKey: ""
        onAccepted: form.edited(targetKey, Backend.localPath(selectedFolder))
    }

    FileDialog {
        id: fileDialog
        property string targetKey: ""
        property bool saving: false
        fileMode: saving ? FileDialog.SaveFile : FileDialog.OpenFile
        onAccepted: form.edited(targetKey, Backend.localPath(selectedFile))
    }

    Repeater {
        model: form.schema

        delegate: ColumnLayout {
            id: block
            Layout.fillWidth: true
            spacing: 7

            readonly property var field: modelData
            readonly property string fieldType: field ? field.type : "text"
            readonly property var fieldDefault: (field && field.defaultValue !== undefined
                                                  && field.defaultValue !== null)
                                                  ? field.defaultValue : ""
            readonly property var currentValue: form.valueOf(field.key, fieldDefault)

            // Bool fields put their label next to the switch.
            QQC.CheckBox {
                Layout.fillWidth: true
                visible: block.fieldType === "bool"
                text: block.field.label
                checked: block.currentValue === true
                onToggled: form.edited(block.field.key, checked)
            }

            QQC.Label {
                visible: block.fieldType !== "bool"
                text: block.field.label + (block.field.required ? " *" : "")
                font.bold: false
                opacity: 0.85
            }

            QQC.Label {
                Layout.fillWidth: true
                visible: block.field.help && block.field.help.length > 0 && block.fieldType !== "bool"
                text: block.field.help
                opacity: 0.6
                wrapMode: Text.WordWrap
                font.pointSize: Math.max(9, Qt.application.font.pointSize - 1)
            }

            // Choice
            ChoiceField {
                Layout.fillWidth: true
                visible: block.fieldType === "choice"
                model: block.field.choices.map((value, index) => ({
                    value: value,
                    label: block.field.choiceLabels[index]
                }))
                currentIndex: block.field.choices.indexOf(block.currentValue.toString())
                textRole: "label"
                valueRole: "value"
                onActivated: (index) => form.edited(block.field.key, block.field.choices[index])


            }

            // Multiline. TextArea gained textEdited() only in newer Qt releases,
            // so textChanged() with an equality guard is used instead.
            QQC.TextArea {
                Layout.fillWidth: true
                visible: block.fieldType === "multiline"
                text: block.currentValue.toString()
                placeholderText: block.field.placeholder
                wrapMode: TextEdit.Wrap
                onTextChanged: {
                    if (visible && text !== block.currentValue.toString()) {
                        form.edited(block.field.key, text);
                    }
                }
            }

            // Single line (text, password, integer) with an optional browse button
            RowLayout {
                Layout.fillWidth: true
                visible: block.fieldType !== "choice" && block.fieldType !== "bool"
                         && block.fieldType !== "multiline"

                InputField {
                    id: lineEdit
                    Layout.fillWidth: true
                    text: block.currentValue.toString()
                    placeholderText: block.field.placeholder
                    Accessible.name: block.field.label
                    echoMode: block.fieldType === "password" ? TextInput.Password : TextInput.Normal
                    inputMethodHints: block.fieldType === "integer" ? Qt.ImhDigitsOnly : Qt.ImhNone
                    validator: block.fieldType === "integer" ? intValidator : null
                    onTextEdited: form.edited(block.field.key, text)
                }

                ActionButton {
                    visible: block.field.browse && block.field.browse.length > 0
                    text: qsTr("Browse...")
                    onClicked: {
                        if (block.field.browse === "directory") {
                            directoryDialog.targetKey = block.field.key;
                            directoryDialog.open();
                        } else {
                            fileDialog.targetKey = block.field.key;
                            fileDialog.saving = block.field.browse === "saveFile";
                            fileDialog.open();
                        }
                    }
                }
            }

            QQC.Label {
                Layout.fillWidth: true
                visible: block.field.recipient
                text: qsTr("This value can also be changed in the main window.")
                opacity: 0.55
                wrapMode: Text.WordWrap
                font.pointSize: Math.max(9, Qt.application.font.pointSize - 1)
            }

            QQC.MenuSeparator { Layout.fillWidth: true }
        }
    }

    IntValidator {
        id: intValidator
        bottom: 1
        top: 65535
    }
}
