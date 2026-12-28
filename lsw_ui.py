#!/usr/bin/env python3
"""NT-Seamless Scaffold Control Center (PyQt5)."""
from __future__ import annotations

import ctypes
import ctypes.util
import json
import os
import subprocess
import sys
import time
import traceback
from typing import Any, Callable

from PyQt5.QtCore import QObject, QPointF, QRect, QRectF, QSize, Qt, QThread, QTimer, pyqtSignal
from PyQt5.QtGui import QColor, QFont, QPainter, QPainterPath, QPen, QSyntaxHighlighter, QTextCharFormat
from PyQt5.QtWidgets import (
    QApplication,
    QCheckBox,
    QComboBox,
    QDialog,
    QDialogButtonBox,
    QFileDialog,
    QFormLayout,
    QFrame,
    QGridLayout,
    QHBoxLayout,
    QHeaderView,
    QLabel,
    QLineEdit,
    QListWidget,
    QListWidgetItem,
    QMainWindow,
    QMenu,
    QMessageBox,
    QProgressBar,
    QPushButton,
    QScrollArea,
    QSizePolicy,
    QSpinBox,
    QSplitter,
    QStackedWidget,
    QStyle,
    QStyledItemDelegate,
    QTableWidget,
    QTableWidgetItem,
    QTabWidget,
    QTextEdit,
    QVBoxLayout,
    QWidget,
)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pathlib import Path as _Path
_UI_ROOT = _Path(__file__).resolve().parent
for _cand in (
    os.environ.get("NT_SEAMLESS_DIR"),
    str(_UI_ROOT.parent / "nt-seamless"),
):
    if _cand and _Path(_cand).is_dir() and _cand not in sys.path:
        sys.path.insert(0, _cand)
if str(_UI_ROOT) not in sys.path:
    sys.path.insert(0, str(_UI_ROOT))

from orchestrator import backend as bk  # noqa: E402
import theme  # noqa: E402

STATE_ZH = {
    "running": "執行中",
    "hibernated": "休眠中",
    "shut off": "已關機",
    "paused": "已暫停",
    "no-vm": "只有映像檔",
}
ACTION_ZH = {"write": "寫入", "rename": "重新命名", "delete": "刪除", "create": "建立", "mkdir": "建立資料夾"}
QSTATE_ZH = {"undecided": "待決定", "interrupted": "中斷，請重新決定", "waiting": "等待中", "settled": "已決定", "info": "僅提醒"}
MOUNT_ZH = {"live": "透過執行中的 Windows", "ntfs3": "離線，核心 ntfs3", "disk": "離線，FUSE"}


class TaskWorker(QObject):
    log_sig = pyqtSignal(str)
    done_sig = pyqtSignal(object)
    err_sig = pyqtSignal(str)

    def __init__(self, fn: Callable[..., Any], *args: Any, **kwargs: Any):
        super().__init__()
        self.fn = fn
        self.args = args
        self.kwargs = kwargs

    def run(self) -> None:
        try:
            res = self.fn(*self.args, log=self.log_sig.emit, **self.kwargs)
            self.done_sig.emit(res)
        except Exception as e:
            self.err_sig.emit(f"{e}\n{traceback.format_exc(limit=3)}")


# ---- Small building blocks ----
def label(text: str = "", kind: str = "", px: int = 14, bold: bool = False, wrap: bool = False, copy: bool = False) -> QLabel:
    w = QLabel(text)
    w.setObjectName(kind)
    w.setTextFormat(Qt.PlainText)
    w.setFont(theme.font(px, QFont.DemiBold if bold else QFont.Normal))
    w.setWordWrap(wrap)
    if copy:
        w.setTextInteractionFlags(Qt.TextSelectableByMouse)
    return w


def button(text: str, slot: Callable[..., Any] | None = None, kind: str = "", tip: str = "", icon: str = "") -> QPushButton:
    w = QPushButton(text)
    w.setObjectName(kind)
    w.setToolTip(tip)
    if icon:
        w.setIcon(theme.icon(icon, theme.C["muted"] if kind == "quiet" else None))
    if slot:
        w.clicked.connect(lambda _=False: slot())
    return w


def check(text: str, on: bool = False, tip: str = "") -> QCheckBox:
    w = QCheckBox(text)
    w.setChecked(on)
    w.setToolTip(tip)
    return w


def row(*items: Any, stretch: bool = True, gap: int = 8) -> QHBoxLayout:
    lay = QHBoxLayout()
    lay.setSpacing(gap)
    for it in items:
        lay.addWidget(it)
    if stretch:
        lay.addStretch(1)
    return lay


def rule() -> QFrame:
    w = QFrame()
    w.setObjectName("rule")
    return w


class ElidedLabel(QLabel):
    """One line that shortens in the middle instead of widening the window; the tooltip has all of it."""

    def __init__(self, kind: str = "", mono: bool = False):
        super().__init__()
        self.setObjectName(kind)
        self.setFont(theme.font(13 if mono else 14, mono=mono))
        self.setSizePolicy(QSizePolicy.Ignored, QSizePolicy.Fixed)
        self.setTextInteractionFlags(Qt.TextSelectableByMouse)
        self._full = ""

    def set_full(self, text: str) -> None:
        self._full = text
        self.setToolTip(text)
        self._fit()

    def resizeEvent(self, ev: Any) -> None:
        super().resizeEvent(ev)
        self._fit()

    def _fit(self) -> None:
        one = " ".join(self._full.split())
        self.setText(self.fontMetrics().elidedText(one, Qt.ElideMiddle, max(0, self.width() - 2)))


class MemoryMeter(QWidget):
    """Maximum as the track, what Windows was given as the pale part, what it uses as the solid part."""

    def __init__(self) -> None:
        super().__init__()
        self.setFixedHeight(8)
        self.used = self.given = 0.0

    def set_values(self, used: int, given: int, maximum: int) -> None:
        m = max(maximum, given, 1)
        self.used, self.given = max(0, used) / m, given / m
        self.update()

    def paintEvent(self, _ev: Any) -> None:
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        clip = QPainterPath()
        clip.addRoundedRect(QRectF(self.rect()), 4, 4)
        p.setClipPath(clip)
        p.fillRect(self.rect(), QColor(theme.C["line"]))
        pale = QColor(theme.C["accent"])
        pale.setAlpha(95)
        p.fillRect(QRectF(0, 0, self.width() * self.given, 8), pale)
        p.fillRect(QRectF(0, 0, self.width() * self.used, 8), QColor(theme.C["accent"]))


class DiffColors(QSyntaxHighlighter):
    def highlightBlock(self, text: str) -> None:
        key = "muted" if text.startswith(("+++", "---", "@@")) else {"+": "accent", "-": "danger"}.get(text[:1])
        if key:
            f = QTextCharFormat()
            f.setForeground(QColor(theme.C[key]))
            self.setFormat(0, len(text), f)


# ---- The layer tree: every Bottle hangs below the image it was made from ----
INFO, GUIDES = Qt.UserRole + 1, Qt.UserRole + 2


def layer_rows(blist: list[bk.BottleInfo]) -> list[tuple[bk.BottleInfo | str, list[bool]]]:
    """Depth-first rows. Guides: per level, whether more siblings follow (the line goes on)."""
    names = {b.name for b in blist}
    below: dict[str, list[bk.BottleInfo]] = {}
    roots: list[str] = []
    placed: set[str] = set()
    for b in blist:
        inside = b.backing_name in names and b.backing_name != b.name
        key = b.backing_name if inside else "\0" + b.backing_name
        below.setdefault(key, []).append(b)
        if not inside and key not in roots:
            roots.append(key)
    rows: list[tuple[bk.BottleInfo | str, list[bool]]] = []

    def walk(key: str, guides: list[bool]) -> None:
        kids = below.get(key, [])
        for i, b in enumerate(kids):
            if b.name not in placed:
                placed.add(b.name)
                g = guides + [i < len(kids) - 1]
                rows.append((b, g))
                walk(b.name, g)

    for r in roots:
        rows.append((r[1:] or "獨立映像檔", []))
        walk(r, [])
    rows += [(b, [False]) for b in blist if b.name not in placed]
    return rows


class LayerDelegate(QStyledItemDelegate):
    STEP, X0 = 20, 20

    def sizeHint(self, _opt: Any, idx: Any) -> QSize:
        return QSize(120, 54 if idx.data(INFO) else 32)

    def paint(self, p: QPainter, opt: Any, idx: Any) -> None:
        C, r = theme.C, opt.rect
        b, guides = idx.data(INFO), idx.data(GUIDES) or []
        p.save()
        p.setRenderHint(QPainter.Antialiasing)
        behind = QColor(C["side"])
        if b and opt.state & (QStyle.State_Selected | QStyle.State_MouseOver):
            behind = QColor(C["select"] if opt.state & QStyle.State_Selected else C["raised"])
            p.setPen(QPen(QColor(C["accent"]), 1) if opt.state & QStyle.State_HasFocus else Qt.NoPen)
            p.setBrush(behind)
            p.drawRoundedRect(QRectF(r).adjusted(8.5, 1.5, -8.5, -1.5), 6, 6)

        p.setPen(QPen(QColor(C["edge"]), 1.4))
        mid = r.center().y()
        x = lambda level: self.X0 + level * self.STEP  # noqa: E731
        for lv, more in enumerate(guides):
            last = lv == len(guides) - 1
            if last:
                p.drawLine(x(lv), r.top(), x(lv), r.bottom() + 1 if more else mid)
                p.drawLine(x(lv), mid, x(lv + 1), mid)
            elif more:
                p.drawLine(x(lv), r.top(), x(lv), r.bottom() + 1)

        if not b:
            p.setBrush(QColor(C["edge"]))
            p.drawLine(x(0), mid, x(0), r.bottom() + 1)
            p.drawRoundedRect(QRectF(x(0) - 5, mid - 3, 10, 6), 2, 2)
            p.setPen(QColor(C["muted"]))
            p.setFont(theme.font(13))
            p.drawText(r.adjusted(x(0) + 14, 0, -12, 0), Qt.AlignVCenter, idx.data(Qt.DisplayRole))
            p.restore()
            return

        nx = x(len(guides))
        if idx.data(Qt.UserRole + 3):  # has children below
            p.drawLine(nx, mid, nx, r.bottom() + 1)
        theme.draw_state(p, QPointF(nx, mid), b.state, behind)

        right = r.right() - 18
        if b.queue_conflicts + b.queue_pending:
            n = str(b.queue_conflicts + b.queue_pending)
            p.setFont(theme.font(12, QFont.DemiBold))
            w = max(20, p.fontMetrics().horizontalAdvance(n) + 12)
            box = QRectF(right - w, mid - 10, w, 20)
            p.setPen(QPen(QColor(C["warn"]), 1.2))
            p.setBrush(Qt.NoBrush)
            p.drawRoundedRect(box, 10, 10)
            p.drawText(box, Qt.AlignCenter, n)
            right -= w + 6
        if b.protected:
            p.drawPixmap(right - 14, mid - 7, theme.pixmap("lock", C["muted"], 14))
            right -= 20
        tx = nx + 17
        p.setPen(QColor(C["text"]))
        p.setFont(theme.font(14, QFont.DemiBold))
        name = p.fontMetrics().elidedText(b.name, Qt.ElideRight, right - tx)
        p.drawText(QRect(tx, r.top() + 7, right - tx, 21), Qt.AlignVCenter, name)
        p.setFont(theme.font(12))
        p.setPen(QColor({"running": C["accent"], "hibernated": C["sleep"]}.get(b.state, C["muted"])))
        sub = f"{STATE_ZH.get(b.state, b.state)}  {bk._human_size(b.actual_size)}"
        p.drawText(QRect(tx, r.top() + 27, right - tx, 18), Qt.AlignVCenter, sub)
        p.restore()


# ---- Lightweight X11 window docking helper (pure ctypes libX11, zero external deps) ----
class _XClientMessageData(ctypes.Union):
    _fields_ = [("b", ctypes.c_char * 20), ("s", ctypes.c_short * 10), ("l", ctypes.c_long * 5)]


class _XClientMessageEvent(ctypes.Structure):
    _fields_ = [
        ("type", ctypes.c_int),
        ("serial", ctypes.c_ulong),
        ("send_event", ctypes.c_int),
        ("display", ctypes.c_void_p),
        ("window", ctypes.c_ulong),
        ("message_type", ctypes.c_ulong),
        ("format", ctypes.c_int),
        ("data", _XClientMessageData),
        ("_pad", ctypes.c_long * 16),
    ]


