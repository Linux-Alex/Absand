// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC

QQC.ComboBox {
    id: control
    property int glyph: -1

    implicitHeight: Math.max(35, implicitContentHeight + topPadding + bottomPadding)
    leftPadding: glyph < 0 ? 10 : 36
    rightPadding: 32

    indicator: Text {
        x: control.width - width - 11
        y: (control.height - height) / 2
        text: control.popup.visible ? "▴" : "▾"
        font.pixelSize: 14
        color: control.palette.buttonText
    }

    delegate: QQC.ItemDelegate {
        id: option
        required property int index

        width: ListView.view ? ListView.view.width : control.width
        text: control.textAt(index)
        highlighted: control.highlightedIndex === index
        horizontalPadding: 10
        implicitHeight: Math.max(34, implicitContentHeight + topPadding + bottomPadding)

        contentItem: QQC.Label {
            text: option.text
            color: control.palette.text
            font.weight: option.index === control.currentIndex ? Font.DemiBold : Font.Normal
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: 5
            color: option.highlighted || option.hovered ? control.palette.alternateBase : "transparent"
        }
    }

    popup: QQC.Popup {
        y: control.height + 4
        width: control.width
        padding: 5
        implicitHeight: Math.min(options.contentHeight, 280) + topPadding + bottomPadding
        background: Rectangle {
            radius: 8
            color: control.palette.base
            border.color: control.palette.mid
        }

        contentItem: ListView {
            id: options
            clip: true
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            QQC.ScrollBar.vertical: QQC.ScrollBar {}
        }
    }

    background: Rectangle {
        radius: 6
        color: !control.enabled ? control.palette.window : control.down ? "#e4e9f6"
            : control.hovered ? "#f6f8ff" : control.palette.base
        border.color: control.visualFocus ? control.palette.highlight : control.palette.mid
        border.width: control.visualFocus ? 2 : 1

        WorkspaceIcon {
            anchors.left: parent.left
            anchors.leftMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            visible: control.glyph >= 0
            glyph: Math.max(0, control.glyph)
            size: 17
        }
    }
}
