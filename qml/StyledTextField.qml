import QtQuick
import QtQuick.Controls.Basic

TextField {
    id: root
    property bool mono: false
    implicitHeight: 34
    leftPadding: 9
    rightPadding: 9
    topPadding: 5
    bottomPadding: 5
    color: enabled ? Theme.text : Theme.faint
    placeholderTextColor: Theme.faint
    selectionColor: Theme.select
    selectedTextColor: Theme.text
    font.family: mono ? Theme.monoFont : Theme.sansFont
    font.pixelSize: 13
    hoverEnabled: true

    background: Rectangle {
        radius: 6
        color: root.enabled ? Theme.field : "transparent"
        border.width: 1
        border.color: root.activeFocus ? Theme.accent : (root.hovered ? Theme.edge : Theme.line)
    }
}
