pragma Singleton
import QtQuick

QtObject {
    id: theme

    property bool dark: Backend ? Backend.darkPalette : true

    readonly property color ground: dark ? "#1b2423" : "#f7f9f8"
    readonly property color side: dark ? "#151d1c" : "#e9efec"
    readonly property color raised: dark ? "#25302e" : "#e6edea"
    readonly property color field: dark ? "#121918" : "#ffffff"
    readonly property color line: dark ? "#35433f" : "#cfd9d4"
    readonly property color edge: dark ? "#51635d" : "#9cada6"
    readonly property color text: dark ? "#e6ede9" : "#1a2622"
    readonly property color muted: dark ? "#9aaba4" : "#55675f"
    readonly property color faint: dark ? "#6c7d76" : "#83938c"
    readonly property color accent: dark ? "#7fd1b0" : "#1c7555"
    readonly property color accentHi: dark ? "#9be0c3" : "#155f45"
    readonly property color onAccent: dark ? "#0d2019" : "#ffffff"
    readonly property color select: dark ? "#2a3f39" : "#cfe3da"
    readonly property color sleep: dark ? "#a9b8ee" : "#4a5bb0"
    readonly property color warn: dark ? "#e5b964" : "#8a5a00"
    readonly property color danger: dark ? "#f0958a" : "#b13a2c"
    readonly property color dangerBg: dark ? "#472b28" : "#f7dfdb"

    readonly property string sansFont: "IBM Plex Sans, Noto Sans CJK TC, Noto Sans, sans-serif"
    readonly property string monoFont: "IBM Plex Mono, Noto Sans Mono CJK TC, Noto Sans Mono, monospace"

    readonly property var icons: ({
        "refresh": "M 13.0 6.0 A 5.2 5.2 0 1 0 12.2 10.6 M 11.6 1.6 L 11.6 4.4 L 8.8 4.4",
        "plus": "M 8 3 L 8 13 M 3 8 L 13 8",
        "down": "M 4 6 L 8 10 L 12 6",
        "up": "M 4 10 L 8 6 L 12 10",
        "check": "M 3.5 8.5 L 6.5 11.5 L 12.5 5",
        "lock": "M 4 7.5 L 12 7.5 L 12 13 L 4 13 Z M 5.5 7.5 L 5.5 5 L 7 3 L 9 3 L 10.5 5 L 10.5 7.5",
        "folder": "M 2 4 L 6.4 4 L 8 5.8 L 14 5.8 L 14 12.8 L 2 12.8 Z",
        "note": "M 3.5 2 L 12.5 2 L 12.5 14 L 3.5 14 Z M 6 5.5 L 10 5.5 M 6 8 L 10 8 M 6 10.5 L 8.5 10.5",
        "brush": "M 13.5 2.5 L 7.5 8.5 M 7.5 8.5 L 5 8.8 L 3.8 11 L 2.5 13 L 6 12.8 L 8 11.2 L 7.5 8.5",
        "prompt": "M 2 3 L 14 3 L 14 13 L 2 13 Z M 4.5 6 L 6.8 8 L 4.5 10 M 8.5 10.3 L 11.5 10.3",
        "shell": "M 4.5 3 L 9.5 8 L 3.5 13 M 9 13 L 13 13",
        "triangle": "M 8 2.5 L 14 13 L 2 13 Z",
        "cube": "M 8 1.8 L 13.5 4.8 L 13.5 11.2 L 8 14.2 L 2.5 11.2 L 2.5 4.8 Z M 2.5 4.8 L 8 7.8 L 13.5 4.8 M 8 7.8 L 8 14.2",
        "globe": "M 8 2 A 6 6 0 1 0 8 14 A 6 6 0 1 0 8 2 M 2 8 L 14 8 M 8 2 L 5.5 5 L 5.5 11 L 8 14 M 8 2 L 10.5 5 L 10.5 11 L 8 14"
    })

    function stateZh(state) {
        if (state === "running") return "執行中"
        if (state === "hibernated") return "休眠中"
        if (state === "paused") return "已暫停"
        if (state === "shut off") return "已關機"
        if (state === "no-vm") return "沒有虛擬機"
        return state || "未知"
    }

    function actionZh(a) {
        var map = {
            "write": "寫入", "create": "新增", "delete": "刪除", "mkdir": "新資料夾",
            "rmdir": "刪資料夾", "rename": "改名", "truncate": "改大小", "chmod": "改權限",
            "symlink": "符號連結", "link": "硬連結", "touch": "改時間", "utimens": "改時間"
        }
        return map[a] || a || ""
    }

    function qstateZh(s) {
        var map = {
            "undecided": "待決定", "waiting": "等待中", "interrupted": "中斷",
            "refused": "已拒絕", "accepted": "已套用", "resolved": "已決定", "info": "提示"
        }
        return map[s] || s || ""
    }

    function iconSvg(name, colorHex, strokeW) {
        var d = icons[name] || ""
        var sw = strokeW || 1.4
        return "data:image/svg+xml;utf8," + encodeURIComponent(
            "<svg xmlns='http://www.w3.org/2000/svg' width='16' height='16' viewBox='0 0 16 16'>" +
            "<path d='" + d + "' fill='none' stroke='" + colorHex + "' stroke-width='" + sw +
            "' stroke-linecap='round' stroke-linejoin='round'/></svg>"
        )
    }
}