class _X11Docker:
    """Finds and flush-docks a top-level RAIL window (e.g. nt-win-systemsettings) beside a Qt wizard."""

    def __init__(self) -> None:
        self._lib: Any = None
        if os.environ.get("XDG_SESSION_TYPE", "").lower() == "wayland" and not os.environ.get("DISPLAY"):
            return
        try:
            lib = ctypes.CDLL(ctypes.util.find_library("X11") or "libX11.so.6")
            lib.XOpenDisplay.argtypes = [ctypes.c_char_p]
            lib.XOpenDisplay.restype = ctypes.c_void_p
            lib.XCloseDisplay.argtypes = [ctypes.c_void_p]
            lib.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
            lib.XDefaultRootWindow.restype = ctypes.c_ulong
            lib.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
            lib.XInternAtom.restype = ctypes.c_ulong
            lib.XGetWindowProperty.argtypes = [
                ctypes.c_void_p, ctypes.c_ulong, ctypes.c_ulong, ctypes.c_long, ctypes.c_long,
                ctypes.c_int, ctypes.c_ulong, ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_int),
                ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_void_p),
            ]
            lib.XGetWindowProperty.restype = ctypes.c_int
            lib.XFree.argtypes = [ctypes.c_void_p]
            lib.XMoveResizeWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int, ctypes.c_uint, ctypes.c_uint]
            lib.XRaiseWindow.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
            lib.XGetGeometry.argtypes = [
                ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ctypes.c_ulong),
                ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int),
                ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_uint),
                ctypes.POINTER(ctypes.c_uint), ctypes.POINTER(ctypes.c_uint),
            ]
            lib.XGetGeometry.restype = ctypes.c_int
            lib.XTranslateCoordinates.argtypes = [
                ctypes.c_void_p, ctypes.c_ulong, ctypes.c_ulong, ctypes.c_int, ctypes.c_int,
                ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_ulong),
            ]
            lib.XTranslateCoordinates.restype = ctypes.c_int
            lib.XSendEvent.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_long, ctypes.c_void_p]
            lib.XFlush.argtypes = [ctypes.c_void_p]
            self._lib = lib
        except OSError:
            self._lib = None

    def get_outer_frame_rect(self, xid: int) -> tuple[int, int, int, int] | None:
        """Return actual physical X11 outer frame (x, y, w, h) including WM titlebar/borders (HiDPI-exact)."""
        if not self._lib or not xid:
            return None
        dpy = self._lib.XOpenDisplay(None)
        if not dpy:
            return None
        try:
            root = self._lib.XDefaultRootWindow(dpy)
            rr = ctypes.c_ulong()
            x, y = ctypes.c_int(), ctypes.c_int()
            w, h, bw, dep = ctypes.c_uint(), ctypes.c_uint(), ctypes.c_uint(), ctypes.c_uint()
            if not self._lib.XGetGeometry(
                dpy, xid, ctypes.byref(rr), ctypes.byref(x), ctypes.byref(y),
                ctypes.byref(w), ctypes.byref(h), ctypes.byref(bw), ctypes.byref(dep),
            ):
                return None
            rx, ry = ctypes.c_int(), ctypes.c_int()
            ch = ctypes.c_ulong()
            self._lib.XTranslateCoordinates(dpy, xid, root, 0, 0, ctypes.byref(rx), ctypes.byref(ry), ctypes.byref(ch))
            atom_fe = self._lib.XInternAtom(dpy, b"_NET_FRAME_EXTENTS", 0)
            at, af, ni, ba = ctypes.c_ulong(), ctypes.c_int(), ctypes.c_ulong(), ctypes.c_ulong()
            prop = ctypes.c_void_p()
            fl = fr = ft = fb = 0
            if (
                self._lib.XGetWindowProperty(
                    dpy, xid, atom_fe, 0, 4, 0, 0,
                    ctypes.byref(at), ctypes.byref(af), ctypes.byref(ni), ctypes.byref(ba), ctypes.byref(prop),
                ) == 0
                and prop.value
                and ni.value >= 4
            ):
                try:
                    vals = (ctypes.c_ulong * 4).from_address(prop.value)
                    fl, fr, ft, fb = int(vals[0]), int(vals[1]), int(vals[2]), int(vals[3])
                finally:
                    self._lib.XFree(prop)
            return rx.value - fl, ry.value - ft, int(w.value) + fl + fr, int(h.value) + ft + fb
        finally:
            self._lib.XCloseDisplay(dpy)

    def find_by_wm_class(self, target_cls: str) -> int | None:
        if not self._lib:
            return None
        dpy = self._lib.XOpenDisplay(None)
        if not dpy:
            return None
        try:
            root = self._lib.XDefaultRootWindow(dpy)
            atom_list = self._lib.XInternAtom(dpy, b"_NET_CLIENT_LIST", 0)
            atom_class = self._lib.XInternAtom(dpy, b"WM_CLASS", 0)
            at, af, ni, ba = ctypes.c_ulong(), ctypes.c_int(), ctypes.c_ulong(), ctypes.c_ulong()
            prop = ctypes.c_void_p()
            if (
                self._lib.XGetWindowProperty(
                    dpy, root, atom_list, 0, 4096, 0, 0,
                    ctypes.byref(at), ctypes.byref(af), ctypes.byref(ni), ctypes.byref(ba), ctypes.byref(prop),
                ) != 0
                or not prop.value
            ):
                return None
            try:
                wids = list((ctypes.c_ulong * ni.value).from_address(prop.value))
            finally:
                self._lib.XFree(prop)
            needle = target_cls.lower().encode("utf-8")
            for wid in reversed(wids):
                at2, af2, ni2, ba2 = ctypes.c_ulong(), ctypes.c_int(), ctypes.c_ulong(), ctypes.c_ulong()
                p2 = ctypes.c_void_p()
                if (
                    self._lib.XGetWindowProperty(
                        dpy, wid, atom_class, 0, 256, 0, 0,
                        ctypes.byref(at2), ctypes.byref(af2), ctypes.byref(ni2), ctypes.byref(ba2), ctypes.byref(p2),
                    ) == 0
                    and p2.value
                ):
                    try:
                        parts = [x for x in ctypes.string_at(p2.value, ni2.value).lower().split(b"\x00") if x]
                        if needle in parts:
                            return int(wid)
                    finally:
                        self._lib.XFree(p2)
            return None
        finally:
            self._lib.XCloseDisplay(dpy)

    def move_resize(self, xid: int, x: int, y: int, w: int, h: int, activate: bool = False) -> bool:
        if not self._lib or not xid or w < 100 or h < 100:
            return False
        dpy = self._lib.XOpenDisplay(None)
        if not dpy:
            return False
        try:
            root = self._lib.XDefaultRootWindow(dpy)
            mask = (1 << 19) | (1 << 20)  # SubstructureNotifyMask | SubstructureRedirectMask
            atom_mr = self._lib.XInternAtom(dpy, b"_NET_MOVERESIZE_WINDOW", 0)
            ev = _XClientMessageEvent()
            ev.type = 33  # ClientMessage
            ev.send_event = 1
            ev.display = dpy
            ev.window = xid
            ev.message_type = atom_mr
            ev.format = 32
            # NorthWestGravity (1) | X(8) | Y(9) | W(10) | H(11) | Source=Pager(2<<12)
            ev.data.l[0] = 1 | (1 << 8) | (1 << 9) | (1 << 10) | (1 << 11) | (2 << 12)
            ev.data.l[1] = int(x)
            ev.data.l[2] = int(y)
            ev.data.l[3] = int(w)
            ev.data.l[4] = int(h)
            self._lib.XSendEvent(dpy, root, 0, mask, ctypes.byref(ev))
            self._lib.XMoveResizeWindow(dpy, xid, int(x), int(y), int(w), int(h))
            if activate:
                # EWMH _NET_ACTIVE_WINDOW (source=2 pager) reliably raises above maximized host windows in KWin/Mutter
                atom_act = self._lib.XInternAtom(dpy, b"_NET_ACTIVE_WINDOW", 0)
                act = _XClientMessageEvent()
                act.type = 33
                act.send_event = 1
                act.display = dpy
                act.window = xid
                act.message_type = atom_act
                act.format = 32
                act.data.l[0] = 2  # source = pager
                act.data.l[1] = 0
                act.data.l[2] = 0
                self._lib.XSendEvent(dpy, root, 0, mask, ctypes.byref(act))
                self._lib.XRaiseWindow(dpy, xid)
            self._lib.XFlush(dpy)
            return True
        finally:
            self._lib.XCloseDisplay(dpy)


_X11_DOCKER = _X11Docker()


