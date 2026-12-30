import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ScrollView {
    id: scroll
    property var bottle: null
    property var cpuTune: ({})
    property string defaultBaseImg: ""
    property bool busy: false
    property string _lastCpuTuneSig: ""

    signal applyCpuTuneClicked(int shares, string pinMode)
    signal autoPowerSaverToggled(bool enabled)
    signal authorizeSliceClicked()
    signal deployAgentsClicked()
    signal pickBaseClicked()
    signal swapClicked(var subargs)

    function setNewBasePath(p) { edNewBase.text = p }

    readonly property var sharesModel: {
        var ct = scroll.cpuTune || {}
        var defS = ct.default_shares ? Number(ct.default_shares) : 100
        var lowS = Math.max(10, Math.round(defS / 2))
        var audS = defS * 3
        var hiS  = defS * 6
        return [
            { label: "標準（" + defS + "・與 Linux 一般程序同級）", value: defS },
            { label: "偏高（" + audS + "・高負載下優先回應短喚醒，推薦）", value: audS },
            { label: "高（" + hiS + "・重負載下優先分配給 VM）", value: hiS },
            { label: "低（" + lowS + "・讓 Linux 主機優先使用 CPU）", value: lowS }
        ]
    }

    readonly property var pinModel: {
        var ct = scroll.cpuTune || {}
        var allS = ct.all_cpuset || "全部"
        var pS = ct.p_cpuset || "P 核"
        var eS = ct.e_cpuset || "E 核"
        return [
            { label: "全部核心（自動調度・" + allS + "）", value: "auto" },
            { label: "偏好 P 核池（不獨佔・" + pS + "・避免掉去 E 核）", value: "pcores" },
            { label: "僅限 E 核池（省電・" + eS + "・讓 P 核休眠）", value: "ecores" }
        ]
    }

    function syncCpuTuneCombos() {
        var ct = scroll.cpuTune || {}
        var bname = scroll.bottle ? scroll.bottle.name : ""
        var sh = ct.cpu_shares !== undefined ? Number(ct.cpu_shares) : (ct.default_shares ? Number(ct.default_shares) : 100)
        var pm = ct.pin_mode || "auto"
        var sig = bname + "|" + sh + "|" + pm + "|" + (ct.is_hybrid ? "1" : "0")
        if (sig === _lastCpuTuneSig) return
        _lastCpuTuneSig = sig

        var sm = scroll.sharesModel
        var bestIdx = 0
        var bestDist = 1e9
        for (var i = 0; i < sm.length; i++) {
            var d = Math.abs(sm[i].value - sh)
            if (d < bestDist) { bestDist = d; bestIdx = i }
        }
        cbCpuShares.currentIndex = bestIdx

        var pModel = scroll.pinModel
        for (var j = 0; j < pModel.length; j++) {
            if (pModel[j].value === pm) { cbCpuPin.currentIndex = j; break }
        }
    }

    onCpuTuneChanged: syncCpuTuneCombos()
    onBottleChanged: syncCpuTuneCombos()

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
            width: Math.max(0, parent.width - 48)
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

            // CPU scheduling & optional hybrid P-core pool (live adjustable)
            Rectangle { Layout.fillWidth: true; Layout.topMargin: 10; height: 1; color: Theme.line }
            Text { text: "處理器排程（即時動態調整）"; font.family: Theme.sansFont; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.text; Layout.topMargin: 4 }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.family: Theme.sansFont
                font.pixelSize: 12
                color: Theme.muted
                text: {
                    var ct = scroll.cpuTune || {}
                    var sh = ct.cpu_shares !== undefined ? ct.cpu_shares : "-"
                    var sl = (ct.cgroup_v2 && ct.slice_weight !== undefined && ct.slice_weight !== null)
                        ? ("（machine.slice " + ct.slice_weight + (ct.user_slice_weight ? (" vs Linux " + ct.user_slice_weight) : "") + "）")
                        : ""
                    var pm = ct.pin_mode === "pcores"
                        ? ("偏好 P 核池 (" + (ct.p_cpuset || "-") + ")")
                        : (ct.pin_mode === "ecores"
                            ? ("僅限 E 核池 (" + (ct.e_cpuset || "-") + ")")
                            : ("全部核心 (" + (ct.all_cpuset || "-") + ")"))
                    var hp = (ct.kvm_halt_poll_ns !== undefined && ct.kvm_halt_poll_ns !== null)
                        ? (" · KVM 盲等 " + (Number(ct.kvm_halt_poll_ns) === 0 ? "關閉 (0 µs)" : (Math.round(Number(ct.kvm_halt_poll_ns) / 1000) + " µs")))
                        : ""
                    var pwr = ct.auto_power_saver
                        ? (ct.host_power_saver ? " · 省電模式自動套用中" : " · 已啟用省電自動跟隨")
                        : ""
                    var hyb = ct.is_hybrid
                        ? (" · 偵測到大小核 (P 核 " + ct.p_cpuset + " / E 核 " + ct.e_cpuset + ")")
                        : (ct.total_cpus ? (" · " + ct.total_cpus + " 執行緒") : "")
                    return "目前：排程權重 " + sh + sl + " · 核心池 " + pm + hp + pwr + hyb + "（開機運作中即可即時套用，免重開機）"
                }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                visible: Boolean(scroll.cpuTune && scroll.cpuTune.cgroup_v2 && scroll.cpuTune.slice_synced === false)
                font.family: Theme.sansFont
                font.pixelSize: 12
                color: Theme.warn
                text: {
                    var ct = scroll.cpuTune || {}
                    return "注意：系統 machine.slice 權重目前為 " + (ct.slice_weight || "?")
                           + "（與 Linux 程式 " + (ct.user_slice_weight || 100) + " 平級），請點下方「授權系統排程權重」一次，之後切換排程權重就會同步對 Linux 負載生效。"
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Text { text: "排程權重"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbCpuShares
                        Layout.fillWidth: false
                        Layout.maximumWidth: 520
                        textRole: "label"
                        model: scroll.sharesModel
                    }
                    Item { Layout.fillWidth: true }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    visible: Boolean(scroll.cpuTune && scroll.cpuTune.is_hybrid)
                    Text { text: "vCPU 核心池"; font.family: Theme.sansFont; font.pixelSize: 14; color: Theme.text; Layout.preferredWidth: 84 }
                    StyledComboBox {
                        id: cbCpuPin
                        Layout.fillWidth: false
                        Layout.maximumWidth: 520
                        textRole: "label"
                        model: scroll.pinModel
                    }
                    Item { Layout.fillWidth: true }
                }
                StyledCheckBox {
                    text: "自動跟隨系統省電模式（power-saver 時自動切去 E 核池＋低權重＋關閉 KVM 盲等，插電自動還原）"
                    checked: Boolean(scroll.cpuTune && scroll.cpuTune.auto_power_saver)
                    enabled: !scroll.busy && scroll.bottle !== null
                    onToggled: scroll.autoPowerSaverToggled(checked)
                }
                RowLayout {
                    spacing: 8
                    StyledButton {
                        text: scroll.isRun ? "即時套用排程" : "套用排程設定"
                        kind: "primary"
                        enabled: !scroll.busy && scroll.bottle !== null
                        onClicked: {
                            var sm = scroll.sharesModel
                            var sh = (cbCpuShares.currentIndex >= 0 && cbCpuShares.currentIndex < sm.length)
                                     ? sm[cbCpuShares.currentIndex].value : 100
                            var pModel = scroll.pinModel
                            var pm = (cbCpuPin.currentIndex >= 0 && cbCpuPin.currentIndex < pModel.length)
                                     ? pModel[cbCpuPin.currentIndex].value : "auto"
                            scroll.applyCpuTuneClicked(sh, pm)
                        }
                    }
                    StyledButton {
                        readonly property bool fullyAuthed: Boolean(scroll.cpuTune && scroll.cpuTune.can_tune_slice && scroll.cpuTune.can_tune_halt_poll)
                        text: fullyAuthed ? "系統排程與省電已授權" : "授權系統排程與 KVM 省電"
                        kind: (!fullyAuthed && scroll.cpuTune && scroll.cpuTune.cgroup_v2) ? "danger" : "normal"
                        tip: "一次性透過系統授權 (pkexec) 安裝 polkit/udev 規則，允許免密碼即時調整 machine.slice 權重與 KVM halt_poll_ns"
                        visible: Boolean(scroll.cpuTune && scroll.cpuTune.cgroup_v2)
                        enabled: !scroll.busy
                        onClicked: scroll.authorizeSliceClicked()
                    }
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
