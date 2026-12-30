// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC

QQC.Button {
    id: control
    horizontalPadding: 12
    verticalPadding: 6
    implicitHeight: Math.max(34, implicitContentHeight + topPadding + bottomPadding)

    contentItem: QQC.Label {
        text: control.text
        font: control.font
        color: !control.enabled ? "#716c65" : control.highlighted
            ? control.palette.highlightedText : control.palette.buttonText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    background: Rectangle {
        radius: 5
        color: !control.enabled ? control.palette.window : control.highlighted
            ? control.palette.highlight : control.down ? "#e5ded2"
            : control.hovered ? "#f5ede1" : control.palette.button
        border.color: control.visualFocus ? control.palette.highlight : "#c8c0b4"
        border.width: control.visualFocus ? 2 : 1
    }
}
