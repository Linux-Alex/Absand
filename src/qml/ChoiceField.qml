// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC

QQC.ComboBox {
    id: control
    property int glyph: -1

    implicitHeight: Math.max(35, implicitContentHeight + topPadding + bottomPadding)
    leftPadding: glyph < 0 ? 10 : 36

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