class BrowserDefaultWizardDialog(QDialog):
    """Para-Automated wizard: deep-links Windows Default Apps straight to NTSeamlessBrowser
    over RAIL, flush-docks the Windows Settings window right beside the wizard so they move
    and close as one seamless unit, polls UserChoice in the background, and auto-closes once done.
    """

    DOCK_RIGHT_WIDTH_LOGICAL = 680

    def __init__(
        self,
        bottle_name: str,
        gpu: str,
        use_shm: bool,
        use_vsock_video: bool,
        cursor_park: str,
        anchor_screen: Any = None,
    ):
        # Independent top-level dialog (parent=None) so dragging/clicking the wizard never pulls
        # a maximized lsw-ui main window up over the docked Windows Settings RAIL window.
        super().__init__(None)
        self.bottle_name = bottle_name
        self.gpu = gpu
        self.use_shm = use_shm
        self.use_vsock_video = use_vsock_video
        self.cursor_park = cursor_park
        self._anchor_screen = anchor_screen
        self._busy = False
        self._finished = False
        self._positioned = False
        self._docked_xid: int | None = None
        self._dock_attempts = 0
        self._threads: list[QThread] = []

        self.setWindowTitle(f"設定 Linux 預設瀏覽器 — {bottle_name}")
        self.setMinimumSize(400, 500)
        self.resize(420, 540)

        lay = QVBoxLayout(self)
        lay.setContentsMargins(20, 18, 20, 18)
        lay.setSpacing(12)

        lay.addWidget(label("將 Windows 網頁連結全部交給 Linux 瀏覽器開啟", bold=True, px=16, wrap=True))
        lay.addWidget(
            label(
                "右側會直接貼齊顯示 Windows 的「NTSeamlessBrowser」預設應用程式頁。\n"
                "請在右側視窗最上方點一下「設為預設值 (Set default)」，偵測生效後會自動關閉設定視窗。",
                "muted",
                13,
                wrap=True,
            )
        )

        card = QFrame()
        card.setObjectName("panel")
        cl = QVBoxLayout(card)
        cl.setContentsMargins(14, 14, 14, 14)
        cl.setSpacing(10)
        self.lbl_s1 = label("⏳ 1. 註冊 NTSeamlessBrowser 與 DISM 預設關聯...", "muted", 13, wrap=True)
        self.lbl_s2 = label("○  2. 透過 RAIL 投影並貼齊右側 Windows 設定視窗", "muted", 13, wrap=True)
        self.lbl_s3 = label("○  3. 在右側視窗最上方點一下「設為預設值 (Set default)」", "muted", 13, wrap=True)
        self.lbl_cur = label("", "muted", 12, wrap=True, copy=True)
        for w in (self.lbl_s1, self.lbl_s2, self.lbl_s3, self.lbl_cur):
            cl.addWidget(w)
        lay.addWidget(card)
        lay.addStretch(1)

        self.btn_reopen = button("重新投影 / 對齊", self._start_step, tip="重新投影或將右側 Windows 設定視窗貼齊回來")
        self.btn_test = button("測試開啟網頁", self._test_url, tip="從 Windows Shell 開啟 https://github.com/PenguinTruck 驗證轉送到 Linux 瀏覽器")
        self.btn_test.setEnabled(False)
        self.btn_close = button("關閉", self.accept, "primary")
        lay.addLayout(row(self.btn_reopen, self.btn_test, self.btn_close, gap=8))

        self._poll_timer = QTimer(self)
        self._poll_timer.setInterval(1000)
        self._poll_timer.timeout.connect(self._poll_once)

        self._dock_find_timer = QTimer(self)
        self._dock_find_timer.setInterval(150)
        self._dock_find_timer.timeout.connect(self._try_attach_settings_window)

        self._dock_sync_timer = QTimer(self)
        self._dock_sync_timer.setSingleShot(True)
        self._dock_sync_timer.setInterval(35)
        self._dock_sync_timer.timeout.connect(self._sync_dock_position)

        QTimer.singleShot(120, self._start_step)

    def showEvent(self, ev: Any) -> None:
        super().showEvent(ev)
        if not self._positioned:
            self._positioned = True
            scr = self._anchor_screen or self.screen() or QApplication.primaryScreen()
            if scr:
                ag = scr.availableGeometry()
                total_w = self.width() + self.DOCK_RIGHT_WIDTH_LOGICAL
                x = max(ag.left() + 12, ag.left() + (ag.width() - total_w) // 2)
                y = max(ag.top() + 20, ag.top() + (ag.height() - self.height()) // 2)
                self.move(x, y)

    def moveEvent(self, ev: Any) -> None:
        super().moveEvent(ev)
        if self._docked_xid and not self._finished:
            self._dock_sync_timer.start()

    def resizeEvent(self, ev: Any) -> None:
        super().resizeEvent(ev)
        if self._docked_xid and not self._finished:
            self._dock_sync_timer.start()

    def _dock_target_rect(self) -> tuple[int, int, int, int]:
        # Query actual physical X11 outer frame of this wizard so HiDPI scaling (1.25x/1.375x/1.5x/2x)
        # and WM titlebar extents align pixel-for-pixel with the docked RAIL window.
        dpr = float(self.devicePixelRatioF() or 1.0)
        scr = self.screen() or self._anchor_screen or QApplication.primaryScreen()
        ag = scr.availableGeometry() if scr else QRect(0, 0, 1920, 1080)
        scr_geo = scr.geometry() if scr else QRect(0, 0, 1920, 1080)
        # Convert Qt logical screen right edge to physical X11 pixels
        mon_right_px = int(round((scr_geo.left() + scr_geo.width()) * dpr)) if scr_geo.left() == 0 else int(round(ag.left() + ag.width() * dpr))
        outer = _X11_DOCKER.get_outer_frame_rect(int(self.winId()))
        if outer:
            fx, fy, fw, fh = outer
            sx = fx + fw
            sy = fy
            sh = max(500, fh)
            # Infer physical monitor right edge cleanly from wizard's actual physical X coordinate
            phys_mon_w = int(round(scr_geo.width() * dpr))
            mon_idx = max(0, fx // max(1, phys_mon_w))
            mon_right_px = (mon_idx + 1) * phys_mon_w
        else:
            fg = self.frameGeometry()
            sx = int(round((fg.right() + 1) * dpr))
            sy = int(round(fg.top() * dpr))
            sh = max(500, int(round(fg.height() * dpr)))
        want_w = int(round(self.DOCK_RIGHT_WIDTH_LOGICAL * dpr))
        avail_w = max(560, mon_right_px - sx - 12)
        sw = min(want_w, avail_w)
        return sx, sy, sw, sh

    def _sync_dock_position(self, activate: bool = False) -> None:
        if not self._docked_xid or self._finished:
            return
        x, y, w, h = self._dock_target_rect()
        _X11_DOCKER.move_resize(self._docked_xid, x, y, w, h, activate=activate)

    def _try_attach_settings_window(self) -> None:
        self._dock_attempts += 1
        xid = _X11_DOCKER.find_by_wm_class("nt-win-systemsettings")
        if xid:
            self._docked_xid = xid
            self._dock_find_timer.stop()
            self._sync_dock_position(activate=True)
            # Re-snap + re-activate once after 450ms in case RAIL restores cached geometry on map
            QTimer.singleShot(450, lambda: self._sync_dock_position(activate=True))
            self.lbl_s2.setText("✓  2. 已投影並貼齊右側 Windows 設定視窗（NTSeamlessBrowser）")
        elif self._dock_attempts >= 80:  # ~12s
            self._dock_find_timer.stop()

    def _spawn(self, fn: Callable[..., Any], on_done: Callable[[Any], None], on_err: Callable[[str], None]) -> None:
        th = QThread(self)
        wk = TaskWorker(fn)
        wk.moveToThread(th)
        th.started.connect(wk.run)

        def _cleanup() -> None:
            th.quit()
            th.wait(1500)
            if th in self._threads:
                self._threads.remove(th)
            wk.deleteLater()
            th.deleteLater()

        wk.done_sig.connect(lambda res: (_cleanup(), on_done(res)))
        wk.err_sig.connect(lambda err: (_cleanup(), on_err(err)))
        self._threads.append(th)
        th.start()

    def _start_step(self) -> None:
        if self._busy:
            return
        self._busy = True
        self._finished = False
        self._poll_timer.stop()
        self._dock_find_timer.stop()
        self._dock_attempts = 0
        self.btn_reopen.setEnabled(False)
        self.lbl_s1.setText("⏳ 1. 註冊 NTSeamlessBrowser 與 DISM 預設關聯...")
        self.lbl_s2.setText("○  2. 透過 RAIL 投影並貼齊右側 Windows 設定視窗")
        self.lbl_s3.setText("○  3. 在右側視窗最上方點一下「設為預設值 (Set default)」")

        def _work(log: Any = None) -> dict[str, Any]:
            return bk.open_default_browser_settings(
                self.bottle_name,
                gpu=self.gpu,
                use_shm=self.use_shm,
                use_vsock_video=self.use_vsock_video,
                cursor_park=self.cursor_park,
                log=log,
            )

        def _done(st: dict[str, Any]) -> None:
            self._busy = False
            self.btn_reopen.setEnabled(True)
            self.lbl_s1.setText("✓  1. 已註冊 NTSeamlessBrowser（含 DISM 預設關聯匯入）")
            if st.get("is_default"):
                self._mark_complete(st, auto_close_settings=False)
            else:
                self.lbl_s2.setText("⏳ 2. 正在貼齊右側 Windows 設定視窗（NTSeamlessBrowser）...")
                self.lbl_s3.setText("👉 3. 請在右側視窗最上方點一下「設為預設值 (Set default)」...")
                self.lbl_cur.setText(f"目前 Windows 設定：http={st.get('http_progid') or '(未設)'} / https={st.get('https_progid') or '(未設)'}")
                self._dock_find_timer.start()
                self._poll_timer.start()

        def _err(msg: str) -> None:
            self._busy = False
            self.btn_reopen.setEnabled(True)
            self.lbl_s1.setText("✗  步驟失敗，請確認虛擬機已開機且 QGA 可連線")
            self.lbl_cur.setText(msg.splitlines()[0] if msg else "未知錯誤")

        self._spawn(_work, _done, _err)

    def _poll_once(self) -> None:
        if self._busy or self._finished:
            return
        self._busy = True

        def _work(log: Any = None) -> dict[str, Any]:
            return bk.get_default_browser_status(self.bottle_name)

        def _done(st: dict[str, Any]) -> None:
            self._busy = False
            if self._finished:
                return
            self.lbl_cur.setText(f"目前 Windows 設定：http={st.get('http_progid') or '(未設)'} / https={st.get('https_progid') or '(未設)'}")
            if st.get("is_default"):
                self._mark_complete(st, auto_close_settings=True)

        def _err(_msg: str) -> None:
            self._busy = False

        self._spawn(_work, _done, _err)

    def _mark_complete(self, st: dict[str, Any], auto_close_settings: bool) -> None:
        self._finished = True
        self._poll_timer.stop()
        self._dock_find_timer.stop()
        self._docked_xid = None
        self.lbl_s2.setText("✓  2. Windows 預設應用程式設定已確認")
        self.lbl_s3.setText("✓  3. 完成！Windows 內所有 http/https 連結現在都會直接由 Linux 瀏覽器開啟")
        self.lbl_cur.setText(f"目前 Windows 設定：http={st.get('http_progid')} / https={st.get('https_progid')}")
        self.btn_test.setEnabled(True)
        self.btn_close.setText("完成")
        if auto_close_settings:
            self._spawn(lambda log=None: bk.close_default_browser_settings(self.bottle_name, log=log), lambda _: None, lambda _: None)

    def _test_url(self) -> None:
        self.btn_test.setEnabled(False)
        self._spawn(
            lambda log=None: bk.test_browser_handoff(
                self.bottle_name,
                gpu=self.gpu,
                use_shm=self.use_shm,
                use_vsock_video=self.use_vsock_video,
                cursor_park=self.cursor_park,
                log=log,
            ),
            lambda _: self.btn_test.setEnabled(True),
            lambda msg: (self.btn_test.setEnabled(True), self.lbl_cur.setText(msg.splitlines()[0])),
        )

    def closeEvent(self, ev: Any) -> None:
        self._poll_timer.stop()
        self._dock_find_timer.stop()
        self._dock_sync_timer.stop()
        had_dock = self._docked_xid is not None and not self._finished
        self._docked_xid = None
        for th in list(self._threads):
            th.quit()
            th.wait(1000)
        if had_dock:
            # Close the docked Windows Settings window cleanly when user cancels/closes the wizard
            try:
                bk.close_default_browser_settings(self.bottle_name)
            except Exception:
                pass
        super().closeEvent(ev)


class CreateBottleDialog(QDialog):
    def __init__(self, parent: QWidget | None = None):
        super().__init__(parent)
        self.setWindowTitle("新建 Bottle")
        self.setMinimumWidth(560)
        lay = QVBoxLayout(self)
        lay.setContentsMargins(24, 20, 24, 20)
        lay.setSpacing(12)

        def form() -> QFormLayout:
            f = QFormLayout()
            f.setHorizontalSpacing(16)
            f.setVerticalSpacing(10)
            f.setLabelAlignment(Qt.AlignLeft | Qt.AlignVCenter)
            f.setFieldGrowthPolicy(QFormLayout.ExpandingFieldsGrow)
            return f

        def spin(lo: int, hi: int, step: int, val: int, unit: str = "") -> QSpinBox:
            s = QSpinBox()
            s.setRange(lo, hi)
            s.setSingleStep(step)
            s.setValue(val)
            s.setSuffix(unit)
            s.setFixedWidth(130)
            return s

        self.ed_name = QLineEdit()
        self.ed_name.setPlaceholderText("例如 game1、office")
        self.cb_parent = QComboBox()
        self.cb_parent.setSizeAdjustPolicy(QComboBox.AdjustToMinimumContentsLengthWithIcon)
        self.cb_parent.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Fixed)
        for text, path in bk.list_parent_candidates():
            self.cb_parent.addItem(text, path)
        f1 = form()
        f1.addRow("名稱", self.ed_name)
        f1.addRow("建立在", self.cb_parent)
        lay.addLayout(f1)
        lay.addWidget(label("父層本身不會被改動。以 dev1 為父層時，裡面裝好的 agent 會一併繼承。", "muted", 13, wrap=True))

        lay.addSpacing(4)
        lay.addWidget(rule())
        lay.addWidget(label("資源", bold=True))
        self.sp_vcpu = spin(1, os.cpu_count() or 16, 1, 4)
        self.sp_max_ram = spin(2048, 32768, 1024, 8192, " MB")
        self.sp_cur_ram = spin(1280, 32768, 512, 2048, " MB")
        f2 = form()
        f2.addRow("vCPU", self.sp_vcpu)
        f2.addRow("記憶體上限", self.sp_max_ram)
        f2.addRow("開機時記憶體", self.sp_cur_ram)
        lay.addLayout(f2)

        lay.addSpacing(4)
        lay.addWidget(rule())
        lay.addWidget(label("整合功能", bold=True))
        self.sp_shmem = spin(64, 512, 64, 128, " MB")
        self.chk_shmem = check("共享記憶體畫面 (IVSHMEM)", True, "畫面、游標和輸入法零拷貝傳輸")
        self.chk_shmem.toggled.connect(self.sp_shmem.setEnabled)
        self.chk_vsock = check("VSOCK 通道", True, "Vulkan GPU、執行中掛載 C:\\ 和影像傳輸都需要它")
        self.chk_balloon = check("彈性記憶體 (Auto-Balloon)", True, "依 Windows 實際用量調整，使用 memfd shared")
        self.chk_balloon.toggled.connect(self.sp_cur_ram.setEnabled)
        self.chk_net = check("網路 (VirtIO NAT)", True)
        self.chk_gatefs = check("舊版 VirtIO-FS (nt_gatefs)，通常不需要", False)
        shm = row(self.chk_shmem)
        shm.addWidget(self.sp_shmem)
        lay.addLayout(shm)
        for w in (self.chk_vsock, self.chk_balloon, self.chk_net, self.chk_gatefs):
            lay.addWidget(w)

        lay.addSpacing(8)
        btns = QDialogButtonBox(QDialogButtonBox.Ok | QDialogButtonBox.Cancel)
        ok = btns.button(QDialogButtonBox.Ok)
        ok.setText("建立")
        ok.setObjectName("primary")
        btns.button(QDialogButtonBox.Cancel).setText("取消")
        for b in btns.buttons():
            b.setIcon(theme.QIcon())
        btns.accepted.connect(self.accept)
        btns.rejected.connect(self.reject)
        lay.addWidget(btns)

    def values(self) -> dict[str, Any]:
        return {
            "name": self.ed_name.text().strip(),
            "backing_path": self.cb_parent.currentData(),
            "vcpus": self.sp_vcpu.value(),
            "max_ram_mb": self.sp_max_ram.value(),
            "cur_ram_mb": self.sp_cur_ram.value(),
            "enable_shmem": self.chk_shmem.isChecked(),
            "shmem_mb": self.sp_shmem.value(),
            "enable_vsock": self.chk_vsock.isChecked(),
            "enable_balloon": self.chk_balloon.isChecked(),
            "enable_net": self.chk_net.isChecked(),
            "enable_gatefs": self.chk_gatefs.isChecked(),
        }


class MainWindow(QMainWindow):
    def __init__(self) -> None:
        super().__init__()
        self.setWindowTitle("NT-Seamless")
        self.resize(1180, 800)
        self.setMinimumSize(860, 560)

        self.bottles: dict[str, bk.BottleInfo] = {}
        self.selected_name: str | None = None
        self.active_threads: list[tuple[QThread, TaskWorker]] = []
        self.busy_count = 0
        self._layer_sig: Any = None
        self._diff_of: tuple[str, int] | None = None

        self._build_ui()
        self._refresh_all()
        self.list_bottles.setFocus()

        self.timer = QTimer(self)
        self.timer.setInterval(4000)
        self.timer.timeout.connect(self._auto_refresh)
        self.timer.start()

    # ---- Layout ----
    def _build_ui(self) -> None:
        root = QWidget()
        self.setCentralWidget(root)
        outer = QVBoxLayout(root)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.setSpacing(0)

        main = QSplitter(Qt.Horizontal)
        main.setHandleWidth(1)
        main.setChildrenCollapsible(False)
        main.addWidget(self._build_side())
        main.addWidget(self._build_detail())
        main.setStretchFactor(1, 1)
        main.setSizes([290, 890])

        self.txt_log = QTextEdit()
        self.txt_log.setObjectName("log")
        self.txt_log.setReadOnly(True)
        self.txt_log.setFont(theme.font(12, mono=True))
        self.txt_log.hide()
        split = QSplitter(Qt.Vertical)
        split.setHandleWidth(1)
        split.setChildrenCollapsible(False)
        split.addWidget(main)
        split.addWidget(self.txt_log)
        split.setStretchFactor(0, 1)
        split.setSizes([600, 190])
        outer.addWidget(split, 1)

        self.busy = QProgressBar()
        self.busy.setRange(0, 0)
        self.busy.setTextVisible(False)
        self.busy.hide()
        outer.addWidget(self.busy)
        strip = QWidget()
        strip.setObjectName("strip")
        sl = QHBoxLayout(strip)
        sl.setContentsMargins(20, 3, 12, 3)
        self.lbl_last = ElidedLabel("muted")
        self.lbl_last.set_full("就緒")
        self.btn_log = button("操作紀錄", kind="quiet", icon="up")
        self.btn_log.setCheckable(True)
        self.btn_log.toggled.connect(self._show_log)
        sl.addWidget(self.lbl_last, 1)
        sl.addWidget(self.btn_log)
        outer.addWidget(strip)

    def _show_log(self, on: bool) -> None:
        self.txt_log.setVisible(on)
        self.btn_log.setIcon(theme.icon("down" if on else "up", theme.C["muted"]))

    def _build_side(self) -> QWidget:
        side = QWidget()
        side.setObjectName("side")
        side.setMinimumWidth(260)
        lay = QVBoxLayout(side)
        lay.setContentsMargins(0, 14, 0, 14)
        lay.setSpacing(6)

        self.btn_create = button("新建", self._act_create, icon="plus")
        btn_ref = button("", self._refresh_all, "quiet", "重新整理", "refresh")
        btn_ref.setAccessibleName("重新整理")
        head = QHBoxLayout()
        head.setContentsMargins(16, 0, 14, 4)
        head.addWidget(label("Bottles", px=17, bold=True), 1)
        head.addWidget(btn_ref)
        head.addWidget(self.btn_create)
        lay.addLayout(head)

        self.list_bottles = QListWidget()
        self.list_bottles.setObjectName("bottles")
        self.list_bottles.setItemDelegate(LayerDelegate(self.list_bottles))
        self.list_bottles.setMouseTracking(True)
        self.list_bottles.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        self.list_bottles.setVerticalScrollMode(QListWidget.ScrollPerPixel)
        self.list_bottles.currentItemChanged.connect(self._on_bottle_selected)
        lay.addWidget(self.list_bottles, 1)

        lay.addWidget(rule())
        host = QVBoxLayout()
        host.setContentsMargins(16, 8, 14, 0)
        host.setSpacing(6)
        host.addWidget(label("這台電腦", bold=True))
        self.lbl_vk = label("", "muted", 13, wrap=True)
        host.addWidget(self.lbl_vk)
        self.cb_gpu = QComboBox()
        self.cb_gpu.addItem("NVIDIA (RTX 3050)", "nvidia")
        self.cb_gpu.addItem("Intel (Iris Xe)", "intel")
        self.cb_gpu.setToolTip("Windows 程式使用的 GPU。開機和啟動程式時也會套用")
        self.btn_vk = button("啟動", self._act_restart_vk)
        gpu = QHBoxLayout()
        gpu.addWidget(self.cb_gpu, 1)
        gpu.addWidget(self.btn_vk)
        host.addLayout(gpu)
        self.lbl_ntfs = label("", "muted", 13, wrap=True)
        self.btn_install_helper = button("更新掛載 helper", self._act_install_helper, tip="優先使用 pkexec 彈窗授權，否則開啟系統預設終端機執行 sudo install.sh")
        self.btn_install_helper.hide()
        self.lbl_counts = label("", "muted", 13, wrap=True)
        for w in (self.lbl_ntfs, self.btn_install_helper, self.lbl_counts):
            host.addWidget(w)
        lay.addLayout(host)
        return side

    def _build_detail(self) -> QWidget:
        right = QWidget()
        lay = QVBoxLayout(right)
        lay.setContentsMargins(0, 20, 0, 0)
        lay.setSpacing(12)

        self.lbl_title = label("", px=25, bold=True, copy=True)
        self.lbl_state = label("", "muted", wrap=True, copy=True)
        words = QVBoxLayout()
        words.setSpacing(2)
        words.addWidget(self.lbl_title)
        words.addWidget(self.lbl_state)

        self.btn_start = button("開機", self._act_start, "primary")
        self.btn_spice = button("完整桌面", self._act_spice, tip="用 SPICE 視窗開啟整個 Windows 桌面")
        self.btn_hibernate = button("休眠", self._act_hibernate, tip="先暫停檔案服務並整理佇列，再存下狀態、釋放記憶體")
        self.btn_shutdown = button("關機", lambda: self._act_shutdown(force=False))
        self.btn_more = button("更多", kind="menu")
        menu = QMenu(self.btn_more)
        self.btn_force_off = menu.addAction("強制斷電…", lambda: self._act_shutdown(force=True))
        menu.addSeparator()
        self.btn_reset = menu.addAction("重置…", self._act_reset)
        self.btn_delete = menu.addAction("刪除…", self._act_delete)
        self.btn_more.setMenu(menu)
        acts = QHBoxLayout()
        acts.setSpacing(8)
        for w in (self.btn_start, self.btn_spice, self.btn_hibernate, self.btn_shutdown, self.btn_more):
            acts.addWidget(w)
        head = QHBoxLayout()
        head.setContentsMargins(24, 0, 24, 0)
        head.setSpacing(20)
        head.addLayout(words, 1)
        head.addLayout(acts)
        head.setAlignment(acts, Qt.AlignTop)
        lay.addLayout(head)

        self.tabs = QTabWidget()
        self.tabs.setDocumentMode(True)
        self.tabs.tabBar().setDrawBase(False)
        self.tabs.tabBar().setExpanding(False)
        self.tabs.addTab(self._build_apps(), "程式")
        self.tabs.addTab(self._build_files(), "檔案")
        self.tabs.addTab(self._build_changes(), "變更")
        self.tabs.addTab(self._build_registry(), "登錄檔")
        self.tabs.addTab(self._build_system(), "系統")
        lay.addWidget(self.tabs, 1000)
        lay.addStretch(1)  # keeps the heading at the top while the tabs are hidden
        return right

    @staticmethod
    def _page() -> tuple[QScrollArea, QVBoxLayout]:
        area = QScrollArea()
        area.setWidgetResizable(True)
        area.setFrameShape(QFrame.NoFrame)
        holder = QWidget()
        holder.setObjectName("page")
        side = QHBoxLayout(holder)
        side.setContentsMargins(24, 20, 24, 24)
        body = QWidget()
        body.setMaximumWidth(900)
        side.addWidget(body, 1)
        lay = QVBoxLayout(body)
        lay.setContentsMargins(0, 0, 0, 0)
        lay.setSpacing(10)
        area.setWidget(holder)
        area.viewport().setAutoFillBackground(False)
        return area, lay

    @staticmethod
    def _section(lay: QVBoxLayout, title: str, about: str = "", first: bool = False) -> None:
        if not first:
            lay.addSpacing(12)
            lay.addWidget(rule())
            lay.addSpacing(6)
        lay.addWidget(label(title, px=15, bold=True))
        if about:
            lay.addWidget(label(about, "muted", 13, wrap=True))

    def _build_apps(self) -> QWidget:
        area, lay = self._page()

        # Runner switcher card (RealNT KVM/RAIL <-> Wine over kernel ntfs3, 0-conversion)
        rcard = QFrame()
        rcard.setObjectName("panel")
        rl = QHBoxLayout(rcard)
        rl.setContentsMargins(16, 12, 16, 12)
        rl.setSpacing(10)
        self.lbl_runner = label("", bold=True)
        self.lbl_runner_sub = label("", "muted", 13, wrap=True)
        rw = QVBoxLayout()
        rw.setSpacing(2)
        rw.addWidget(self.lbl_runner)
        rw.addWidget(self.lbl_runner_sub)
        self.btn_switch_runner = button("切換引擎", self._act_switch_runner)
        self.btn_stop_wine = button("結束 Wine", self._act_stop_wine)
        self.btn_stop_wine.hide()
        rl.addLayout(rw, 1)
        rl.addWidget(self.btn_stop_wine)
        rl.addWidget(self.btn_switch_runner)
        lay.addWidget(rcard)

        self.lbl_apps_hint = label("", "muted", wrap=True)
        lay.addWidget(self.lbl_apps_hint)
        self.app_widgets: list[QWidget] = []

        def tiles(items: list[tuple[str, str, str, str]]) -> None:
            grid = QGridLayout()
            grid.setSpacing(8)
            for c in range(4):
                grid.setColumnStretch(c, 1)
            for i, (name, ic, exe, arg) in enumerate(items):
                b = button(name, lambda e=exe, a=arg: self._act_launch_rail(e, a), "tile", exe, ic)
                b.setIconSize(QSize(20, 20))
                grid.addWidget(b, i // 4, i % 4)
                self.app_widgets.append(b)
            lay.addLayout(grid)

        self._section(lay, "Windows 程式", first=True)
        tiles([
            ("檔案總管", "folder", r"C:\Windows\explorer.exe", r"C:\Users\dev"),
            ("記事本", "note", r"C:\Windows\System32\notepad.exe", ""),
            ("小畫家", "brush", r"C:\Windows\System32\mspaint.exe", ""),
            ("命令提示字元", "prompt", r"C:\Windows\System32\cmd.exe", ""),
            ("PowerShell", "shell", r"C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe", ""),
        ])
        lay.addSpacing(10)
        lay.addWidget(label("GPU 測試", px=15, bold=True))
        tiles([
            ("Vulkan", "triangle", r"C:\nt-seamless\vk-demo.exe", ""),
            ("Direct3D 11", "cube", r"C:\nt-seamless\d3d11-demo.exe", ""),
            ("OpenGL", "globe", r"C:\nt-seamless\gl-demo.exe", ""),
        ])

        self._section(lay, "其他程式")
        self.ed_app = QLineEdit(r"C:\Windows\explorer.exe")
        self.ed_app.setPlaceholderText(r"C:\Games\MyGame.exe")
        self.ed_app.setAccessibleName("程式路徑")
        self.ed_args = QLineEdit()
        self.ed_args.setPlaceholderText("參數（選填）")
        for e in (self.ed_app, self.ed_args):
            e.setFont(theme.font(13, mono=bool(e is self.ed_app)))
        run = lambda: self._act_launch_rail(self.ed_app.text().strip(), self.ed_args.text().strip())  # noqa: E731
        btn_run = button("啟動", run, "primary")
        self.ed_app.returnPressed.connect(run)
        self.ed_args.returnPressed.connect(run)
        cust = QHBoxLayout()
        cust.setSpacing(8)
        cust.addWidget(self.ed_app, 3)
        cust.addWidget(self.ed_args, 2)
        cust.addWidget(btn_run)
        lay.addLayout(cust)
        self.app_widgets += [self.ed_app, self.ed_args, btn_run]

        self._section(lay, "畫面傳輸", "下次啟動程式時套用。")
        self.chk_rail_shm = check("使用共享記憶體 (IVSHMEM)", True, "零拷貝，對應 --shm；關閉時改用 RDPGFX")
        self.chk_rail_vsock = check("允許 VSOCK 影像備援", True, "關閉時加上 --no-vsock-video")
        lay.addLayout(row(self.chk_rail_shm, self.chk_rail_vsock, gap=24))

        self.cb_cursor_park = QComboBox()
        self.cb_cursor_park.addItem("虛擬停車螢幕 200×200（預設・零疊層・反作弊安全）", "monitor")
        self.cb_cursor_park.addItem("1×1 隱形攔截窗（Windows 顯示設定無多餘螢幕）", "window")
        self.cb_cursor_park.addItem("關閉（原生 RDP・最純淨降級）", "none")
        self.cb_cursor_park.setToolTip("KWin 接管拖曳或滑鼠離開 Windows 視窗時的游標停放方式（對應 --cursor-park）")
        lay.addLayout(row(label("游標停放模式", "muted", 13), self.cb_cursor_park, gap=10))

        self._section(lay, "Linux 瀏覽器整合 (URL 轉送)", "讓 Windows 內所有 http/https/mailto 連結透過 AF_VSOCK 直接由 Linux 預設瀏覽器開啟。")
        self.btn_browser_wizard = button(
            "一鍵設定預設瀏覽器（引導精靈）",
            self._act_browser_wizard,
            tip="自動註冊 NTSeamlessBrowser 並無縫投影 Windows 預設應用程式頁面，點 1 下後自動完成收尾",
        )
        self.btn_browser_test = button(
            "測試開啟連結",
            self._act_browser_test,
            tip="從 Windows Shell 開啟 https://github.com/PenguinTruck 測試是否轉送至 Linux 瀏覽器",
        )
        lay.addLayout(row(self.btn_browser_wizard, self.btn_browser_test, gap=8))

        self._section(lay, "低延遲音訊同步 (IVSHMEM)", "透過共享記憶體無鎖環形緩衝區傳輸，支援 JACK / PipeWire / PulseAudio / ALSA 與雙路麥克風切換。")
        self.lbl_audio_status = label("音訊狀態：尚未啟動", "muted", 13, wrap=True, copy=True)
        lay.addWidget(self.lbl_audio_status)

        self.cb_audio_backend = QComboBox()
        self.cb_audio_backend.addItem("自動偵測（PipeWire / Pulse / JACK / ALSA）", "auto")
        self.cb_audio_backend.addItem("JACK RT（超低延遲直連 jackd）", "jack")
        self.cb_audio_backend.addItem("PulseAudio（走系統混音器 / Viper）", "pulse")
        self.cb_audio_backend.addItem("PipeWire（原生低延遲）", "pipewire")
        self.cb_audio_backend.addItem("ALSA（直接硬體輸出）", "alsa")

        self.cb_audio_mic = QComboBox()
        self.cb_audio_mic.addItem("自動（有虛擬線走 IVSHMEM，否則走 RDP AUDIN）", "auto")
        self.cb_audio_mic.addItem("IVSHMEM 虛擬線（超低延遲，需 VB-Cable）", "shm-vcable")
        self.cb_audio_mic.addItem("RDP AUDIN（免驅動・反作弊安全降級）", "rdp-audin")
        self.cb_audio_mic.addItem("僅播放（關閉麥克風）", "off")

        self.btn_audio_apply = button("啟動 / 套用音訊", self._act_audio_apply, "primary")
        self.btn_audio_stop = button("停止音訊", self._act_audio_stop)
        lay.addLayout(row(label("輸出後端"), self.cb_audio_backend, gap=10))
        lay.addLayout(row(label("麥克風模式"), self.cb_audio_mic, gap=10))
        lay.addLayout(row(self.btn_audio_apply, self.btn_audio_stop, gap=8))
        lay.addStretch(1)
        return area

    def _build_files(self) -> QWidget:
        area, lay = self._page()
        panel = QFrame()
        panel.setObjectName("panel")
        pl = QHBoxLayout(panel)
        pl.setContentsMargins(16, 14, 16, 14)
        pl.setSpacing(8)
        self.lbl_mnt = label("", bold=True)
        self.lbl_mnt_path = ElidedLabel("muted", mono=True)
        self.lbl_mnt_more = label("", "muted", 13, wrap=True, copy=True)
        words = QVBoxLayout()
        words.setSpacing(3)
        for w in (self.lbl_mnt, self.lbl_mnt_path, self.lbl_mnt_more):
            words.addWidget(w)
        self.btn_open_dolphin = button("開啟資料夾", self._act_open_dolphin, "primary")
        self.btn_unmount = button("卸載", self._act_unmount)
        pl.addLayout(words, 1)
        pl.addWidget(self.btn_open_dolphin)
        pl.addWidget(self.btn_unmount)
        lay.addWidget(panel)

        lay.addSpacing(14)
        self._section(lay, "Windows 執行中", "透過 VSOCK 讀寫執行中的 C:\\。休眠後仍可寫入，變更會排入佇列。", first=True)
        self.cb_access = QComboBox()
        self.cb_access.addItem("一般使用者，遵守 UAC 和 ACL", "user")
        self.cb_access.addItem("系統管理員，保留 TrustedInstaller 保護", "admin")
        self.cb_access.addItem("SYSTEM，最高權限", "system")
        self.cb_access.setToolTip("nt-fs-agent 的 -T 模式")
        self.chk_auto_live = check("開機後自動掛載", True)
        lay.addLayout(row(label("存取權限"), self.cb_access, self.chk_auto_live, gap=14))
        self.btn_live_up = button("掛載 C:\\", self._act_mount_live, tip="同時更新並重新啟動 nt-fs-agent")
        self.lbl_live_why = label("", "muted", 13)
        lay.addLayout(row(self.btn_live_up, self.lbl_live_why, gap=12))

        self._section(lay, "Windows 關機時", "直接掛載磁碟映像，速度最快，可以給 Wine 讀寫。")
        self.cb_off_backend = QComboBox()
        self.cb_off_backend.addItem("自動，優先使用 ntfs3", "auto")
        self.cb_off_backend.addItem("ntfs3，核心驅動", "ntfs3")
        self.cb_off_backend.addItem("FUSE，不需要提權", "disk")
        self.chk_off_ro = check("唯讀")
        self.chk_off_no2c = check("跳過 C:\\Windows 變更審核", tip="對應 --no-2c")
        lay.addLayout(row(label("掛載方式"), self.cb_off_backend, self.chk_off_ro, self.chk_off_no2c, gap=14))
        self.btn_off_up = button("離線掛載 C:\\", self._act_mount_offline)
        self.lbl_off_why = label("", "muted", 13)
        lay.addLayout(row(self.btn_off_up, self.lbl_off_why, gap=12))
        lay.addStretch(1)
        return area

    def _build_changes(self) -> QWidget:
        tab = QWidget()
        lay = QVBoxLayout(tab)
        lay.setContentsMargins(24, 16, 24, 16)
        lay.setSpacing(10)
        top = QHBoxLayout()
        top.addWidget(label("Linux 和 Windows 兩邊不一致的檔案，選一筆決定要留下哪一邊。", "muted", 13, wrap=True), 1)
        self.chk_show_all = check("顯示已處理紀錄", False)
        self.chk_show_all.toggled.connect(self._refresh_queue)
        top.addWidget(self.chk_show_all)
        self.btn_merge = button("自動合併文字檔", self._act_queue_merge, tip="兩邊改到不同行的文字檔會直接合併")
        top.addWidget(self.btn_merge)
        top.addWidget(button("", self._refresh_queue, "quiet", "重新整理變更", "refresh"))
        lay.addLayout(top)

        self.tbl_queue = QTableWidget(0, 6)
        self.tbl_queue.setHorizontalHeaderLabels(["編號", "類型", "動作", "狀態", "Windows 路徑", "原因"])
        self.tbl_queue.setSelectionBehavior(QTableWidget.SelectRows)
        self.tbl_queue.setSelectionMode(QTableWidget.SingleSelection)
        self.tbl_queue.setEditTriggers(QTableWidget.NoEditTriggers)
        self.tbl_queue.setShowGrid(False)
        self.tbl_queue.setWordWrap(False)
        self.tbl_queue.setTextElideMode(Qt.ElideMiddle)
        self.tbl_queue.verticalHeader().hide()
        self.tbl_queue.verticalHeader().setDefaultSectionSize(36)
        hh = self.tbl_queue.horizontalHeader()
        hh.setDefaultAlignment(Qt.AlignLeft | Qt.AlignVCenter)
        hh.setHighlightSections(False)
        for c in range(4):
            hh.setSectionResizeMode(c, QHeaderView.ResizeToContents)
        hh.setSectionResizeMode(4, QHeaderView.Stretch)
        hh.setSectionResizeMode(5, QHeaderView.Interactive)
        hh.resizeSection(5, 200)
        self.tbl_queue.itemSelectionChanged.connect(self._on_change_selected)

        self.txt_diff = QTextEdit()
        self.txt_diff.setReadOnly(True)
        self.txt_diff.setFont(theme.font(13, mono=True))
        self.txt_diff.setPlaceholderText("選一筆變更，這裡會顯示兩邊的差異。")
        self._diff_colors = DiffColors(self.txt_diff.document())

        self.btn_take_linux = button("", lambda: self._act_queue_take("linux"))
        self.btn_take_windows = button("", lambda: self._act_queue_take("windows"))
        self.btn_accept = button("檔案放開後套用", self._act_queue_accept, tip="Windows 程式正在使用這個檔案時，等它放開再套用 Linux 的變更")
        self.btn_undo = button("撤回決定", self._act_queue_undo)
        lower = QWidget()
        ll = QVBoxLayout(lower)
        ll.setContentsMargins(0, 10, 0, 0)
        ll.setSpacing(10)
        ll.addLayout(row(self.btn_take_linux, self.btn_take_windows, self.btn_accept, self.btn_undo))
        ll.addWidget(self.txt_diff, 1)
        split = QSplitter(Qt.Vertical)
        split.setChildrenCollapsible(False)
        split.addWidget(self.tbl_queue)
        split.addWidget(lower)
        split.setSizes([260, 240])

        none = QWidget()
        nl = QVBoxLayout(none)
        nl.setContentsMargins(0, 24, 0, 0)
        nl.addWidget(label("沒有需要處理的變更", px=15, bold=True))
        nl.addWidget(label("休眠時寫入 C:\\，或兩邊改到同一個檔案時，會列在這裡。", "muted", wrap=True))
        nl.addStretch(1)
        self.stack_changes = QStackedWidget()
        self.stack_changes.addWidget(none)
        self.stack_changes.addWidget(split)
        lay.addWidget(self.stack_changes, 1)
        self._update_change_buttons()
        return tab

    def _build_registry(self) -> QWidget:
        tab = QWidget()
        lay = QVBoxLayout(tab)
        lay.setContentsMargins(24, 16, 24, 16)
        lay.setSpacing(10)

        top = QHBoxLayout()
        top.setSpacing(8)
        self.ed_reg_key = QLineEdit(r"HKCU\Software")
        self.ed_reg_key.setFont(theme.font(13, mono=True))
        self.ed_reg_key.returnPressed.connect(self._act_reg_query)
        self.btn_reg_up = button("上一層", self._act_reg_up)
        self.btn_reg_go = button("查詢", self._act_reg_query, "primary")
        self.btn_reg_exp = button("匯出 .reg…", self._act_reg_export)
        top.addWidget(self.ed_reg_key, 1)
        top.addWidget(self.btn_reg_up)
        top.addWidget(self.btn_reg_go)
        top.addWidget(self.btn_reg_exp)
        lay.addLayout(top)

        quick = row(
            button("HKCU\\Software", lambda: self._jump_reg(r"HKCU\Software"), "quiet"),
            button("HKLM\\SOFTWARE", lambda: self._jump_reg(r"HKLM\SOFTWARE"), "quiet"),
            button("Windows 版本", lambda: self._jump_reg(r"HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion"), "quiet"),
            gap=6,
        )
        self.lbl_reg_mode = label("", "muted", 13)
        quick.addWidget(self.lbl_reg_mode)
        lay.addLayout(quick)

        split = QSplitter(Qt.Horizontal)
        split.setChildrenCollapsible(False)

        self.list_reg_subs = QListWidget()
        self.list_reg_subs.setFont(theme.font(13, mono=True))
        self.list_reg_subs.itemDoubleClicked.connect(self._act_reg_enter_sub)

        self.tbl_reg_vals = QTableWidget(0, 3)
        self.tbl_reg_vals.setHorizontalHeaderLabels(["名稱", "類型", "資料"])
        self.tbl_reg_vals.setSelectionBehavior(QTableWidget.SelectRows)
        self.tbl_reg_vals.setEditTriggers(QTableWidget.NoEditTriggers)
        self.tbl_reg_vals.setShowGrid(False)
        self.tbl_reg_vals.verticalHeader().hide()
        self.tbl_reg_vals.verticalHeader().setDefaultSectionSize(32)
        rhh = self.tbl_reg_vals.horizontalHeader()
        rhh.setDefaultAlignment(Qt.AlignLeft | Qt.AlignVCenter)
        rhh.setSectionResizeMode(0, QHeaderView.ResizeToContents)
        rhh.setSectionResizeMode(1, QHeaderView.ResizeToContents)
        rhh.setSectionResizeMode(2, QHeaderView.Stretch)

        split.addWidget(self.list_reg_subs)
        split.addWidget(self.tbl_reg_vals)
        split.setSizes([260, 620])
        lay.addWidget(split, 1)

        lay.addWidget(rule())
        self.lbl_reg_sync = label("", "muted", 13, wrap=True)
        self.btn_reg_to_wine = button("同步到 Wine", lambda: self._act_reg_sync("to_wine"))
        self.btn_reg_from_wine = button("從 Wine 收集變更", lambda: self._act_reg_sync("from_wine"))
        self.btn_reg_apply = button("套用到執行中 Windows", lambda: self._act_reg_sync("apply_pending"), "primary")
        lay.addWidget(self.lbl_reg_sync)
        lay.addLayout(row(self.btn_reg_to_wine, self.btn_reg_from_wine, self.btn_reg_apply))
        return tab

    def _build_system(self) -> QWidget:
        area, lay = self._page()
        self._section(lay, "記憶體", first=True)
        self.meter = MemoryMeter()
        self.lbl_mem = label("", "muted", 13, wrap=True, copy=True)
        lay.addWidget(self.meter)
        lay.addWidget(self.lbl_mem)

        self._section(lay, "規格")
        grid = QGridLayout()
        grid.setHorizontalSpacing(24)
        grid.setVerticalSpacing(7)
        grid.setColumnMinimumWidth(0, 96)
        grid.setColumnStretch(1, 1)
        self.spec: dict[str, ElidedLabel] = {}
        for i, key in enumerate(("虛擬機", "映像檔", "父層", "子層", "磁碟用量", "處理器", "IP 位址", "VSOCK", "共享記憶體", "彈性記憶體", "TPM")):
            v = ElidedLabel(mono=key == "映像檔")
            self.spec[key] = v
            grid.addWidget(label(key, "muted"), i, 0)
            grid.addWidget(v, i, 1)
        lay.addLayout(grid)

        self._section(lay, "Windows 端元件", "從乾淨的 win11-ltsc-base 建立時需要部署一次：共享記憶體 agent、TSF 輸入法和 Vulkan ICD。")
        lay.addLayout(row(button("部署元件", self._act_deploy_agents)))

        self._section(lay, "更換 Windows 基底", "把這個 Bottle 移到另一個 Windows 映像檔上。比對不會改動任何東西，結果會顯示在操作紀錄。")
        self.ed_new_base = QLineEdit(str(bk.BASE_IMG))
        self.ed_new_base.setFont(theme.font(13, mono=True))
        self.ed_new_base.setAccessibleName("新的基底映像檔")
        pick = QHBoxLayout()
        pick.setSpacing(8)
        pick.addWidget(self.ed_new_base, 1)
        pick.addWidget(button("瀏覽…", self._pick_base_file))
        lay.addLayout(pick)
        lay.addLayout(row(
            button("比對", lambda: self._act_swap(["start", "--to", self.ed_new_base.text().strip()])),
            button("查看狀態", lambda: self._act_swap(["status"])),
            button("取消換底", lambda: self._act_swap(["cancel"]), tip="套用之前放棄這次換底"),
            button("還原…", lambda: self._act_swap(["undo"])),
            button("完成換底…", lambda: self._act_swap(["finish"])),
        ))
        lay.addStretch(1)
        return area

    def _confirm(self, title: str, text: str, verb: str) -> bool:
        box = QMessageBox(self)
        box.setWindowTitle(title)
        box.setTextFormat(Qt.PlainText)
        box.setText(title)
        box.setStyleSheet("QLabel { min-width: 380px; } QLabel#qt_msgbox_label { font-size: 16px; font-weight: 600; }")
        box.setInformativeText(text)
        yes = box.addButton(verb, QMessageBox.AcceptRole)
        yes.setObjectName("danger")
        yes.style().unpolish(yes)  # it was styled before it had the name
        yes.style().polish(yes)
        no = box.addButton("取消", QMessageBox.RejectRole)
        box.setDefaultButton(no)
        box.setEscapeButton(no)
        box.exec_()
        return box.clickedButton() is yes

    # ---- Logging & background task runner ----
    def append_log(self, msg: str) -> None:
        ts = time.strftime("%H:%M:%S")
        self.txt_log.append(f"[{ts}] {msg}")
        self.lbl_last.set_full(msg)

    def _run_bg(
        self,
        title: str,
        fn: Callable[..., Any],
        *args: Any,
        on_done: Callable[[Any], None] | None = None,
        **kwargs: Any,
    ) -> None:
        self.busy_count += 1
        self.busy.show()
        self.append_log(f"{title}…")
        th = QThread()
        wk = TaskWorker(fn, *args, **kwargs)
        wk.moveToThread(th)
        th.started.connect(wk.run)
        wk.log_sig.connect(self.append_log)

        def _cleanup() -> None:
            self.busy_count = max(0, self.busy_count - 1)
            self.busy.setVisible(self.busy_count > 0)
            th.quit()
            th.wait()
            self.active_threads = [(t, w) for (t, w) in self.active_threads if t is not th]
            self._refresh_all()

        def _ok(res: Any) -> None:
            self.append_log(f"{title}：完成")
            if on_done:
                on_done(res)
            _cleanup()

        def _err(err: str) -> None:
            first_line = err.splitlines()[0]
            self.append_log(f"{title}：失敗，{first_line}")
            QMessageBox.warning(self, f"{title} 失敗", first_line)
            _cleanup()

        wk.done_sig.connect(_ok)
        wk.err_sig.connect(_err)
        self.active_threads.append((th, wk))
        th.start()

    # ---- Refresh UI state ----
    def _auto_refresh(self) -> None:
        if self.busy_count == 0:
            self._refresh_all(quiet=True)

    def _refresh_all(self, quiet: bool = False) -> None:
        prev = self.selected_name
        try:
            blist = bk.list_bottles()
            daemons = bk.get_host_daemons_status()
        except Exception as e:
            if not quiet:
                self.append_log(f"重新整理錯誤: {e}")
            return

        self.bottles = {b.name: b for b in blist}
        self._fill_layers(blist)

        chosen = self.bottles.get(prev or "") or (blist[0] if blist else None)
        if chosen:
            self._select_row(chosen.name)
            self._update_detail(chosen)
            self._refresh_queue()
        else:
            self._show_no_bottles()
        self._update_host(daemons)

    def _fill_layers(self, blist: list[bk.BottleInfo]) -> None:
        rows = layer_rows(blist)
        sig = [(r if isinstance(r, str) else r.name, g) for r, g in rows]
        lw = self.list_bottles
        lw.blockSignals(True)
        if sig != self._layer_sig:  # rebuild only when the tree itself changed: keeps scroll and focus
            lw.clear()
            for r, guides in rows:
                it = QListWidgetItem(r if isinstance(r, str) else r.name)
                it.setData(GUIDES, guides)
                if isinstance(r, str):
                    it.setFlags(Qt.NoItemFlags)
                    it.setToolTip(f"基底映像檔 {r}")
                else:
                    it.setData(Qt.UserRole, r.name)
                lw.addItem(it)
            self._layer_sig = sig
        for i, (r, guides) in enumerate(rows):
            if isinstance(r, str):
                continue
            it = lw.item(i)
            it.setData(INFO, r)
            it.setData(Qt.UserRole + 3, i + 1 < len(rows) and len(rows[i + 1][1]) > len(guides))
            tip = [f"{r.name}，{STATE_ZH.get(r.state, r.state)}"]
            if r.protected:
                tip.append("受保護，不能重置或刪除")
            if r.mountpoint:
                tip.append(f"已掛載於 {r.mountpoint}")
            if r.queue_conflicts or r.queue_pending:
                tip.append(f"{r.queue_conflicts} 筆待決定，{r.queue_pending} 筆在佇列中")
            it.setToolTip("\n".join(tip))
            it.setData(Qt.AccessibleTextRole, tip[0])
        lw.blockSignals(False)
        lw.viewport().update()

    def _select_row(self, name: str) -> None:
        lw = self.list_bottles
        lw.blockSignals(True)
        for i in range(lw.count()):
            if lw.item(i).data(Qt.UserRole) == name and lw.currentRow() != i:
                lw.setCurrentRow(i)
        lw.blockSignals(False)

    def _show_no_bottles(self) -> None:
        self.selected_name = None
        self.lbl_title.setText("還沒有 Bottle")
        self.lbl_state.setText("按左上角的「新建」，建立第一個 Windows。")
        self.tabs.hide()
        for w in (self.btn_start, self.btn_spice, self.btn_hibernate, self.btn_shutdown, self.btn_more):
            w.hide()

    def _update_host(self, d: dict[str, Any]) -> None:
        on = d["vk_host_running"]
        gpu = {"nvidia": "NVIDIA", "intel": "Intel"}.get(d["vk_gpu"], d["vk_gpu"])
        self.lbl_vk.setText(f"Vulkan GPU：使用 {gpu}" if on else "Vulkan GPU：未啟動")
        self.btn_vk.setText("切換" if on else "啟動")
        ntfs_ok = bool(d["ntfs3_installed"]) and not bool(d["helper_outdated"])
        if ntfs_ok:
            self._set_label_kind(self.lbl_ntfs, "ok")
            self.lbl_ntfs.setText("離線掛載：ntfs3 已就緒（最新版）")
            self.btn_install_helper.hide()
        elif d["ntfs3_installed"]:
            self._set_label_kind(self.lbl_ntfs, "warn")
            self.lbl_ntfs.setText("離線掛載：ntfs3 可用（helper 有新版）")
            self.btn_install_helper.setText("更新掛載 helper")
            self.btn_install_helper.show()
        else:
            self._set_label_kind(self.lbl_ntfs, "warn")
            self.lbl_ntfs.setText("離線掛載：未安裝 ntfs3（改用 FUSE）")
            self.btn_install_helper.setText("安裝 ntfs3 掛載 helper")
            self.btn_install_helper.show()
        self.lbl_counts.setText(f"程式視窗 {len(d['rail_pids'])} 個，檔案服務 {len(d['fs_host_pids'])} 個")

    @staticmethod
    def _set_label_kind(w: QLabel, kind: str) -> None:
        if w.objectName() != kind:
            w.setObjectName(kind)
            w.style().unpolish(w)
            w.style().polish(w)

    def _on_bottle_selected(self, cur: QListWidgetItem | None, _prev: QListWidgetItem | None) -> None:
        if not cur:
            return
        name = cur.data(Qt.UserRole)
        b = self.bottles.get(name)
        if b:
            self.selected_name = name
            self._update_detail(b)
            self._refresh_queue()

    def _current_bottle(self) -> bk.BottleInfo | None:
        if not self.selected_name:
            return None
        return self.bottles.get(self.selected_name)

    def _update_detail(self, b: bk.BottleInfo) -> None:
        self.selected_name = b.name
        self.tabs.show()
        is_run = b.state == "running"
        is_hib = b.state == "hibernated"
        is_off = b.state == "shut off"

        # Heading: state in words, and why it cannot be started if it cannot
        self.lbl_title.setText(b.name)
        words = STATE_ZH.get(b.state, b.state)
        if b.runner == "wine":
            words = f"Wine 模式（{'執行中' if b.wine_active else '就緒'}）"
        elif is_run and b.ip:
            words += f"，{b.ip}"
        elif b.state == "no-vm":
            words += "，沒有對應的虛擬機"
        if b.children:
            words += f"。{'、'.join(b.children)} 建立在它上面，所以不能開機"
        self.lbl_state.setText(words)

        self.btn_start.setText("喚醒" if is_hib else "開機")
        self.btn_start.setVisible(not is_run)
        self.btn_start.setEnabled((is_off or is_hib) and not b.children)
        for w in (self.btn_spice, self.btn_hibernate, self.btn_shutdown):
            w.setVisible(is_run)
        self.btn_more.show()
        self.btn_force_off.setText("丟棄休眠並斷電…" if is_hib else "強制斷電…")
        self.btn_force_off.setEnabled(is_run or is_hib)
        self.btn_reset.setText(f"重置到 {b.backing_name}…" if b.backing_name else "重置…")
        self.btn_reset.setEnabled((not b.protected) and is_off and (not b.children))
        self.btn_delete.setEnabled((not b.protected) and (not b.children))

        # Runner switcher + Programs
        is_wine = b.runner == "wine"
        if is_wine:
            self.lbl_runner.setText("執行引擎：Wine（0-轉換核心 ntfs3）")
            self.lbl_runner_sub.setText(
                f"直連 {b.mountpoint or 'ntfs3'}，不需啟動虛擬機即可原生執行 Windows 程式，並自動雙向同步登錄檔。"
            )
            self.btn_switch_runner.setText("切換回 RealNT (KVM)")
            self.btn_switch_runner.setEnabled(True)
        else:
            self.lbl_runner.setText("執行引擎：RealNT（KVM + 共享記憶體 RAIL）")
            self.lbl_runner_sub.setText(
                "完整 Windows 11 核心與相容性。關機時可一鍵無縫切換為 Wine (ntfs3) 模式。"
            )
            self.btn_switch_runner.setText("切換為 Wine (ntfs3)")
            self.btn_switch_runner.setEnabled(is_off and not b.children)
        self.btn_stop_wine.setVisible(b.wine_active)

        can_launch = is_run or (is_wine and is_off)
        self.lbl_apps_hint.setVisible(not can_launch)
        self.lbl_apps_hint.setText("喚醒後才能啟動程式。" if is_hib else "開機後（或切換為 Wine 模式）才能啟動程式。")
        for w in self.app_widgets:
            w.setEnabled(can_launch)

        # Registry sync bar
        if b.reg_pending:
            self.lbl_reg_sync.setText(f"有 {b.reg_pending_count} 個來自 Wine 模式的登錄檔變更待套用到 RealNT（下次開機自動重播，或立即套用）。")
        else:
            self.lbl_reg_sync.setText("RealNT ↔ Wine 登錄檔同步：目前沒有待套用項目。離線時可直接免開機瀏覽 NTFS Hive。")
        self.btn_reg_to_wine.setEnabled(is_off)
        self.btn_reg_from_wine.setEnabled(bool(b.wineprefix and os.path.isdir(b.wineprefix)))
        self.btn_reg_apply.setEnabled(is_run and b.reg_pending)
        self.tabs.setTabText(3, f"登錄檔 ({b.reg_pending_count})" if b.reg_pending else "登錄檔")

        # Low-latency IVSHMEM audio status
        self._update_audio_panel(b, is_run)
        self.btn_browser_wizard.setEnabled(is_run)
        self.btn_browser_test.setEnabled(is_run)

        # Files
        if b.mountpoint:
            self.lbl_mnt.setText("C:\\ 已掛載")
            self.lbl_mnt_path.set_full(b.mountpoint)
            kind = MOUNT_ZH.get(b.mount_kind, b.mount_kind)
            self.lbl_mnt_more.setText(f"{kind}\n{b.live_fs_status}" if b.live_fs_status else kind)
        else:
            self.lbl_mnt.setText("C:\\ 尚未掛載")
            self.lbl_mnt_path.set_full(str(bk._mount_dir_for(b.name)))
            self.lbl_mnt_more.setText("掛載後會出現在這個資料夾")
        self.btn_open_dolphin.setVisible(bool(b.mountpoint))
        self.btn_unmount.setVisible(bool(b.mountpoint))
        self.btn_unmount.setEnabled(b.mount_kind in ("live", "ntfs3", "disk"))
        self.btn_live_up.setText("重新掛載" if b.mount_kind == "live" else "掛載 C:\\")
        self.btn_live_up.setEnabled(is_run)
        self.lbl_live_why.setText("" if is_run else "需要先開機")
        self.btn_off_up.setEnabled(is_off and not b.mountpoint)
        self.lbl_off_why.setText("" if is_off and not b.mountpoint else ("已經掛載" if is_off else "需要先關機"))

        # System
        if is_run:
            ms = bk.get_vm_memstats(b.vm_name)
            act = ms.get("actual", 0) // 1024
            rss = ms.get("rss", 0) // 1024
            us = ms.get("usable", ms.get("unused", 0)) // 1024
            self.meter.set_values(act - us, act, b.max_ram_mb)
            bal = "自動調整中" if b.balloon_running else "沒有自動調整"
            self.lbl_mem.setText(f"已分配 {act} MB，其中 {us} MB 可用，上限 {b.max_ram_mb} MB。這台電腦實際佔用 {rss} MB，{bal}。")
        else:
            self.meter.set_values(0, 0, b.max_ram_mb)
            self.lbl_mem.setText(f"沒有佔用記憶體。開機時分配 {b.cur_ram_mb} MB，上限 {b.max_ram_mb} MB。" if b.max_ram_mb else "沒有佔用記憶體。")
        shm = "未啟用"
        if b.shmem_mb:
            if not os.path.exists(b.shmem_path):
                shm_st = "（開機後建立）"
            elif os.access(b.shmem_path, os.R_OK | os.W_OK):
                shm_st = "（零拷貝就緒）"
            else:
                shm_st = "（權限不足，請點左下角「更新掛載 helper」）"
            shm = f"{b.shmem_mb} MB，{b.shmem_path}{shm_st}"
        for key, val in {
            "虛擬機": b.vm_name + ("（受保護）" if b.protected else ""),
            "映像檔": b.image,
            "父層": b.backing_name or "無",
            "子層": "、".join(b.children) or "無",
            "磁碟用量": f"{bk._human_size(b.actual_size)}，虛擬大小 {bk._human_size(b.virtual_size)}",
            "處理器": f"{b.vcpus} vCPU" if b.vcpus else "無",
            "IP 位址": b.ip or "無",
            "VSOCK": f"CID {b.vsock_cid}" if b.vsock_cid else ("自動分配" if b.has_vsock else "未啟用"),
            "共享記憶體": shm,
            "彈性記憶體": "已啟用" if b.has_balloon else "未啟用",
            "TPM": "2.0" if b.has_tpm else "未啟用",
        }.items():
            self.spec[key].set_full(val)

    # ---- Actions ----
    def _act_create(self) -> None:
        dlg = CreateBottleDialog(self)
        if dlg.exec_() != QDialog.Accepted:
            return
        vals = dlg.values()
        if not vals["name"]:
            QMessageBox.warning(self, "名稱為空", "請輸入 Bottle 名稱")
            return
        self._run_bg(
            f"建立 Bottle '{vals['name']}'",
            bk.create_bottle,
            on_done=lambda b: setattr(self, "selected_name", b.name),
            **vals,
        )

    def _act_reset(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        if not self._confirm(
            f"重置 {b.name}？", f"{b.name} 裡的所有變更都會清除，回到父層 {b.backing_name} 的狀態。無法復原。", "重置"
        ):
            return
        self._run_bg(f"重置 Bottle '{b.name}'", bk.reset_bottle, b.name)

    def _act_delete(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        if not self._confirm(
            f"刪除 {b.name}？", f"虛擬機 {b.vm_name} 和映像檔都會永久刪除：\n{b.image}", "刪除"
        ):
            return
        self._run_bg(f"刪除 Bottle '{b.name}'", bk.delete_bottle, b.name)

    def _act_start(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(
            f"{'喚醒' if b.managed_save else '開機'} {b.vm_name}",
            bk.start_bottle,
            b.name,
            gpu=self.cb_gpu.currentData(),
            access_mode=self.cb_access.currentData(),
            auto_mount_live=self.chk_auto_live.isChecked(),
        )

    def _act_hibernate(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(f"休眠 {b.vm_name}", bk.hibernate_bottle, b.name)

    def _act_shutdown(self, force: bool = False) -> None:
        b = self._current_bottle()
        if not b:
            return
        if force:
            if not self._confirm(
                f"強制斷電 {b.name}？", "還沒存檔的資料會遺失。如果正在休眠，休眠狀態也會丟棄。", "強制斷電"
            ):
                return
        self._run_bg(f"{'強制斷電' if force else '正常關機'} {b.vm_name}", bk.shutdown_bottle, b.name, force=force)

    def _act_spice(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        try:
            bk.open_spice_viewer(b.name, log=self.append_log)
        except Exception as e:
            QMessageBox.warning(self, "開啟 SPICE 失敗", str(e))

    def _act_restart_vk(self) -> None:
        gpu = self.cb_gpu.currentData()
        self._run_bg(f"啟動 Host Vulkan GPU ({gpu})", bk.ensure_vk_host, gpu=gpu)

    def _act_install_helper(self) -> None:
        self._run_bg("安裝 / 更新 ntfs3 掛載 helper", bk.install_mount_helper)

    def _update_audio_panel(self, b: bk.BottleInfo, is_run: bool) -> None:
        ast = bk.get_audio_status(b)
        if not self.cb_audio_backend.hasFocus():
            idx = self.cb_audio_backend.findData(ast.get("pref_backend", "auto"))
            if idx >= 0:
                self.cb_audio_backend.setCurrentIndex(idx)
        if not self.cb_audio_mic.hasFocus():
            idx = self.cb_audio_mic.findData(ast.get("pref_mic_mode", "auto"))
            if idx >= 0:
                self.cb_audio_mic.setCurrentIndex(idx)
        host_on = bool(ast.get("host_alive"))
        agent_on = bool(ast.get("agent_alive"))
        if host_on:
            be = str(ast.get("backend", "")).upper()
            wrate = ast.get("win_rate", 0)
            hrate = ast.get("host_rate", 0)
            lat = ast.get("est_play_latency_ms", 0.0)
            xr = int(ast.get("underruns", 0)) + int(ast.get("overruns", 0))
            vc = "（已偵測虛擬線）" if ast.get("win_vcable_found") else "（無虛擬線，可走 RDP AUDIN）"
            ag_s = f"{wrate}→{hrate} Hz · 預估 {lat:.1f} ms · xrun {xr}" if agent_on else "等待 Windows 端 agent（請點「系統 → 部署元件」）"
            self.lbl_audio_status.setText(f"音訊同步：執行中 [{be}] — {ag_s} {vc}")
            self._set_label_kind(self.lbl_audio_status, "ok" if agent_on else "warn")
        elif is_run:
            self.lbl_audio_status.setText("音訊同步：未啟動（點「啟動 / 套用音訊」立即啟用 IVSHMEM 低延遲音訊）")
            self._set_label_kind(self.lbl_audio_status, "muted")
        else:
            self.lbl_audio_status.setText("Wine 模式直接使用 Linux 音訊；RealNT 開機後自動啟用 IVSHMEM 音訊。")
            self._set_label_kind(self.lbl_audio_status, "muted")
        self.btn_audio_apply.setEnabled(is_run and bool(b.shmem_path))
        self.btn_audio_stop.setVisible(host_on)

    def _act_audio_apply(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        be = self.cb_audio_backend.currentData()
        mm = self.cb_audio_mic.currentData()
        self._run_bg(
            f"啟動/套用音訊 ({be}, mic={mm})",
            bk.ensure_audio_host,
            b.name,
            backend=be,
            mic_mode=mm,
            restart=True,
        )

    def _act_audio_stop(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(f"停止音訊同步 ({b.name})", bk.stop_audio_host, b.name)

    def _act_browser_wizard(self) -> None:
        b = self._current_bottle()
        if not b or b.state != "running":
            return
        old = getattr(self, "_browser_wizard", None)
        if old is not None:
            try:
                old.close()
            except Exception:
                pass
        dlg = BrowserDefaultWizardDialog(
            b.name,
            gpu=self.cb_gpu.currentData() or "nvidia",
            use_shm=self.chk_rail_shm.isChecked(),
            use_vsock_video=self.chk_rail_vsock.isChecked(),
            cursor_park=self.cb_cursor_park.currentData() or "monitor",
            anchor_screen=self.screen(),
        )
        self._browser_wizard = dlg
        dlg.show()
        dlg.raise_()
        dlg.activateWindow()

    def _act_browser_test(self) -> None:
        b = self._current_bottle()
        if not b or b.state != "running":
            return
        self._run_bg(
            "測試 Windows -> Linux 瀏覽器轉送",
            bk.test_browser_handoff,
            b.name,
            gpu=self.cb_gpu.currentData() or "nvidia",
            use_shm=self.chk_rail_shm.isChecked(),
            use_vsock_video=self.chk_rail_vsock.isChecked(),
            cursor_park=self.cb_cursor_park.currentData() or "monitor",
        )

    def _act_switch_runner(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        target = "realnt" if b.runner == "wine" else "wine"
        label_t = "Wine (0-轉換 ntfs3)" if target == "wine" else "RealNT (KVM)"
        self._run_bg(f"切換 {b.name} 引擎 -> {label_t}", bk.switch_runner, b.name, target)

    def _act_stop_wine(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(f"結束 {b.name} 的 Wine 行程", bk.stop_wine, b.name)

    def _act_launch_rail(self, app_exe: str, app_args: str) -> None:
        b = self._current_bottle()
        if not b:
            return
        if not app_exe:
            QMessageBox.warning(self, "缺少程式路徑", "請輸入 Windows .exe 路徑")
            return
        mode_tag = "Wine" if b.runner == "wine" else "無縫啟動"
        self._run_bg(
            f"{mode_tag} {os.path.basename(app_exe)}",
            bk.launch_bottle_app,
            b.name,
            app_exe=app_exe,
            app_args=app_args,
            gpu=self.cb_gpu.currentData(),
            use_shm=self.chk_rail_shm.isChecked(),
            use_vsock_video=self.chk_rail_vsock.isChecked(),
            cursor_park=self.cb_cursor_park.currentData() or "monitor",
        )

    # ---- Registry Inspector Actions ----
    def _jump_reg(self, key_path: str) -> None:
        self.ed_reg_key.setText(key_path)
        self._act_reg_query()

    def _act_reg_up(self) -> None:
        cur = self.ed_reg_key.text().strip().rstrip("\\")
        if "\\" in cur:
            self.ed_reg_key.setText(cur.rsplit("\\", 1)[0])
            self._act_reg_query()

    def _act_reg_enter_sub(self, item: QListWidgetItem) -> None:
        sub = item.text().strip()
        if not sub:
            return
        cur = self.ed_reg_key.text().strip().rstrip("\\")
        self.ed_reg_key.setText(f"{cur}\\{sub}")
        self._act_reg_query()

    def _act_reg_query(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        key = self.ed_reg_key.text().strip()
        if not key:
            return

        def _done(res: dict[str, Any]) -> None:
            mode = "線上 QGA" if res.get("mode") == "online" else "離線 Hive (regf)"
            self.lbl_reg_mode.setText(f"來源：{mode} — {len(res.get('subkeys', []))} 子機碼，{len(res.get('values', []))} 值")
            self.list_reg_subs.clear()
            for sk in res.get("subkeys", []):
                self.list_reg_subs.addItem(sk)
            vals = res.get("values", [])
            self.tbl_reg_vals.setRowCount(len(vals))
            for r_i, v in enumerate(vals):
                nm = "(Default)" if v.get("name", "") == "" else str(v.get("name"))
                tp = str(v.get("type", ""))
                dv = v.get("value", "")
                if isinstance(dv, list):
                    dv = ", ".join(str(x) for x in dv)
                for c_i, txt in enumerate((nm, tp, str(dv))):
                    it = QTableWidgetItem(txt)
                    it.setToolTip(txt)
                    self.tbl_reg_vals.setItem(r_i, c_i, it)

        self._run_bg(f"查詢登錄檔 {key}", lambda log=None: bk.reg_query(b, key), on_done=_done)

    def _act_reg_export(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        key = self.ed_reg_key.text().strip()
        out_p, _ = QFileDialog.getSaveFileName(self, "匯出 Windows 登錄檔 (.reg)", f"{b.name}.reg", "Registry (*.reg)")
        if not out_p:
            return
        self._run_bg(f"匯出 {key}", bk.reg_export, b, key, out_p)

    def _act_reg_sync(self, action: str) -> None:
        b = self._current_bottle()
        if not b:
            return
        titles = {
            "to_wine": "同步登錄檔 RealNT → Wine",
            "from_wine": "收集 Wine 登錄檔變更",
            "apply_pending": "套用 Wine 登錄檔變更到 Windows",
        }
        self._run_bg(titles.get(action, action), bk.reg_sync, b, action)

    def _act_deploy_agents(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(f"部署 SHM/TSF + Vulkan ICD 到 {b.vm_name}", bk.deploy_shm_and_gpu_agents, b.name)

    def _act_mount_live(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(
            f"掛載 Live C:\\ ({b.name})",
            bk.mount_live,
            b.name,
            access_mode=self.cb_access.currentData(),
        )

    def _act_unmount_live(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(f"卸載 Live C:\\ ({b.name})", bk.unmount_live, b.name)

    def _act_mount_offline(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(
            f"離線掛載 ({b.name})",
            bk.mount_offline,
            b.name,
            backend=self.cb_off_backend.currentData(),
            readonly=self.chk_off_ro.isChecked(),
            no_2c=self.chk_off_no2c.isChecked(),
        )

    def _act_unmount_offline(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(f"卸載離線掛載 ({b.name})", bk.unmount_offline, b.name)

    def _act_unmount(self) -> None:
        b = self._current_bottle()
        if b and b.mount_kind == "live":
            self._act_unmount_live()
        elif b:
            self._act_unmount_offline()

    def _act_open_dolphin(self) -> None:
        b = self._current_bottle()
        if not b or not b.mountpoint:
            return
        subprocess.Popen(["xdg-open", b.mountpoint], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    # ---- Queue / 3D Branch / 2c Review ----
    def _refresh_queue(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        args = ["status", "--all"] if self.chk_show_all.isChecked() else ["status"]
        j = bk.queue_cmd(b.image, args)
        keep = self._selected_conflict_id()

        rows: list[tuple[str, str, str, str, str, str]] = []
        for c in j.get("conflicts", []):
            cid = str(c.get("n", ""))
            reason = str(c.get("reason", ""))
            kind = "分岔" if reason == "branch" else ("系統檔審核" if reason == "acl_review" else "衝突")
            path = str(c.get("path", ""))
            if c.get("to"):
                path += f" → {c['to']}"
            rows.append((cid, kind, str(c.get("action", "")), str(c.get("state", "")), path, str(c.get("why", ""))))

        for q in j.get("queued", []):
            rows.append(("", "休眠佇列", str(q.get("action", "")), "waiting", str(q.get("path", "")), str(q.get("why", ""))))

        for w in j.get("acl_warnings", []):
            rows.append(("", "權限警告", "", "info", str(w.get("path", "")), str(w.get("why", ""))))

        # Refilled every few seconds: the row being looked at stays selected
        same = self._diff_of is not None and self._diff_of[0] == b.image
        self.tbl_queue.blockSignals(True)
        scroll = self.tbl_queue.verticalScrollBar().value()
        self.tbl_queue.clearSelection()
        self.tbl_queue.setCurrentCell(-1, -1)
        self.tbl_queue.setRowCount(len(rows))
        for r_idx, r in enumerate(rows):
            shown = (r[0], r[1], ACTION_ZH.get(r[2], r[2]), QSTATE_ZH.get(r[3], r[3]), r[4], r[5])
            for c_idx, val in enumerate(shown):
                it = QTableWidgetItem(val)
                it.setToolTip(val)
                if c_idx == 3 and r[3] in ("undecided", "interrupted"):
                    it.setForeground(QColor(theme.C["warn"]))
                self.tbl_queue.setItem(r_idx, c_idx, it)
            if same and keep is not None and r[0] == str(keep):
                self.tbl_queue.selectRow(r_idx)
        self.tbl_queue.verticalScrollBar().setValue(scroll)
        self.tbl_queue.blockSignals(False)
        if self._selected_conflict_id() is None:
            self._diff_of = None
            self.txt_diff.clear()
        self.stack_changes.setCurrentIndex(1 if rows else 0)
        self.btn_merge.setEnabled(bool(rows))
        self.tabs.setTabText(2, f"變更 ({len(rows)})" if rows else "變更")
        self._update_change_buttons()

    def _selected_conflict_id(self) -> int | None:
        row = self.tbl_queue.currentRow()
        if row < 0:
            return None
        it = self.tbl_queue.item(row, 0)
        if not it or not it.text().isdigit():
            return None
        return int(it.text())

    def _update_change_buttons(self) -> None:
        cid = self._selected_conflict_id()
        row_i = self.tbl_queue.currentRow()
        kind = self.tbl_queue.item(row_i, 1).text() if cid is not None else ""
        st_txt = self.tbl_queue.item(row_i, 3).text() if cid is not None else ""
        branch = kind == "分岔"
        is_waiting = st_txt == "等待中"
        is_settled = st_txt == "已決定"
        self.btn_take_linux.setText("套用分岔" if branch else "保留 Linux 版本")
        self.btn_take_windows.setText("丟棄分岔" if branch else "保留 Windows 版本")
        self.btn_undo.setText("取消等待" if is_waiting else "撤回決定")
        self.btn_take_linux.setEnabled(cid is not None and not is_settled)
        self.btn_take_windows.setEnabled(cid is not None and not is_settled)
        self.btn_accept.setEnabled(cid is not None and not is_settled and not is_waiting)
        self.btn_undo.setEnabled(cid is not None and (is_waiting or is_settled))

    def _on_change_selected(self) -> None:
        self._update_change_buttons()
        self._act_queue_diff()

    def _act_queue_diff(self) -> None:
        b = self._current_bottle()
        cid = self._selected_conflict_id()
        if not b or cid is None:
            self._diff_of = None
            self.txt_diff.clear()
            return
        self._diff_of = (b.image, cid)
        try:
            text = bk.queue_diff(b.image, cid)
        except Exception as e:
            text = f"無法讀取差異：{e}"
        self.txt_diff.setPlainText(text or "沒有文字差異，可能是二進位檔或資料夾操作。")

    def _act_queue_take(self, side: str) -> None:
        b = self._current_bottle()
        cid = self._selected_conflict_id()
        if not b or cid is None:
            QMessageBox.information(self, "提示", "請先在表格選擇一筆有 ID 的衝突/分岔項目")
            return
        self._run_bg(
            f"lsw queue take {cid} {side}",
            lambda log=None: self._checked_queue(b.image, ["take", str(cid), side], log),
            on_done=lambda _: self._refresh_queue(),
        )

    def _act_queue_accept(self) -> None:
        b = self._current_bottle()
        cid = self._selected_conflict_id()
        if not b or cid is None:
            return
        self._run_bg(
            f"lsw queue accept {cid}",
            lambda log=None: self._checked_queue(b.image, ["accept", str(cid)], log),
            on_done=lambda _: self._refresh_queue(),
        )

    def _act_queue_merge(self) -> None:
        b = self._current_bottle()
        if not b:
            return
        self._run_bg(
            "lsw queue merge",
            lambda log=None: self._checked_queue(b.image, ["merge"], log),
            on_done=lambda _: self._refresh_queue(),
        )

    def _act_queue_undo(self) -> None:
        b = self._current_bottle()
        cid = self._selected_conflict_id()
        if not b or cid is None:
            return
        self._run_bg(
            f"lsw queue undo {cid}",
            lambda log=None: self._checked_queue(b.image, ["undo", str(cid)], log),
            on_done=lambda _: self._refresh_queue(),
        )

    @staticmethod
    def _checked_queue(image: str, args: list[str], log: Callable[[str], None] | None = None) -> dict[str, Any]:
        j = bk.queue_cmd(image, args)
        if not j.get("ok"):
            raise bk.BackendError(j.get("error") or j.get("raw") or json.dumps(j, ensure_ascii=False))
        if log:
            log(json.dumps(j, ensure_ascii=False))
        return j

    # ---- Swap ----
    def _pick_base_file(self) -> None:
        p, _ = QFileDialog.getOpenFileName(self, "選擇新的 Windows Base qcow2", str(bk.VMS_BASE_DIR), "QCOW2 (*.qcow2)")
        if p:
            self.ed_new_base.setText(p)

    def _act_swap(self, subargs: list[str]) -> None:
        b = self._current_bottle()
        if not b:
            return

        if subargs[0] == "undo" and not self._confirm(
            f"還原 {b.name} 的換底？", "會回到換底之前的狀態，換底之後在磁碟上做的變更都會遺失。", "還原"
        ):
            return
        if subargs[0] == "finish" and not self._confirm(
            f"完成 {b.name} 的換底？", "會保留目前的結果，並刪除還原所需的資料。之後不能再還原。", "完成換底"
        ):
            return
        self.btn_log.setChecked(True)  # the answer is printed there

        def _do(log: Callable[[str], None] | None = None) -> dict[str, Any]:
            j = bk.swap_cmd(b.image, subargs)
            if log:
                log(json.dumps(j, ensure_ascii=False, indent=2))
            if not j.get("ok") and j.get("_rc") not in (0, 3):
                raise bk.BackendError(j.get("error") or j.get("raw") or "lsw swap 失敗")
            return j

        self._run_bg(f"lsw swap {' '.join(subargs)}", _do)


def main() -> int:
    QApplication.setAttribute(Qt.AA_UseHighDpiPixmaps)
    app = QApplication(sys.argv)
    app.setApplicationName("NT-Seamless Scaffold UI")
    theme.apply(app)
    win = MainWindow()
    win.show()
    return app.exec_()


if __name__ == "__main__":
    sys.exit(main())
