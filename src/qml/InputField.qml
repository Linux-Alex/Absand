// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC

QQC.TextField {
    id: control
    implicitHeight: Math.max(35, contentHeight + topPadding + bottomPadding)
    leftPadding: 9
    rightPadding: 9

    background: Rectangle {
        radius: 6
        color: control.enabled ? control.palette.base : control.palette.window
        border.color: control.activeFocus ? control.palette.highlight : control.palette.mid
        border.width: control.activeFocus ? 2 : 1
    }
}
