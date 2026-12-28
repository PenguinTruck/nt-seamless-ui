import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Dialog {
    id: root
    property string titleText: ""
    property string bodyText: ""
    property string verbText: "確定"
    property bool dangerAction: true
    property var onAcceptedCallback: null

    modal: true
    anchors.centerIn: parent
    width: 440
    padding: 20

    background: Rectangle {
        color: Theme.raised
        border.color: Theme.edge
        border.width: 1
        radius: 8
    }

    contentItem: ColumnLayout {
        spacing: 12
        Text {
            text: root.titleText
            font.family: Theme.sansFont
            font.pixelSize: 16
            font.weight: Font.Bold
            color: Theme.text
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Text {
            text: root.bodyText
            font.family: Theme.sansFont
            font.pixelSize: 13
            color: Theme.muted
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 8
            spacing: 8
            Item { Layout.fillWidth: true }
            StyledButton {
                text: "取消"
                onClicked: root.close()
            }
            StyledButton {
                text: root.verbText
                kind: root.dangerAction ? "danger" : "primary"
                onClicked: {
                    var cb = root.onAcceptedCallback
                    root.close()
                    if (cb) cb()
                }
            }
        }
    }
}
