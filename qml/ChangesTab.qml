import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: root
    property var queueRows: []
    property bool showAll: false
    property string diffText: ""
    property bool busy: false
    property int selectedIndex: -1

    signal showAllToggled(bool on)
    signal refreshClicked()
    signal mergeClicked()
    signal rowSelected(int cid)
    signal takeClicked(int cid, string side)
    signal acceptClicked(int cid)
    signal undoClicked(int cid)

    readonly property var curRow: (selectedIndex >= 0 && selectedIndex < queueRows.length) ? queueRows[selectedIndex] : null
    readonly property bool hasCid: curRow !== null && curRow.cid > 0
    readonly property bool isBranch: hasCid && curRow.kind === "分岔"
    readonly property bool isWaiting: hasCid && curRow.rawState === "waiting"
    readonly property bool isSettled: hasCid && curRow.rawState === "resolved"

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 16
        anchors.bottomMargin: 16
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Text {
                text: "Linux 和 Windows 兩邊不一致的檔案，選一筆決定要留下哪一邊。"
                font.family: Theme.sansFont
                font.pixelSize: 13
                color: Theme.muted
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            StyledCheckBox {
                text: "顯示已處理紀錄"
                checked: root.showAll
                onToggled: root.showAllToggled(checked)
            }
            StyledButton {
                text: "自動合併文字檔"
                tip: "兩邊改到不同行的文字檔會直接合併"
                enabled: !root.busy && root.queueRows.length > 0
                onClicked: root.mergeClicked()
            }
            StyledButton {
                kind: "quiet"
                iconName: "refresh"
                tip: "重新整理變更"
                implicitWidth: 32
                leftPadding: 8; rightPadding: 8
                enabled: !root.busy
                onClicked: root.refreshClicked()
            }
        }

        // Empty state
        ColumnLayout {
            visible: root.queueRows.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 24
            spacing: 6
            Text { text: "沒有需要處理的變更"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text }
            Text {
                text: "休眠時寫入 C:\\，或兩邊改到同一個檔案時，會列在這裡。"
                font.family: Theme.sansFont; font.pixelSize: 13; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true
            }
            Item { Layout.fillHeight: true }
        }

        // Non-empty table + diff split
        SplitView {
            visible: root.queueRows.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            orientation: Qt.Vertical

            handle: Rectangle {
                implicitHeight: 5
                color: "transparent"
                Rectangle { anchors.centerIn: parent; width: parent.width; height: 1; color: Theme.line }
            }

            Rectangle {
                SplitView.preferredHeight: 240
                SplitView.minimumHeight: 120
                color: Theme.field
                border.color: Theme.line
                border.width: 1
                radius: 6
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        color: Theme.field
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8
                            Text { text: "編號"; Layout.preferredWidth: 46; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
                            Text { text: "類型"; Layout.preferredWidth: 76; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
                            Text { text: "動作"; Layout.preferredWidth: 68; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
                            Text { text: "狀態"; Layout.preferredWidth: 68; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
                            Text { text: "Windows 路徑"; Layout.fillWidth: true; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
                            Text { text: "原因"; Layout.preferredWidth: 180; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
                        }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        boundsMovement: Flickable.StopAtBounds
                        flickDeceleration: 8000
                        model: root.queueRows
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 34
                            color: index === root.selectedIndex ? Theme.select : (qm.containsMouse ? Theme.raised : "transparent")
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8
                                Text { text: modelData.cid > 0 ? String(modelData.cid) : ""; Layout.preferredWidth: 46; font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.text }
                                Text { text: modelData.kind; Layout.preferredWidth: 76; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.text; elide: Text.ElideRight }
                                Text { text: modelData.action; Layout.preferredWidth: 68; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.text; elide: Text.ElideRight }
                                Text {
                                    text: modelData.state
                                    Layout.preferredWidth: 68
                                    font.family: Theme.sansFont
                                    font.pixelSize: 12
                                    color: (modelData.rawState === "undecided" || modelData.rawState === "interrupted") ? Theme.warn : Theme.text
                                }
                                Text { text: modelData.path; Layout.fillWidth: true; font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.text; elide: Text.ElideMiddle }
                                Text { text: modelData.why; Layout.preferredWidth: 180; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted; elide: Text.ElideRight }
                            }
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
                            MouseArea {
                                id: qm
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    root.selectedIndex = index
                                    if (modelData.cid > 0) root.rowSelected(modelData.cid)
                                }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                SplitView.fillHeight: true
                SplitView.minimumHeight: 140
                spacing: 10

                RowLayout {
                    Layout.topMargin: 8
                    spacing: 8
                    StyledButton {
                        text: root.isBranch ? "套用分岔" : "保留 Linux 版本"
                        enabled: !root.busy && root.hasCid && !root.isSettled
                        onClicked: root.takeClicked(root.curRow.cid, "linux")
                    }
                    StyledButton {
                        text: root.isBranch ? "丟棄分岔" : "保留 Windows 版本"
                        enabled: !root.busy && root.hasCid && !root.isSettled
                        onClicked: root.takeClicked(root.curRow.cid, "windows")
                    }
                    StyledButton {
                        text: "檔案放開後套用"
                        tip: "Windows 程式正在使用這個檔案時，等它放開再套用 Linux 的變更"
                        enabled: !root.busy && root.hasCid && !root.isSettled && !root.isWaiting
                        onClicked: root.acceptClicked(root.curRow.cid)
                    }
                    StyledButton {
                        text: root.isWaiting ? "取消等待" : "撤回決定"
                        enabled: !root.busy && root.hasCid && (root.isWaiting || root.isSettled)
                        onClicked: root.undoClicked(root.curRow.cid)
                    }
                    Item { Layout.fillWidth: true }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Theme.field
                    border.color: Theme.line
                    border.width: 1
                    radius: 6
                    clip: true

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: 8
                        contentWidth: width
                        contentHeight: diffCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        boundsMovement: Flickable.StopAtBounds
                        flickDeceleration: 8000

                        Column {
                            id: diffCol
                            width: parent.width
                            Text {
                                visible: !root.diffText
                                text: "選一筆變更，這裡會顯示兩邊的差異。"
                                font.family: Theme.monoFont
                                font.pixelSize: 12
                                color: Theme.faint
                            }
                            Repeater {
                                model: root.diffText ? root.diffText.split("\n") : []
                                Text {
                                    width: diffCol.width
                                    text: modelData
                                    wrapMode: Text.WrapAnywhere
                                    font.family: Theme.monoFont
                                    font.pixelSize: 12
                                    color: {
                                        if (modelData.startsWith("@@")) return Theme.sleep
                                        if (modelData.startsWith("+") && !modelData.startsWith("+++")) return Theme.accent
                                        if (modelData.startsWith("-") && !modelData.startsWith("---")) return Theme.danger
                                        return Theme.text
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
