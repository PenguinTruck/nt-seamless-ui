import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Item {
    id: root
    property var bottle: null
    property var subkeys: []
    property var values: []
    property string regMode: ""
    property bool busy: false
    property alias keyText: edKey.text

    signal queryClicked(string keyPath)
    signal exportClicked(string keyPath)
    signal syncClicked(string action)

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 16
        anchors.bottomMargin: 16
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            StyledTextField {
                id: edKey
                Layout.fillWidth: true
                mono: true
                text: "HKCU\\Software"
                onAccepted: root.queryClicked(edKey.text.trim())
            }
            StyledButton {
                text: "上一層"
                enabled: !root.busy
                onClicked: {
                    var k = edKey.text.replace(/[\\/]+$/, "")
                    var idx = k.lastIndexOf("\\")
                    if (idx > 0) {
                        edKey.text = k.slice(0, idx)
                        root.queryClicked(edKey.text)
                    }
                }
            }
            StyledButton {
                text: "查詢"
                kind: "primary"
                enabled: !root.busy && root.bottle !== null
                onClicked: root.queryClicked(edKey.text.trim())
            }
            StyledButton {
                text: "匯出 .reg…"
                enabled: !root.busy && root.bottle !== null
                onClicked: root.exportClicked(edKey.text.trim())
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            StyledButton {
                kind: "quiet"; text: "HKCU\\Software"
                onClicked: { edKey.text = "HKCU\\Software"; root.queryClicked(edKey.text) }
            }
            StyledButton {
                kind: "quiet"; text: "HKLM\\SOFTWARE"
                onClicked: { edKey.text = "HKLM\\SOFTWARE"; root.queryClicked(edKey.text) }
            }
            StyledButton {
                kind: "quiet"; text: "Windows 版本"
                onClicked: {
                    edKey.text = "HKLM\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion"
                    root.queryClicked(edKey.text)
                }
            }
            Item { Layout.fillWidth: true }
            Text {
                text: root.regMode ? ("來源：" + root.regMode) : ""
                font.family: Theme.sansFont
                font.pixelSize: 12
                color: Theme.muted
            }
        }

        SplitView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            orientation: Qt.Horizontal

            handle: Rectangle {
                implicitWidth: 6
                color: "transparent"
                Rectangle { anchors.centerIn: parent; width: 1; height: parent.height; color: Theme.line }
            }

            Rectangle {
                SplitView.preferredWidth: 260
                SplitView.minimumWidth: 160
                color: Theme.field
                border.color: Theme.line
                border.width: 1
                radius: 6
                clip: true

                ListView {
                    anchors.fill: parent
                    anchors.margins: 4
                    model: root.subkeys
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    boundsMovement: Flickable.StopAtBounds
                    flickDeceleration: 8000
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 28
                        radius: 4
                        color: sm.containsMouse ? Theme.select : "transparent"
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            text: modelData
                            font.family: Theme.monoFont
                            font.pixelSize: 12
                            color: Theme.text
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: sm
                            anchors.fill: parent
                            hoverEnabled: true
                            onDoubleClicked: {
                                var base = edKey.text.replace(/[\\/]+$/, "")
                                edKey.text = base + "\\" + modelData
                                root.queryClicked(edKey.text)
                            }
                        }
                    }
                }
            }

            Rectangle {
                SplitView.fillWidth: true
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
                        height: 30
                        color: Theme.field
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10
                            Text { text: "名稱"; Layout.preferredWidth: 200; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
                            Text { text: "類型"; Layout.preferredWidth: 120; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
                            Text { text: "資料"; Layout.fillWidth: true; font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted }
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
                        model: root.values
                        delegate: Rectangle {
                            width: ListView.view.width
                            height: 30
                            color: index % 2 === 1 ? Qt.rgba(Theme.raised.r, Theme.raised.g, Theme.raised.b, 0.35) : "transparent"
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10
                                Text {
                                    text: modelData.name === "" ? "(Default)" : modelData.name
                                    Layout.preferredWidth: 200
                                    font.family: Theme.monoFont
                                    font.pixelSize: 12
                                    color: Theme.text
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: modelData.type || ""
                                    Layout.preferredWidth: 120
                                    font.family: Theme.monoFont
                                    font.pixelSize: 12
                                    color: Theme.muted
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: {
                                        var v = modelData.value
                                        if (Array.isArray(v)) return v.join(", ")
                                        if (v === null || v === undefined) return ""
                                        return String(v)
                                    }
                                    Layout.fillWidth: true
                                    font.family: Theme.monoFont
                                    font.pixelSize: 12
                                    color: Theme.text
                                    elide: Text.ElideRight
                                }
                            }
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
                        }
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: Theme.line }
        Text {
            text: root.bottle && root.bottle.reg_pending
                  ? ("偵測到 " + root.bottle.reg_pending_count + " 個來自 Wine 的待同步機碼，可套用到執行中的 Windows。")
                  : "目前沒有待同步的 Wine 登錄檔變更。"
            font.family: Theme.sansFont
            font.pixelSize: 12
            color: (root.bottle && root.bottle.reg_pending) ? Theme.warn : Theme.muted
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        RowLayout {
            spacing: 8
            StyledButton {
                text: "同步到 Wine"
                enabled: !root.busy && root.bottle !== null && root.bottle.state !== "running" && root.bottle.state !== "hibernated"
                onClicked: root.syncClicked("to_wine")
            }
            StyledButton {
                text: "從 Wine 收集變更"
                enabled: !root.busy && root.bottle !== null
                onClicked: root.syncClicked("from_wine")
            }
            StyledButton {
                text: "套用到執行中 Windows"
                kind: "primary"
                enabled: !root.busy && root.bottle !== null && root.bottle.state === "running"
                onClicked: root.syncClicked("apply_pending")
            }
        }
    }
}
