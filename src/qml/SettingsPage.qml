// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts

WorkspacePage {
    id: page
    objectName: "settings"

    enum Section { General, Destinations, PasswordChannels, Help, About }

    property int section: SettingsPage.General
    property string initialKey: ""
    property var pendingAction: null
    readonly property bool hasPendingEdits: settingsCard.item !== null && settingsCard.item.hasChanges === true

    function confirmLeave(action) {
        if (hasPendingEdits) {
            pendingAction = action;
            discardDialog.open();
        } else {
            action();
        }
    }

    ColumnLayout {
        width: parent.width
        spacing: 14

        QQC.Label {
            Layout.fillWidth: true
            text: qsTr("Settings")
            font.pixelSize: 30
            font.weight: Font.Bold
        }

        Flow {
            Layout.fillWidth: true
            spacing: 7

            Repeater {
                model: [
                    qsTr("General"), qsTr("Destinations"), qsTr("Password channels"),
                    qsTr("Help"), qsTr("About")
                ]
                delegate: ActionButton {
                    required property int index
                    required property string modelData
                    text: modelData
                    highlighted: page.section === index
                    onClicked: {
                        if (page.section !== index) {
                            page.confirmLeave(() => {
                                page.initialKey = "";
                                page.section = index;
                            });
                        }
                    }
                }
            }
        }

        QQC.Pane {
            Layout.fillWidth: true
            padding: page.width > 550 ? 20 : 13
            background: Rectangle {
                radius: 9
                color: "#f8fafd"
                border.color: page.palette.mid
            }

            contentItem: Loader {
                id: settingsCard
                sourceComponent: {
                    switch (page.section) {
                    case SettingsPage.Destinations: return destinationSettings;
                    case SettingsPage.PasswordChannels: return passwordSettings;
                    case SettingsPage.Help: return helpContent;
                    case SettingsPage.About: return aboutContent;
                    default: return generalContent;
                    }
                }
            }
        }
    }

    Component {
        id: generalContent

        ColumnLayout {
            spacing: 12

            SectionTitle { text: qsTr("General") }
            QQC.Label { text: qsTr("Interface language"); font.weight: Font.DemiBold }
            ChoiceField {
                Layout.fillWidth: true
                model: Backend.languages
                currentIndex: Backend.languageIndex
                onActivated: (index) => Backend.languageIndex = index
                Accessible.name: qsTr("Interface language")
            }
        }
    }

    Component {
        id: destinationSettings
        ProfileSettings { sendMode: false; initialKey: page.initialKey }
    }

    Component {
        id: passwordSettings
        ProfileSettings { sendMode: true; initialKey: page.initialKey }
    }

    Component {
        id: helpContent

        ColumnLayout {
            spacing: 12

            SectionTitle { text: qsTr("Prepare and send a delivery") }
            Paragraph {
                text: qsTr("Add files or folders, choose ZIP or 7z, and select where the archive should go. Absand generates a password for encrypted archives. Keep the password if you need to open the archive later.")
            }
            Paragraph {
                text: qsTr("Choose a separate password channel, or copy the password from the result window and share it yourself. If a transfer fails, Absand keeps the local archive and skips password delivery.")
            }
            SectionTitle { text: qsTr("Open an archive") }
            Paragraph {
                text: qsTr("In the archive browser, open a ZIP or 7z file, enter its password if prompted, then select the items you want to extract.")
            }
            SectionTitle { text: qsTr("Set up delivery profiles") }
            Paragraph {
                text: qsTr("Use Destinations or Password channels to set up a service. Save its settings, then choose the profile and recipient when preparing a delivery.")
            }
            ActionButton {
                text: qsTr("Read the online guide")
                onClicked: Qt.openUrlExternally("https://github.com/Linux-Alex/Absand#readme")
            }
        }
    }

    Component {
        id: aboutContent

        ColumnLayout {
            spacing: 13
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Image {
                    source: "qrc:/icons/absand.png"
                    Layout.preferredWidth: 62
                    Layout.preferredHeight: 62
                    fillMode: Image.PreserveAspectFit
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    SectionTitle { text: qsTr("About Absand") }
                    Paragraph { text: qsTr("Version %1").arg(Backend.applicationVersion) }
                }
            }

            Paragraph {
                text: qsTr("Absand packages files in encrypted archives and delivers their passwords through a separate channel.")
            }

            Flow {
                Layout.fillWidth: true
                spacing: 7
                ActionButton {
                    text: qsTr("Source code")
                    onClicked: Qt.openUrlExternally("https://github.com/Linux-Alex/Absand")
                }
                ActionButton {
                    text: qsTr("Report an issue")
                    onClicked: Qt.openUrlExternally("https://github.com/Linux-Alex/Absand/issues")
                }
                ActionButton {
                    text: qsTr("License")
                    onClicked: Qt.openUrlExternally("https://github.com/Linux-Alex/Absand/blob/main/LICENSE")
                }
            }
        }
    }

    QQC.Dialog {
        id: discardDialog
        title: qsTr("Discard changes?")
        modal: true
        parent: QQC.Overlay.overlay
        anchors.centerIn: parent
        width: parent ? Math.min(parent.width - 36, 420) : 420

        contentItem: Paragraph {
            text: qsTr("This profile has unsaved changes.")
        }
        footer: QQC.DialogButtonBox {
            ActionButton {
                text: qsTr("Keep editing")
                onClicked: discardDialog.close()
            }
            ActionButton {
                text: qsTr("Discard changes")
                onClicked: {
                    const action = page.pendingAction;
                    discardDialog.close();
                    if (action)
                        action();
                }
            }
        }
        onClosed: page.pendingAction = null
    }

    component SectionTitle: QQC.Label {
        Layout.fillWidth: true
        font.pixelSize: 21
        font.weight: Font.DemiBold
        wrapMode: Text.WordWrap
    }

    component Paragraph: QQC.Label {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
    }
}
