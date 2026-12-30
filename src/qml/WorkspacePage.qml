// SPDX-License-Identifier: MPL-2.0

import QtQuick
import QtQuick.Controls as QQC

QQC.ScrollView {
    id: page
    default property alias pageContent: body.data
    contentWidth: availableWidth
    contentHeight: body.implicitHeight + 48
    QQC.ScrollBar.horizontal.policy: QQC.ScrollBar.AlwaysOff

    Column {
        id: body
        width: Math.min(page.availableWidth - 48, 920)
        x: (page.availableWidth - width) / 2
        y: 24
        spacing: 16
    }
}
