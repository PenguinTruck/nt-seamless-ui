import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Window

ApplicationWindow {
    id: win
    visible: true
    width: 1180
    height: 760
    minimumWidth: 960
    minimumHeight: 620
    title: "NT-Seamless"
    color: Theme.ground

    property var bottles: []
    property var layerRows: []
    property var hostStatus: ({})
    property var audioByBottle: ({})
    property var queueByBottle: ({})
    property var cpuTuneByBottle: ({})
    property string defaultBaseImg: ""
    property string selectedName: ""
    property int busyCount: 0
    property string lastStatus: "就緒"
    property var logLines: []
    property bool logOpen: false
    property int activeTab: 0
    property var pendingCallbacks: ({})
    property int refreshReqId: -1
    property int regReqId: -1
    property int diffReqId: -1
    property int parentReqId: -1
    property bool shotDone: false

    readonly property bool isBusy: busyCount > 0
    readonly property var currentBottle: {
        for (var i = 0; i < bottles.length; i++) {
            if (bottles[i].name === selectedName) return bottles[i]
        }
        return bottles.length > 0 ? bottles[0] : null
    }
    readonly property var currentAudio: (currentBottle && audioByBottle[currentBottle.name]) ? audioByBottle[currentBottle.name] : ({})
    readonly property var currentCpuTune: (currentBottle && cpuTuneByBottle[currentBottle.name]) ? cpuTuneByBottle[currentBottle.name] : ({})
    readonly property var currentQueueRows: {
        if (!currentBottle) return []
        var j = queueByBottle[currentBottle.name]
        if (!j) return []
        var rows = []
        var conflicts = j.conflicts || []
        for (var i = 0; i < conflicts.length; i++) {
            var c = conflicts[i]
            var reason = String(c.reason || "")
            var kind = reason === "branch" ? "分岔" : (reason === "acl_review" ? "系統檔審核" : "衝突")
            var p = String(c.path || "")
            if (c.to) p += " → " + c.to
            rows.push({
                cid: Number(c.n || 0),
                kind: kind,
                action: Theme.actionZh(String(c.action || "")),
                state: Theme.qstateZh(String(c.state || "")),
                rawState: String(c.state || ""),
                path: p,
                why: String(c.why || "")
            })
        }
        var queued = j.queued || []
        for (var q = 0; q < queued.length; q++) {
            var qi = queued[q]
            rows.push({
                cid: 0,
                kind: "休眠佇列",
                action: Theme.actionZh(String(qi.action || "")),
                state: Theme.qstateZh("waiting"),
                rawState: "waiting",
                path: String(qi.path || ""),
                why: String(qi.why || "")
            })
        }
        var warns = j.acl_warnings || []
        for (var w = 0; w < warns.length; w++) {
            var wi = warns[w]
            rows.push({
                cid: 0,
                kind: "權限警告",
                action: "",
                state: Theme.qstateZh("info"),
                rawState: "info",
                path: String(wi.path || ""),
                why: String(wi.why || "")
            })
        }
        return rows
    }

    function appendLog(msg) {
        if (!msg) return
        var now = new Date()
        var ts = ("0" + now.getHours()).slice(-2) + ":" + ("0" + now.getMinutes()).slice(-2) + ":" + ("0" + now.getSeconds()).slice(-2)
        var line = "[" + ts + "] " + msg
        var next = logLines.slice()
        next.push(line)
        if (next.length > 400) next = next.slice(next.length - 400)
        win.logLines = next
        win.lastStatus = msg
        logView.positionViewAtEnd()
    }

    function buildLayerRows(blist) {
        var byName = {}
        var children = {}
        for (var i = 0; i < blist.length; i++) {
            var b = blist[i]
            byName[b.name] = b
        }
        var roots = []
        for (var j = 0; j < blist.length; j++) {
            var x = blist[j]
            var bk = x.backing_name || ""
            if (bk && byName[bk]) {
                if (!children[bk]) children[bk] = []
                children[bk].push(x)
            } else {
                var rkey = bk || "獨立映像檔"
                if (roots.indexOf(rkey) < 0) roots.push(rkey)
                if (!children[rkey]) children[rkey] = []
                children[rkey].push(x)
            }
        }
        roots.sort()
        var out = []
        function walk(nodeKey, guides) {
            var kids = children[nodeKey] || []
            kids.sort(function(a, b) { return a.name.localeCompare(b.name) })
            for (var k = 0; k < kids.length; k++) {
                var last = (k === kids.length - 1)
                var child = kids[k]
                out.push({ item: child, guides: guides.concat([!last]) })
                walk(child.name, guides.concat([!last]))
            }
        }
        for (var r = 0; r < roots.length; r++) {
            out.push({ item: roots[r], guides: [] })
            walk(roots[r], [])
        }
        return out
    }

    function runAction(label, method, params, onDone) {
        win.busyCount++
        win.lastStatus = label + "…"
        appendLog("開始：" + label)
        var id = Backend.call(method, params || {})
        pendingCallbacks[id] = {
            label: label,
            onDone: onDone || null,
            busy: true
        }
    }

    function refreshAll() {
        if (win.refreshReqId >= 0) return
        win.refreshReqId = Backend.call("refresh_all", {
            selected_name: win.selectedName,
            show_all_queue: changesTab.showAll
        })
    }

    function queryReg(keyPath) {
        if (!win.currentBottle) return
        win.regReqId = Backend.call("reg_query", { name: win.currentBottle.name, key_path: keyPath })
    }

    function askConfirm(title, body, verb, danger, cb) {
        confirmDlg.titleText = title
        confirmDlg.bodyText = body
        confirmDlg.verbText = verb
        confirmDlg.dangerAction = danger
        confirmDlg.onAcceptedCallback = cb
        confirmDlg.open()
    }

    Connections {
        target: Backend
        function onLogReceived(message) {
            win.appendLog(message)
        }
        function onRpcFinished(id, result, error) {
            if (id === win.refreshReqId) {
                win.refreshReqId = -1
                if (error && error.length > 0) {
                    win.appendLog("重新整理失敗：" + error)
                    return
                }
                if (result && result.ok) {
                    win.defaultBaseImg = result.base_img || ""
                    var bl = result.bottles || []
                    win.bottles = bl
                    win.layerRows = win.buildLayerRows(bl)
                    win.hostStatus = result.host || ({})
                    win.audioByBottle = result.audio_by_bottle || ({})
                    win.queueByBottle = result.queue_by_bottle || ({})
                    win.cpuTuneByBottle = result.cpu_tune_by_bottle || ({})
                    if (!win.selectedName && bl.length > 0) {
                        win.selectedName = bl[0].name
                    }
                    if (win.activeTab === 3 && regTab.subkeys.length === 0 && regTab.values.length === 0 && win.currentBottle) {
                        win.queryReg(regTab.keyText)
                    }
                    if (Backend.screenshotDir.length > 0 && !win.shotDone) {
                        win.shotDone = true
                        shotTimer.start()
                    }
                }
                return
            }

            if (id === win.regReqId) {
                win.regReqId = -1
                if (error && error.length > 0) {
                    win.appendLog("查詢登錄檔失敗：" + error)
                    return
                }
                if (result) {
                    regTab.subkeys = result.subkeys || []
                    regTab.values = result.values || []
                    regTab.regMode = result.mode === "online" ? "執行中 (QGA)" : "離線 (Hive)"
                }
                return
            }

            if (id === win.diffReqId) {
                win.diffReqId = -1
                if (error && error.length > 0) {
                    changesTab.diffText = "無法讀取差異：" + error
                } else {
                    changesTab.diffText = (result && result.diff) ? result.diff : "沒有文字差異，可能是二進位檔或資料夾操作。"
                }
                return
            }

            if (id === win.parentReqId) {
                win.parentReqId = -1
                if (result && Array.isArray(result)) {
                    createDlg.parentCandidates = result
                    createDlg.open()
                }
                return
            }

            var cbInfo = win.pendingCallbacks[id]
            if (cbInfo) {
                delete win.pendingCallbacks[id]
                if (cbInfo.busy) win.busyCount = Math.max(0, win.busyCount - 1)
                if (error && error.length > 0) {
                    win.appendLog("失敗：" + cbInfo.label + " — " + error)
                    errorDlg.titleText = cbInfo.label + " 失敗"
                    errorDlg.bodyText = error
                    errorDlg.verbText = "確定"
                    errorDlg.dangerAction = false
                    errorDlg.onAcceptedCallback = null
                    errorDlg.open()
                } else {
                    win.appendLog("完成：" + cbInfo.label)
                    if (cbInfo.onDone) cbInfo.onDone(result)
                }
                win.refreshAll()
            }
        }
    }

    Timer {
        interval: 4000
        running: Backend.screenshotDir.length === 0
        repeat: true
        onTriggered: win.refreshAll()
    }

    // Automated offscreen screenshot capture sequence for visual verification
    property int shotStep: 0
    Timer {
        id: shotTimer
        interval: 350
        repeat: true
        onTriggered: {
            var dir = Backend.screenshotDir
            if (shotStep === 0) {
                win.activeTab = 0
                win.logOpen = false
                regTab.keyText = "HKLM\\SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion"
                win.queryReg(regTab.keyText)
            } else if (shotStep === 1) {
                Backend.grabWindowToPng(win, dir + "/apps.png")
                appsTab.scrollToBottom()
            } else if (shotStep === 2) {
                Backend.grabWindowToPng(win, dir + "/apps_audio.png")
                win.activeTab = 1
            } else if (shotStep === 3) {
                Backend.grabWindowToPng(win, dir + "/files.png")
                win.activeTab = 2
            } else if (shotStep === 4) {
                Backend.grabWindowToPng(win, dir + "/changes.png")
                win.activeTab = 3
            } else if (shotStep === 5) {
                Backend.grabWindowToPng(win, dir + "/registry.png")
                win.activeTab = 4
            } else if (shotStep === 6) {
                Backend.grabWindowToPng(win, dir + "/system.png")
                win.activeTab = 0
                win.logOpen = true
                win.appendLog("Qt6 QML 控制中心已就緒（連接 nt-bottle --rpc Bun/TS 後端）")
            } else if (shotStep === 7) {
                Backend.grabWindowToPng(win, dir + "/log_open.png")
                win.logOpen = false
                createDlg.parentCandidates = [
                    { label: "dev1 (推薦：已內建 IVSHMEM / TSF / Vulkan ICD / RAIL)", path: "/dev1.qcow2" },
                    { label: "win11-ltsc-base (乾淨 Win11 LTSC 基底)", path: win.defaultBaseImg }
                ]
                createDlg.open()
            } else if (shotStep === 8) {
                Backend.grabWindowToPng(win, dir + "/create_dialog.png")
                stop()
                Backend.quitApp(0)
            }
            shotStep++
        }
    }

    Component.onCompleted: {
        appendLog("啟動 NT-Seamless Qt6 QML 控制中心")
        refreshAll()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        SplitView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            orientation: Qt.Vertical

            handle: Rectangle {
                implicitHeight: win.logOpen ? 4 : 0
                color: "transparent"
                Rectangle { visible: win.logOpen; anchors.centerIn: parent; width: parent.width; height: 1; color: Theme.line }
            }

            SplitView {
                SplitView.fillHeight: true
                orientation: Qt.Horizontal

                handle: Rectangle {
                    implicitWidth: 1
                    color: Theme.line
                }

                Sidebar {
                    id: sidebar
                    SplitView.preferredWidth: 290
                    SplitView.minimumWidth: 250
                    layerRows: win.layerRows
                    selectedName: win.currentBottle ? win.currentBottle.name : ""
                    hostStatus: win.hostStatus
                    busy: win.isBusy

                    onSelectBottle: function(name) {
                        win.selectedName = name
                        win.refreshAll()
                    }
                    onRefreshClicked: win.refreshAll()
                    onCreateClicked: {
                        win.parentReqId = Backend.call("list_parent_candidates", {})
                    }
                    onRestartVkClicked: function(gpu) {
                        win.runAction("啟動 / 重啟 Vulkan GPU 執行器 (" + gpu + ")", "ensure_vk_host", { gpu: gpu })
                    }
                    onInstallHelperClicked: {
                        win.runAction("安裝 / 更新 ntfs3 掛載 helper", "install_mount_helper", {})
                    }
                }

                // Detail panel
                Rectangle {
                    SplitView.fillWidth: true
                    color: Theme.ground

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.topMargin: 20
                        spacing: 12

                        DetailHeader {
                            Layout.fillWidth: true
                            bottle: win.currentBottle
                            busy: win.isBusy
                            onStartClicked: win.runAction("開機 / 喚醒 " + win.currentBottle.name, "start_bottle", {
                                name: win.currentBottle.name,
                                gpu: sidebar.selectedGpu,
                                auto_mount_live: filesTab.autoMountLive
                            })
                            onSpiceClicked: win.runAction("開啟 SPICE 視窗", "open_spice_viewer", { name: win.currentBottle.name })
                            onHibernateClicked: win.runAction("休眠 " + win.currentBottle.name, "hibernate_bottle", { name: win.currentBottle.name })
                            onShutdownClicked: win.runAction("關機 " + win.currentBottle.name, "shutdown_bottle", { name: win.currentBottle.name, force: false })
                            onForceOffClicked: win.askConfirm(
                                "強制斷電 " + win.currentBottle.name + "？",
                                "這等同直接拔電源，尚未儲存的資料與休眠狀態會遺失。",
                                "強制斷電", true,
                                function() { win.runAction("強制斷電 " + win.currentBottle.name, "shutdown_bottle", { name: win.currentBottle.name, force: true }) }
                            )
                            onResetClicked: win.askConfirm(
                                "重置 " + win.currentBottle.name + "？",
                                "會清除這個 Bottle 的所有變更並回到乾淨父層，無法復原。",
                                "重置", true,
                                function() { win.runAction("重置 " + win.currentBottle.name, "reset_bottle", { name: win.currentBottle.name }) }
                            )
                            onDeleteClicked: win.askConfirm(
                                "刪除 " + win.currentBottle.name + "？",
                                "會移除虛擬機定義、磁碟映像檔與暫存資料，無法復原。",
                                "刪除", true,
                                function() {
                                    var nm = win.currentBottle.name
                                    win.runAction("刪除 " + nm, "delete_bottle", { name: nm }, function() { win.selectedName = "" })
                                }
                            )
                        }

                        // Custom underline TabBar
                        Rectangle {
                            Layout.fillWidth: true
                            height: 38
                            color: "transparent"

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 24
                                anchors.bottom: parent.bottom
                                spacing: 26

                                Repeater {
                                    model: [
                                        "程式",
                                        "檔案",
                                        win.currentQueueRows.length > 0 ? ("變更 (" + win.currentQueueRows.length + ")") : "變更",
                                        "登錄檔",
                                        "系統"
                                    ]
                                    Item {
                                        width: tabLbl.implicitWidth + 4
                                        height: 38
                                        Text {
                                            id: tabLbl
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.family: Theme.sansFont
                                            font.pixelSize: 14
                                            color: win.activeTab === index ? Theme.text : (tm.containsMouse ? Theme.text : Theme.muted)
                                        }
                                        Rectangle {
                                            visible: win.activeTab === index
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            height: 2
                                            color: Theme.accent
                                        }
                                        MouseArea {
                                            id: tm
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: {
                                                win.activeTab = index
                                                if (index === 3 && regTab.subkeys.length === 0 && regTab.values.length === 0) {
                                                    win.queryReg(regTab.keyText)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.line }
                        }

                        StackLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            currentIndex: win.activeTab

                            AppsTab {
                                id: appsTab
                                bottle: win.currentBottle
                                audioStatus: win.currentAudio
                                busy: win.isBusy
                                gpu: sidebar.selectedGpu

                                onSwitchRunnerClicked: {
                                    var target = win.currentBottle.runner === "wine" ? "realnt" : "wine"
                                    win.runAction("切換引擎 -> " + target, "switch_runner", { name: win.currentBottle.name, target: target })
                                }
                                onStopWineClicked: win.runAction("結束 Wine", "stop_wine", { name: win.currentBottle.name })
                                onLaunchAppClicked: function(exe, args) {
                                    win.runAction("啟動 " + exe, "launch_bottle_app", {
                                        name: win.currentBottle.name,
                                        app_exe: exe,
                                        app_args: args,
                                        gpu: sidebar.selectedGpu,
                                        use_shm: appsTab.useShm,
                                        use_vsock_video: appsTab.useVsockVideo,
                                        cursor_park: appsTab.cursorPark,
                                        rdp_transport: appsTab.rdpTransport
                                    })
                                }
                                onReconnectRailClicked: win.runAction("無縫重連 RAIL", "reconnect_rail_transport", {
                                    name: win.currentBottle.name,
                                    gpu: sidebar.selectedGpu,
                                    use_shm: appsTab.useShm,
                                    use_vsock_video: appsTab.useVsockVideo,
                                    cursor_park: appsTab.cursorPark,
                                    rdp_transport: appsTab.rdpTransport
                                })
                                onMaxFpsApplied: function(fps) {
                                    win.runAction("套用畫面幀率上限", "set_max_fps", {
                                        name: win.currentBottle.name,
                                        max_fps: fps
                                    })
                                }
                                onBrowserWizardClicked: {
                                    wizardWin.bottleName = win.currentBottle.name
                                    wizardWin.gpu = sidebar.selectedGpu
                                    wizardWin.useShm = appsTab.useShm
                                    wizardWin.useVsockVideo = appsTab.useVsockVideo
                                    wizardWin.cursorPark = appsTab.cursorPark
                                    wizardWin.rdpTransport = appsTab.rdpTransport
                                    wizardWin.show()
                                    wizardWin.raise()
                                    wizardWin.startWizard()
                                }
                                onBrowserTestClicked: win.runAction("測試開啟連結", "test_browser_handoff", {
                                    name: win.currentBottle.name,
                                    gpu: sidebar.selectedGpu,
                                    use_shm: appsTab.useShm,
                                    use_vsock_video: appsTab.useVsockVideo,
                                    cursor_park: appsTab.cursorPark,
                                    rdp_transport: appsTab.rdpTransport
                                })
                                onAudioApplyClicked: function(eng, slots, hbk, htgt, bk, mic, lat) {
                                    var lbl = (eng === "hda") ? "熱插拔 nt-hda 原生音效卡" : "套用低延遲音訊設定"
                                    win.runAction(lbl, "ensure_audio_host", {
                                        name: win.currentBottle.name,
                                        engine: eng, hda_slots: slots,
                                        hda_backend: hbk, hda_target: htgt,
                                        backend: bk, mic_mode: mic, latency_ms: lat, restart: true
                                    })
                                }
                                onAudioAuthRtClicked: win.runAction("授權 SCHED_FIFO RT 排程", "authorize_audio_rt", {
                                    name: win.currentBottle ? win.currentBottle.name : ""
                                })
                                onAudioStopClicked: win.runAction("停止音訊服務", "stop_audio_host", { name: win.currentBottle.name })
                            }

                            FilesTab {
                                id: filesTab
                                bottle: win.currentBottle
                                busy: win.isBusy
                                onOpenFolderClicked: function(p) { Backend.openFolder(p) }
                                onUnmountClicked: win.runAction("卸載 C:\\", "unmount_any", { name: win.currentBottle.name })
                                onMountLiveClicked: function(mode) { win.runAction("掛載 Live C:\\", "mount_live", { name: win.currentBottle.name, access_mode: mode }) }
                                onMountOfflineClicked: function(bk, ro, no2c) {
                                    win.runAction("離線掛載 C:\\", "mount_offline", { name: win.currentBottle.name, backend: bk, readonly: ro, no_2c: no2c })
                                }
                            }

                            ChangesTab {
                                id: changesTab
                                queueRows: win.currentQueueRows
                                busy: win.isBusy
                                onShowAllToggled: function(on) { changesTab.showAll = on; win.refreshAll() }
                                onRefreshClicked: win.refreshAll()
                                onMergeClicked: win.runAction("自動合併文字檔", "queue_cmd", { image: win.currentBottle.image, subargs: ["merge"] })
                                onRowSelected: function(cid) {
                                    win.diffReqId = Backend.call("queue_diff", { image: win.currentBottle.image, cid: cid })
                                }
                                onTakeClicked: function(cid, side) {
                                    win.runAction("決定 #" + cid + " -> " + side, "queue_cmd", { image: win.currentBottle.image, subargs: ["take", String(cid), side] })
                                }
                                onAcceptClicked: function(cid) {
                                    win.runAction("排入放開後套用 #" + cid, "queue_cmd", { image: win.currentBottle.image, subargs: ["accept", String(cid)] })
                                }
                                onUndoClicked: function(cid) {
                                    win.runAction("撤回決定 #" + cid, "queue_cmd", { image: win.currentBottle.image, subargs: ["undo", String(cid)] })
                                }
                            }

                            RegistryTab {
                                id: regTab
                                bottle: win.currentBottle
                                busy: win.isBusy
                                onQueryClicked: function(k) { win.queryReg(k) }
                                onExportClicked: function(k) {
                                    var out = Backend.pickSaveFile("匯出 Windows 登錄檔", "", "Registry (*.reg)")
                                    if (out) win.runAction("匯出 .reg", "reg_export", { name: win.currentBottle.name, key_path: k, out_path: out })
                                }
                                onSyncClicked: function(act) {
                                    win.runAction("登錄檔同步 (" + act + ")", "reg_sync", { name: win.currentBottle.name, action: act })
                                }
                            }

                            SystemTab {
                                id: sysTab
                                bottle: win.currentBottle
                                cpuTune: win.currentCpuTune
                                defaultBaseImg: win.defaultBaseImg
                                busy: win.isBusy
                                onApplyCpuTuneClicked: function(shares, pinMode) {
                                    win.runAction("套用處理器排程", "set_cpu_tune", {
                                        name: win.currentBottle.name,
                                        cpu_shares: shares,
                                        pin_mode: pinMode
                                    })
                                }
                                onAutoPowerSaverToggled: function(en) {
                                    win.runAction(en ? "啟用自動跟隨系統省電模式" : "關閉自動跟隨系統省電模式", "set_cpu_tune", {
                                        name: win.currentBottle.name,
                                        auto_power_saver: en
                                    })
                                }
                                onAuthorizeSliceClicked: win.runAction("授權系統排程權重", "authorize_cpu_slice", { name: win.currentBottle ? win.currentBottle.name : "" })
                                onDeployAgentsClicked: win.runAction("部署 Windows 端元件", "deploy_shm_and_gpu_agents", { name: win.currentBottle.name })
                                onPickBaseClicked: {
                                    var p = Backend.pickOpenFile("選擇新的 Windows Base qcow2", "", "QCOW2 (*.qcow2)")
                                    if (p) sysTab.setNewBasePath(p)
                                }
                                onSwapClicked: function(subargs) {
                                    var verb = subargs[0]
                                    if (verb === "undo" || verb === "finish") {
                                        var txt = verb === "undo" ? "會回到換底之前的狀態，換底之後的磁碟變更會遺失。" : "會確認並保留這次換底的結果。"
                                        win.askConfirm("確定執行 " + verb + "？", txt, verb === "undo" ? "還原" : "完成", verb === "undo", function() {
                                            win.runAction("lsw swap " + verb, "swap_cmd", { image: win.currentBottle.image, subargs: subargs })
                                        })
                                    } else {
                                        win.runAction("lsw swap " + verb, "swap_cmd", { image: win.currentBottle.image, subargs: subargs })
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Collapsible log drawer
            Rectangle {
                visible: win.logOpen
                SplitView.preferredHeight: 185
                SplitView.minimumHeight: 100
                color: Theme.field
                clip: true

                ListView {
                    id: logView
                    anchors.fill: parent
                    anchors.margins: 10
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    boundsMovement: Flickable.StopAtBounds
                    flickDeceleration: 8000
                    model: win.logLines
                    delegate: Text {
                        width: ListView.view.width
                        text: modelData
                        font.family: Theme.monoFont
                        font.pixelSize: 12
                        color: Theme.text
                        wrapMode: Text.WrapAnywhere
                    }
                }
            }
        }

        // Indeterminate busy bar
        ProgressBar {
            visible: win.isBusy
            Layout.fillWidth: true
            implicitHeight: 3
            indeterminate: true
            background: Rectangle { color: "transparent" }
            contentItem: Item {
                implicitHeight: 3
                Rectangle {
                    width: parent.width * 0.3
                    height: parent.height
                    color: Theme.accent
                    SequentialAnimation on x {
                        running: win.isBusy
                        loops: Animation.Infinite
                        NumberAnimation { from: -width; to: win.width; duration: 1100 }
                    }
                }
            }
        }

        // Bottom status strip
        Rectangle {
            Layout.fillWidth: true
            height: 32
            color: Theme.side
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.line }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: win.lastStatus
                    Layout.fillWidth: true
                    font.family: Theme.sansFont
                    font.pixelSize: 12
                    color: Theme.muted
                    elide: Text.ElideRight
                }
                StyledButton {
                    kind: "quiet"
                    text: "操作紀錄"
                    iconName: win.logOpen ? "down" : "up"
                    iconSize: 13
                    isActive: win.logOpen
                    onClicked: win.logOpen = !win.logOpen
                }
            }
        }
    }

    CreateBottleDialog {
        id: createDlg
        onCreateSubmitted: function(payload) {
            win.runAction("建立 Bottle " + payload.name, "create_bottle", payload, function() {
                win.selectedName = payload.name
            })
        }
    }

    BrowserWizardDialog {
        id: wizardWin
    }

    ConfirmDialog {
        id: confirmDlg
    }

    ConfirmDialog {
        id: errorDlg
        width: 480
    }
}
