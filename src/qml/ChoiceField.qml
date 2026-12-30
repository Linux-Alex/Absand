// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC

QQC.ComboBox {
    id: control
    implicitHeight: Math.max(35, implicitContentHeight + topPadding + bottomPadding)
    leftPadding: 9

    background: Rectangle {
        radius: 5
        color: !control.enabled ? control.palette.window : control.down ? "#eee8dc"
            : control.hovered ? "#fffcf6" : control.palette.base
        border.color: control.visualFocus ? control.palette.highlight : "#c8c0b4"
        border.width: control.visualFocus ? 2 : 1
    }
}
