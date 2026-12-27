"""Look of the control center: colours, fonts, icons and stylesheet. No behaviour here."""
from __future__ import annotations

import os

from PyQt5.QtCore import QPoint, QPointF, QRect, QRectF, QSize, Qt, QTemporaryDir
from PyQt5.QtGui import QColor, QFont, QIcon, QIconEngine, QImageReader, QPainter, QPainterPath, QPalette, QPen, QPixmap
from PyQt5.QtWidgets import QApplication

# Bottle glass: green-grey surfaces; the clear glass green marks what is running or selected.
DARK = {
    "ground": "#1b2423", "side": "#151d1c", "raised": "#25302e", "field": "#121918",
    "line": "#35433f", "edge": "#51635d", "text": "#e6ede9", "muted": "#9aaba4", "faint": "#6c7d76",
    "accent": "#7fd1b0", "accent_hi": "#9be0c3", "on_accent": "#0d2019", "select": "#2a3f39",
    "sleep": "#a9b8ee", "warn": "#e5b964", "danger": "#f0958a", "danger_bg": "#472b28",
}
LIGHT = {
    "ground": "#f7f9f8", "side": "#e9efec", "raised": "#e6edea", "field": "#ffffff",
    "line": "#cfd9d4", "edge": "#9cada6", "text": "#1a2622", "muted": "#55675f", "faint": "#83938c",
    "accent": "#1c7555", "accent_hi": "#155f45", "on_accent": "#ffffff", "select": "#cfe3da",
    "sleep": "#4a5bb0", "warn": "#8a5a00", "danger": "#b13a2c", "danger_bg": "#f7dfdb",
}
C = dict(DARK)

SANS = ["IBM Plex Sans", "Noto Sans CJK TC", "Noto Sans", "sans-serif"]
MONO = ["IBM Plex Mono", "Noto Sans Mono CJK TC", "Noto Sans Mono", "monospace"]
_assets: QTemporaryDir | None = None


def font(px: int = 14, weight: int = QFont.Normal, mono: bool = False) -> QFont:
    f = QFont()
    f.setFamilies(MONO if mono else SANS)
    f.setPixelSize(px)
    f.setWeight(weight)
    return f


# ---- Icons: strokes on a 16 x 16 grid; "M" starts a line, "Z" closes it, "O" is x y r ----
_ICONS = {
    "refresh": "A 8 8 5.2 50 290 M 11.6 1.6 L 11.6 4.4 L 8.8 4.4",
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
    "globe": "O 8 8 6 M 2 8 L 14 8 M 8 2 L 5.5 5 L 5.5 11 L 8 14 M 8 2 L 10.5 5 L 10.5 11 L 8 14",
}


def _icon_path(name: str) -> QPainterPath:
    path, t = QPainterPath(), _ICONS[name].split()
    while t:
        op = t.pop(0)
        if op == "Z":
            path.closeSubpath()
            continue
        n = {"M": 2, "L": 2, "O": 3, "A": 5}[op]
        v, t = [float(x) for x in t[:n]], t[n:]
        if op == "M":
            path.moveTo(*v)
        elif op == "L":
            path.lineTo(*v)
        elif op == "O":
            path.addEllipse(QPointF(v[0], v[1]), v[2], v[2])
        else:
            r = QRectF(v[0] - v[2], v[1] - v[2], 2 * v[2], 2 * v[2])
            path.arcMoveTo(r, v[3])
            path.arcTo(r, v[3], v[4])
    return path


def _stroke(p: QPainter, name: str, color: str, size: float) -> None:
    p.setRenderHint(QPainter.Antialiasing)
    p.scale(size / 16, size / 16)
    p.setPen(QPen(QColor(color), 1.4, Qt.SolidLine, Qt.RoundCap, Qt.RoundJoin))
    p.setBrush(Qt.NoBrush)
    p.drawPath(_icon_path(name))


def pixmap(name: str, color: str, size: int = 16, ratio: float | None = None) -> QPixmap:
    ratio = ratio or QApplication.instance().devicePixelRatio()
    pm = QPixmap(round(size * ratio), round(size * ratio))
    pm.fill(Qt.transparent)
    p = QPainter(pm)
    _stroke(p, name, color, size * ratio)
    p.end()
    pm.setDevicePixelRatio(ratio)
    return pm


class _StrokeEngine(QIconEngine):
    """Draws the strokes at the size asked for, so they stay sharp at fractional scaling."""

    def __init__(self, name: str, color: str):
        super().__init__()
        self.name, self.color = name, color

    def clone(self) -> QIconEngine:
        return _StrokeEngine(self.name, self.color)

    def paint(self, p: QPainter, rect: QRect, mode: QIcon.Mode, _state: QIcon.State) -> None:
        p.save()
        p.translate(rect.x(), rect.y())
        _stroke(p, self.name, C["faint"] if mode == QIcon.Disabled else self.color, rect.width())
        p.restore()

    def pixmap(self, size: QSize, mode: QIcon.Mode, state: QIcon.State) -> QPixmap:
        pm = QPixmap(size)
        pm.fill(Qt.transparent)
        p = QPainter(pm)
        self.paint(p, QRect(QPoint(0, 0), size), mode, state)
        p.end()
        return pm


