import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ScrollView {
    id: scroll
    property var bottle: null
    property string defaultBaseImg: ""
    property bool busy: false

    signal deployAgentsClicked()
    signal pickBaseClicked()
    signal swapClicked(var subargs)

    function setNewBasePath(p) { edNewBase.text = p }

    contentWidth: availableWidth
    clip: true
    Component.onCompleted: {
        if (contentItem && contentItem.hasOwnProperty("boundsBehavior")) {
            contentItem.boundsBehavior = Flickable.StopAtBounds
            contentItem.boundsMovement = Flickable.StopAtBounds
            contentItem.flickDeceleration = 8000
            contentItem.flickableDirection = Flickable.VerticalFlick
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(ev) {
            var fl = scroll.contentItem
            if (!fl || fl.contentHeight <= fl.height) { ev.accepted = false; return }
            var dy = ev.pixelDelta.y !== 0 ? ev.pixelDelta.y : (ev.angleDelta.y / 120.0) * 64
            var maxY = Math.max(0, fl.contentHeight - fl.height)
            fl.contentY = Math.max(0, Math.min(maxY, fl.contentY - dy))
            ev.accepted = true
        }
    }

    readonly property bool isRun: bottle !== null && bottle.state === "running"
    readonly property var memstats: (bottle && bottle.memstats) ? bottle.memstats : ({})
    readonly property double maxKb: (bottle ? bottle.max_ram_mb : 0) * 1024
    readonly property double givenKb: memstats.actual ? Number(memstats.actual) : (bottle ? bottle.cur_ram_mb : 0) * 1024
    readonly property double usedKb: (memstats.actual && memstats.unused !== undefined) ? Math.max(0, Number(memstats.actual) - Number(memstats.unused)) : 0

    readonly property var specRows: {
        var b = scroll.bottle
        if (!b) return []
        return [
            { k: "虛擬機", v: b.vm_name || "-", mono: false },
            { k: "映像檔", v: b.image || "-", mono: true },
            { k: "父層", v: b.backing_name || "（無）", mono: false },
            { k: "子層", v: (b.children && b.children.length > 0) ? b.children.join(", ") : "（無）", mono: false },
            { k: "磁碟用量", v: Backend.humanSize(b.actual_size || 0) + " / " + Backend.humanSize(b.virtual_size || 0), mono: false },
            { k: "處理器", v: (b.vcpus || 0) + " vCPU", mono: false },
            { k: "IP 位址", v: b.ip || "-", mono: false },
            { k: "VSOCK", v: b.has_vsock ? ("已啟用 (CID " + (b.vsock_cid || "?") + ")") : "未啟用", mono: false },
            { k: "共享記憶體", v: b.shmem_mb > 0 ? (b.shmem_mb + " MB (" + b.shmem_path + ")") : "未啟用", mono: false },
            { k: "彈性記憶體", v: b.has_balloon ? (b.balloon_running ? "已啟用（運作中）" : "已啟用（未啟動 daemon）") : "未啟用", mono: false },
            { k: "TPM", v: b.has_tpm ? "TPM 2.0 (CRB)" : "未啟用", mono: false }
        ]
    }

    onDefaultBaseImgChanged: {
        if (!edNewBase.text && defaultBaseImg) edNewBase.text = defaultBaseImg
    }

    Item {
        width: scroll.availableWidth
        implicitHeight: body.implicitHeight + 44

        ColumnLayout {
            id: body
            x: 24
            y: 20
            width: Math.min(parent.width - 48, 900)
            spacing: 10

            // Memory meter
            Text { text: "記憶體"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text }
            Rectangle {
                Layout.fillWidth: true
                height: 10
                radius: 5
                color: Theme.field
                border.color: Theme.line
                border.width: 1
                clip: true

                Rectangle {
                    height: parent.height
                    radius: 5
                    width: scroll.maxKb > 0 ? Math.min(parent.width, parent.width * (scroll.givenKb / scroll.maxKb)) : 0
                    color: Theme.select
                }
                Rectangle {
                    height: parent.height
                    radius: 5
                    width: scroll.maxKb > 0 ? Math.min(parent.width, parent.width * (scroll.usedKb / scroll.maxKb)) : 0
                    color: Theme.accent
                }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.family: Theme.sansFont
                font.pixelSize: 12
                color: Theme.muted
                text: {
                    if (!scroll.bottle) return "-"
                    if (!scroll.isRun) {
                        return "已關機／休眠（上限 " + Backend.humanSize(scroll.maxKb * 1024) + "）"
                    }
                    return "Windows 已用 " + Backend.humanSize(scroll.usedKb * 1024)
                           + " · 彈性分配 " + Backend.humanSize(scroll.givenKb * 1024)
                           + " · 上限 " + Backend.humanSize(scroll.maxKb * 1024)
                }
            }

            // Spec rows
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "規格"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: scroll.specRows
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 24
                        Text {
                            text: modelData.k
                            Layout.preferredWidth: 96
                            font.family: Theme.sansFont
                            font.pixelSize: 13
                            color: Theme.muted
                        }
                        Text {
                            text: modelData.v
                            Layout.fillWidth: true
                            font.family: modelData.mono ? Theme.monoFont : Theme.sansFont
                            font.pixelSize: 13
                            color: Theme.text
                            elide: Text.ElideMiddle
                        }
                    }
                }
            }

            // Windows agents
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "Windows 端元件"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            Text {
                text: "從乾淨的 win11-ltsc-base 建立時需要部署一次：共享記憶體 agent、TSF 輸入法和 Vulkan ICD。"
                font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true
            }
            RowLayout {
                StyledButton {
                    text: "部署元件"
                    enabled: !scroll.busy && scroll.isRun
                    onClicked: scroll.deployAgentsClicked()
                }
            }

            // Base swap
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "更換 Windows 基底"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            Text {
                text: "把這個 Bottle 移到另一個 Windows 映像檔上。比對不會改動任何東西，結果會顯示在操作紀錄。"
                font.family: Theme.sansFont; font.pixelSize: 12; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                StyledTextField {
                    id: edNewBase
                    Layout.fillWidth: true
                    mono: true
                    text: scroll.defaultBaseImg
                }
                StyledButton {
                    text: "瀏覽…"
                    onClicked: scroll.pickBaseClicked()
                }
            }
            RowLayout {
                spacing: 8
                StyledButton {
                    text: "比對"
                    enabled: !scroll.busy && scroll.bottle !== null
                    onClicked: scroll.swapClicked(["start", "--to", edNewBase.text.trim()])
                }
                StyledButton {
                    text: "查看狀態"
                    enabled: !scroll.busy && scroll.bottle !== null
                    onClicked: scroll.swapClicked(["status"])
                }
                StyledButton {
                    text: "取消換底"
                    tip: "套用之前放棄這次換底"
                    enabled: !scroll.busy && scroll.bottle !== null
                    onClicked: scroll.swapClicked(["cancel"])
                }
                StyledButton {
                    text: "還原…"
                    enabled: !scroll.busy && scroll.bottle !== null
                    onClicked: scroll.swapClicked(["undo"])
                }
                StyledButton {
                    text: "完成換底…"
                    enabled: !scroll.busy && scroll.bottle !== null
                    onClicked: scroll.swapClicked(["finish"])
                }
            }
        }
    }
}
