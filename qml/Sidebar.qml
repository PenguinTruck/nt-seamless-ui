import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: root
    property var layerRows: []
    property string selectedName: ""
    property var hostStatus: ({})
    property bool busy: false
    property string selectedGpu: "nvidia"

    signal selectBottle(string name)
    signal refreshClicked()
    signal createClicked()
    signal restartVkClicked(string gpu)
    signal installHelperClicked()

    color: Theme.side

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        spacing: 6

        // Header
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 14
            Layout.bottomMargin: 4
            spacing: 6

            Text {
                text: "Bottles"
                font.family: Theme.sansFont
                font.pixelSize: 17
                font.weight: Font.Bold
                color: Theme.text
                Layout.fillWidth: true
            }
            StyledButton {
                kind: "quiet"
                iconName: "refresh"
                iconSize: 15
                tip: "重新整理"
                implicitWidth: 32
                leftPadding: 8; rightPadding: 8
                enabled: !root.busy
                onClicked: root.refreshClicked()
            }
            StyledButton {
                text: "新建"
                iconName: "plus"
                iconSize: 14
                enabled: !root.busy
                onClicked: root.createClicked()
            }
        }

        // Bottle hierarchy list
        ListView {
            id: listView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            boundsMovement: Flickable.StopAtBounds
            flickDeceleration: 8000
            model: root.layerRows
            spacing: 2

            delegate: Item {
                id: rowItem
                width: listView.width
                readonly property bool isRoot: typeof modelData.item === "string"
                readonly property var bottle: isRoot ? null : modelData.item
                readonly property var guides: modelData.guides || []
                readonly property bool isSelected: !isRoot && bottle && bottle.name === root.selectedName
                height: isRoot ? 32 : 54

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    radius: 6
                    color: rowItem.isSelected ? Theme.select : (rowMouse.containsMouse && !rowItem.isRoot ? Theme.raised : "transparent")
                }

                // Tree guide lines
                Canvas {
                    anchors.fill: parent
                    property var g: rowItem.guides
                    onGChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        ctx.strokeStyle = Theme.line
                        ctx.lineWidth = 1.2
                        var baseX = 16
                        var step = 18
                        var cy = height / 2
                        for (var i = 0; i < g.length; i++) {
                            var x = baseX + i * step
                            ctx.beginPath()
                            if (i === g.length - 1) {
                                ctx.moveTo(x, 0)
                                ctx.lineTo(x, g[i] ? height : cy)
                                ctx.moveTo(x, cy)
                                ctx.lineTo(x + 10, cy)
                            } else if (g[i]) {
                                ctx.moveTo(x, 0)
                                ctx.lineTo(x, height)
                            }
                            ctx.stroke()
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16 + rowItem.guides.length * 18
                    anchors.rightMargin: 16
                    spacing: 10

                    StateBadge {
                        visible: !rowItem.isRoot
                        state: rowItem.bottle ? rowItem.bottle.state : "no-vm"
                        behindColor: rowItem.isSelected ? Theme.select : Theme.side
                        Layout.alignment: Qt.AlignVCenter
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: rowItem.isRoot ? String(modelData.item) : (rowItem.bottle ? rowItem.bottle.name : "")
                            font.family: Theme.sansFont
                            font.pixelSize: rowItem.isRoot ? 12 : 14
                            font.weight: rowItem.isRoot ? Font.Normal : Font.DemiBold
                            color: rowItem.isRoot ? Theme.muted : Theme.text
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: !rowItem.isRoot
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            font.family: Theme.sansFont
                            font.pixelSize: 12
                            color: (rowItem.bottle && rowItem.bottle.queue_conflicts > 0) ? Theme.warn : Theme.muted
                            text: {
                                if (!rowItem.bottle) return ""
                                var b = rowItem.bottle
                                var parts = []
                                parts.push(Theme.stateZh(b.state))
                                if (b.runner === "wine") parts.push(b.wine_active ? "Wine 執行中" : "Wine 模式")
                                if (b.mount_kind === "live") parts.push("Live C:")
                                else if (b.mount_kind) parts.push(b.mount_kind)
                                if (b.queue_conflicts > 0) parts.push(b.queue_conflicts + " 衝突")
                                else if (b.queue_pending > 0) parts.push(b.queue_pending + " 變更")
                                if (b.reg_pending) parts.push("登錄檔待同步")
                                return parts.join(" · ")
                            }
                        }
                    }

                    Text {
                        visible: !rowItem.isRoot && rowItem.bottle && rowItem.bottle.actual_size > 0
                        text: rowItem.bottle ? Backend.humanSize(rowItem.bottle.actual_size) : ""
                        font.family: Theme.monoFont
                        font.pixelSize: 11
                        color: Theme.faint
                    }
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !rowItem.isRoot
                    onClicked: {
                        if (rowItem.bottle) root.selectBottle(rowItem.bottle.name)
                    }
                }
            }
        }

        // Divider
        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.line
        }

        // Host section ("這台電腦")
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 14
            Layout.topMargin: 6
            spacing: 6

            Text {
                text: "這台電腦"
                font.family: Theme.sansFont
                font.pixelSize: 14
                font.weight: Font.Bold
                color: Theme.text
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.family: Theme.sansFont
                font.pixelSize: 12
                color: root.hostStatus.vk_host_running ? Theme.accent : Theme.muted
                text: root.hostStatus.vk_host_running
                      ? ("Vulkan 執行器：" + (root.hostStatus.vk_gpu || "nvidia") + "（運作中）")
                      : "Vulkan 執行器：未啟動"
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                StyledComboBox {
                    id: cbGpu
                    Layout.fillWidth: true
                    textRole: "label"
                    model: [
                        { label: "NVIDIA (RTX 3050)", value: "nvidia" },
                        { label: "Intel (Iris Xe)", value: "intel" }
                    ]
                    onActivated: root.selectedGpu = model[currentIndex].value
                }
                StyledButton {
                    text: root.hostStatus.vk_host_running ? "重啟" : "啟動"
                    enabled: !root.busy
                    onClicked: root.restartVkClicked(cbGpu.model[cbGpu.currentIndex].value)
                }
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.family: Theme.sansFont
                font.pixelSize: 12
                color: (!root.hostStatus.ntfs3_installed || root.hostStatus.helper_outdated) ? Theme.warn : Theme.muted
                text: {
                    if (!root.hostStatus.ntfs3_installed) return "ntfs3 掛載 helper：未安裝"
                    if (root.hostStatus.helper_outdated) return "ntfs3 掛載 helper：有新版可更新"
                    return "ntfs3 掛載 helper：已就緒"
                }
            }

            StyledButton {
                visible: !root.hostStatus.ntfs3_installed || Boolean(root.hostStatus.helper_outdated)
                text: root.hostStatus.ntfs3_installed ? "更新掛載 helper" : "安裝掛載 helper"
                tip: "優先使用 pkexec 彈窗授權，否則開啟系統終端機執行 sudo install.sh"
                Layout.fillWidth: true
                enabled: !root.busy
                onClicked: root.installHelperClicked()
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.family: Theme.sansFont
                font.pixelSize: 12
                color: Theme.muted
                text: {
                    var r = (root.hostStatus.rail_pids || []).length
                    var f = (root.hostStatus.fs_host_pids || []).length
                    return "執行中：RAIL " + r + " · nt-fs-host " + f
                }
            }
        }
    }
}
