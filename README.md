# nt-seamless-ui

Temporary PyQt5 desktop scaffold UI (`lsw-ui`) for [PenguinTruck/nt-seamless](https://github.com/PenguinTruck/nt-seamless).

Isolated into its own **GPL-3.0** repository because it depends on `PyQt5` (GPL-3.0), keeping the core Bottle Orchestrator (`nt-seamless`) and all 7 underlying engine repositories cleanly **MIT-licensed**.

## Features

- Bottle lifecycle management: Create / Clone / Reset / Delete / Start / Wake / Hibernate (`managedsave` integrated with `nt-fs-host`) / Shutdown / Force-Off.
- Dual-engine switching (`RealNT KVM` ↔ `Wine over kernel ntfs3`) with per-Bottle GPU (`nvidia`/`intel`), audio backend/mic mode, and cursor-park mode selectors.
- Built-in views for Windows apps, mounted `C:\` files, `lsw queue` / 3D branch conflicts, Windows Registry inspection, and host daemon / polkit mount helper setup.

## Usage

Requires `python3-pyqt5` and a checkout of [PenguinTruck/nt-seamless](https://github.com/PenguinTruck/nt-seamless) either alongside this repo (`../nt-seamless`) or pointed to via `NT_SEAMLESS_DIR`:

```sh
./lsw-ui
# or:
NT_SEAMLESS_DIR=/path/to/nt-seamless ./lsw-ui
```

## License

GPL-3.0 — see [LICENSE](LICENSE).
