import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: root
    property var bottle: null
    property bool busy: false

    signal startClicked()
    signal spiceClicked()
    signal hibernateClicked()
    signal shutdownClicked()
    signal forceOffClicked()
    signal resetClicked()
    signal deleteClicked()

    implicitHeight: headRow.implicitHeight

    readonly property bool hasBottle: bottle !== null && bottle !== undefined
    readonly property bool isRun: hasBottle && bottle.state === "running"
    readonly property bool isHib: hasBottle && bottle.state === "hibernated"
    readonly property bool isOff: hasBottle && bottle.state === "shut off"
    readonly property bool hasKids: hasBottle && bottle.children && bottle.children.length > 0
    readonly property bool isProt: hasBottle && Boolean(bottle.protected)

    RowLayout {
        id: headRow
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        spacing: 20

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                text: root.hasBottle ? root.bottle.name : "沒有 Bottle"
                font.family: Theme.sansFont
                font.pixelSize: 24
                font.weight: Font.Bold
                color: Theme.text
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.family: Theme.sansFont
                font.pixelSize: 13
                color: root.isRun ? Theme.accent : (root.isHib ? Theme.sleep : Theme.muted)
                text: {
                    if (!root.hasBottle) return "按左上角「新建」建立第一個 Windows Bottle。"
                    var b = root.bottle
                    var parts = [Theme.stateZh(b.state)]
                    if (b.backing_name) parts.push("父層 " + b.backing_name)
                    if (b.ip) parts.push(b.ip)
                    if (b.vsock_cid) parts.push("VSOCK CID " + b.vsock_cid)
                    if (b.has_children || (b.children && b.children.length > 0)) {
                        parts.push("子層：" + b.children.join(", "))
                    }
                    return parts.join(" · ")
                }
            }
        }

        RowLayout {
            visible: root.hasBottle
            Layout.alignment: Qt.AlignTop
            spacing: 8

            StyledButton {
                text: root.isHib ? "喚醒" : "開機"
                kind: "primary"
                enabled: !root.busy && (root.isOff || root.isHib) && !root.hasKids
                tip: root.hasKids ? "有子層依賴，不可開機" : ""
                onClicked: root.startClicked()
            }
            StyledButton {
                text: "完整桌面"
                tip: "用 SPICE 視窗開啟整個 Windows 桌面"
                enabled: !root.busy && root.isRun
                onClicked: root.spiceClicked()
            }
            StyledButton {
                text: "休眠"
                tip: "先暫停檔案服務並整理佇列，再存下狀態、釋放記憶體"
                enabled: !root.busy && root.isRun
                onClicked: root.hibernateClicked()
            }
            StyledButton {
                text: "關機"
                enabled: !root.busy && root.isRun
                onClicked: root.shutdownClicked()
            }
            StyledButton {
                id: btnMore
                text: "更多 ▾"
                enabled: !root.busy
                onClicked: moreMenu.open()

                Menu {
                    id: moreMenu
                    y: btnMore.height + 4
                    background: Rectangle {
                        color: Theme.raised
                        border.color: Theme.edge
                        border.width: 1
                        radius: 6
                    }
                    MenuItem {
                        text: "強制斷電…"
                        enabled: root.isRun || root.isHib
                        onTriggered: root.forceOffClicked()
                        contentItem: Text { text: parent.text; color: parent.enabled ? Theme.text : Theme.faint; font.family: Theme.sansFont; font.pixelSize: 13 }
                        background: Rectangle { color: parent.highlighted ? Theme.select : "transparent"; radius: 4 }
                    }
                    MenuSeparator { contentItem: Rectangle { implicitHeight: 1; color: Theme.line } }
                    MenuItem {
                        text: "重置…"
                        enabled: root.isOff && !root.isProt && !root.hasKids
                        onTriggered: root.resetClicked()
                        contentItem: Text { text: parent.text; color: parent.enabled ? Theme.text : Theme.faint; font.family: Theme.sansFont; font.pixelSize: 13 }
                        background: Rectangle { color: parent.highlighted ? Theme.select : "transparent"; radius: 4 }
                    }
                    MenuItem {
                        text: "刪除…"
                        enabled: !root.isProt && !root.hasKids
                        onTriggered: root.deleteClicked()
                        contentItem: Text { text: parent.text; color: parent.enabled ? Theme.danger : Theme.faint; font.family: Theme.sansFont; font.pixelSize: 13 }
                        background: Rectangle { color: parent.highlighted ? Theme.select : "transparent"; radius: 4 }
                    }
                }
            }
        }
    }
}
