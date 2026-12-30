// SPDX-License-Identifier: MPL-2.0

import QtQuick

Item {
    id: icon

    enum Glyph {
        Box, Folder, Shield, Download, Key, DropArchive, NavigationBox, NavigationFolder,
        Settings, Add, Browse, Refresh, Copy, Eye, Lock, Drive, Plane, RouteArchive, Check, BoxAdd
    }

    property int glyph: WorkspaceIcon.Box
    property int size: 22

    implicitWidth: size
    implicitHeight: size

    Image {
        anchors.fill: parent
        source: "qrc:/icons/workspace.png"
        sourceClipRect: Qt.rect(icon.glyph * 64, 0, 64, 64)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