def icon(name: str, color: str | None = None) -> QIcon:
    return QIcon(_StrokeEngine(name, color or C["text"]))


def draw_state(p: QPainter, center: QPointF, state: str, behind: QColor) -> None:
    """State by shape as well as colour: lit disc, crescent, two bars, ring, dashed ring."""
    p.save()
    p.setRenderHint(QPainter.Antialiasing)
    p.setPen(Qt.NoPen)
    p.setBrush(behind)
    p.drawEllipse(center, 9, 9)
    if state == "running":
        halo = QColor(C["accent"])
        halo.setAlpha(60)
        p.setBrush(halo)
        p.drawEllipse(center, 8, 8)
        p.setBrush(QColor(C["accent"]))
        p.drawEllipse(center, 4.6, 4.6)
    elif state == "hibernated":
        moon, cut = QPainterPath(), QPainterPath()
        moon.addEllipse(center, 6, 6)
        cut.addEllipse(center + QPointF(3.2, -2.2), 5, 5)
        p.setBrush(QColor(C["sleep"]))
        p.drawPath(moon.subtracted(cut))
    elif state == "paused":
        p.setBrush(QColor(C["warn"]))
        p.drawRect(QRectF(center.x() - 4, center.y() - 5, 3, 10))
        p.drawRect(QRectF(center.x() + 1, center.y() - 5, 3, 10))
    else:
        pen = QPen(QColor(C["muted"]), 1.6)
        if state == "no-vm":
            pen.setDashPattern([1.6, 1.4])
        p.setPen(pen)
        p.setBrush(Qt.NoBrush)
        p.drawEllipse(center, 4.6, 4.6)
    p.restore()


def _asset(name: str, color: str) -> str:
    """File for the stylesheet's url(): SVG where Qt can read it (sharp at any scale), else PNG."""
    path = os.path.join(_assets.path(), f"{name}-{color[1:]}")
    if b"svg" in [bytes(f) for f in QImageReader.supportedImageFormats()]:
        with open(path + ".svg", "w") as f:
            f.write(
                f'<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><path d="{_ICONS[name]}" '
                f'fill="none" stroke="{color}" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/></svg>'
            )
        return path + ".svg"
    path += ".png"
    pixmap(name, color, 16, 1).save(path)
    pixmap(name, color, 16, 2).save(path[:-4] + "@2x.png")
    return path


def _qss() -> str:
    v = dict(C, down=_asset("down", C["muted"]), up=_asset("up", C["muted"]), check=_asset("check", C["on_accent"]))
    css = QSS
    for k in sorted(v, key=len, reverse=True):
        css = css.replace("@" + k + ";", v[k] + ";").replace("@" + k + ")", v[k] + ")")
    return css


def apply(app: QApplication) -> None:
    """Follow the desktop: dark palette on a dark desktop, light on a light one."""
    global _assets
    dark = app.palette().color(QPalette.Window).lightness() < 128
    C.clear()
    C.update(DARK if dark else LIGHT)
    _assets = QTemporaryDir()
    app.setStyle("Fusion")
    pal = QPalette()
    for role, key in (
        (QPalette.Window, "ground"), (QPalette.WindowText, "text"), (QPalette.Base, "field"),
        (QPalette.AlternateBase, "raised"), (QPalette.Text, "text"), (QPalette.Button, "raised"),
        (QPalette.ButtonText, "text"), (QPalette.Highlight, "select"), (QPalette.HighlightedText, "text"),
        (QPalette.ToolTipBase, "raised"), (QPalette.ToolTipText, "text"), (QPalette.PlaceholderText, "faint"),
        (QPalette.Link, "accent"),
    ):
        pal.setColor(role, QColor(C[key]))
    for role in (QPalette.WindowText, QPalette.Text, QPalette.ButtonText):
        pal.setColor(QPalette.Disabled, role, QColor(C["faint"]))
    app.setPalette(pal)
    app.setFont(font())
    app.setStyleSheet(_qss())


