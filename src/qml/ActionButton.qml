// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts

QQC.Button {
    id: control
    property int glyph: -1
    property int glyphSize: 17
    property color disabledTextColor: "#59657c"

    horizontalPadding: 11
    verticalPadding: 6
    implicitHeight: Math.max(34, implicitContentHeight + topPadding + bottomPadding)

    contentItem: RowLayout {
        spacing: 6
        WorkspaceIcon {
            visible: control.glyph >= 0
            glyph: Math.max(0, control.glyph)
            size: control.glyphSize
            opacity: control.enabled ? 1 : 0.45
        }
        QQC.Label {
            Layout.fillWidth: true
            text: control.text
            font: control.font
            color: !control.enabled ? control.disabledTextColor : control.highlighted
                ? control.palette.highlightedText : control.palette.buttonText
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    background: Rectangle {
        radius: 6
        color: !control.enabled ? control.palette.window : control.highlighted
            ? control.palette.highlight : control.down ? "#dde4f4"
            : control.hovered ? "#e9eef9" : control.palette.button
        border.color: control.visualFocus ? control.palette.highlight : control.palette.mid
        border.width: control.visualFocus ? 2 : 1
    }
}