QSS = """
QWidget#side { background: @side; }
QWidget#strip { background: @side; border-top: 1px solid @line; }
QWidget#page, QScrollArea { background: transparent; border: none; }
QFrame#rule { background: @line; border: none; max-height: 1px; min-height: 1px; }
QFrame#panel { background: @raised; border-radius: 8px; }
QLabel#muted, QCheckBox#muted { color: @muted; }
QLabel#ok { color: @accent; }
QLabel#warn { color: @warn; }
QToolTip { background: @raised; color: @text; border: 1px solid @edge; padding: 5px 7px; }

QPushButton { background: @raised; border: 1px solid @line; border-radius: 6px; padding: 6px 14px; min-height: 20px; }
QPushButton:hover { border-color: @edge; }
QPushButton:pressed { background: @select; }
QPushButton:focus { border-color: @accent; }
QPushButton:disabled { background: transparent; color: @faint; }
QPushButton#primary { background: @accent; border-color: @accent; color: @on_accent; font-weight: 600; }
QPushButton#primary:hover { background: @accent_hi; border-color: @accent_hi; }
QPushButton#primary:focus { border-color: @text; }
QPushButton#primary:disabled { background: transparent; border-color: @line; color: @faint; }
QPushButton#danger { background: @danger_bg; border-color: @danger; color: @danger; font-weight: 600; }
QPushButton#quiet { background: transparent; border-color: transparent; color: @muted; padding: 6px 8px; }
QPushButton#quiet:hover { background: @raised; color: @text; }
QPushButton#quiet:focus { border-color: @accent; }
QPushButton#tile { text-align: left; padding: 12px 12px; min-height: 24px; }
QPushButton::menu-indicator { image: url(@down); subcontrol-position: right center; subcontrol-origin: padding; right: 6px; }
QPushButton#menu { padding-right: 28px; }

QLineEdit, QComboBox, QSpinBox { background: @field; border: 1px solid @line; border-radius: 6px; padding: 5px 9px; min-height: 22px; selection-background-color: @select; selection-color: @text; }
QLineEdit:hover, QComboBox:hover, QSpinBox:hover { border-color: @edge; }
QLineEdit:focus, QComboBox:focus, QSpinBox:focus { border-color: @accent; }
QLineEdit:disabled, QComboBox:disabled, QSpinBox:disabled { background: transparent; color: @faint; }
QComboBox::drop-down { border: none; width: 26px; }
QComboBox::down-arrow { image: url(@down); width: 16px; height: 16px; }
QComboBox QAbstractItemView { background: @field; border: 1px solid @edge; padding: 4px; outline: none; }
QSpinBox::up-button, QSpinBox::down-button { border: none; background: transparent; width: 24px; }
QSpinBox::up-arrow { image: url(@up); width: 12px; height: 12px; }
QSpinBox::down-arrow { image: url(@down); width: 12px; height: 12px; }
QCheckBox { spacing: 8px; }
QCheckBox:disabled { color: @faint; }
QCheckBox::indicator { width: 16px; height: 16px; border: 1px solid @edge; border-radius: 4px; background: @field; }
QCheckBox::indicator:hover, QCheckBox::indicator:focus { border-color: @accent; }
QCheckBox::indicator:checked { background: @accent; border-color: @accent; image: url(@check); }
QCheckBox::indicator:disabled { background: transparent; border-color: @line; }

QTabWidget::pane { border: none; border-top: 1px solid @line; }
QTabWidget::tab-bar { left: 24px; }
QTabBar { background: transparent; }
QTabBar::tab { background: transparent; color: @muted; border: none; border-bottom: 2px solid transparent; padding: 9px 2px; margin-right: 26px; }
QTabBar::tab:hover { color: @text; }
QTabBar::tab:selected { color: @text; border-bottom-color: @accent; }
QTabBar::tab:focus { color: @accent; }

QListWidget#bottles { background: transparent; border: none; outline: none; }
QTableWidget { background: @field; border: 1px solid @line; border-radius: 6px; gridline-color: transparent; outline: none; }
QTableWidget::item { padding: 6px 8px; border-bottom: 1px solid @line; }
QTableWidget::item:selected { background: @select; color: @text; }
QHeaderView, QHeaderView::section { background: @field; color: @muted; border: none; }
QHeaderView::section { padding: 7px 8px; border-bottom: 1px solid @line; font-weight: 400; }
QPlainTextEdit, QTextEdit { background: @field; border: 1px solid @line; border-radius: 6px; padding: 6px; selection-background-color: @select; selection-color: @text; }
QTextEdit#log { border: none; border-top: 1px solid @line; border-radius: 0; padding: 8px 16px; }

QMenu { background: @raised; border: 1px solid @edge; padding: 5px; }
QMenu::item { padding: 7px 22px 7px 12px; border-radius: 4px; }
QMenu::item:selected { background: @select; }
QMenu::item:disabled { color: @faint; }
QMenu::separator { height: 1px; background: @line; margin: 5px 4px; }
QProgressBar { background: transparent; border: none; max-height: 3px; min-height: 3px; }
QProgressBar::chunk { background: @accent; }
QSplitter::handle { background: transparent; }
QScrollBar:vertical { background: transparent; width: 11px; margin: 2px; }
QScrollBar:horizontal { background: transparent; height: 11px; margin: 2px; }
QScrollBar::handle { background: @line; border-radius: 3px; min-height: 28px; min-width: 28px; }
QScrollBar::handle:hover { background: @edge; }
QScrollBar::add-line, QScrollBar::sub-line { width: 0; height: 0; }
QScrollBar::add-page, QScrollBar::sub-page { background: transparent; }
"""
