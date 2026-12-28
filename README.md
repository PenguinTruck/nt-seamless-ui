# nt-seamless-ui

Qt6 QML desktop control center (`lsw-ui`) for [PenguinTruck/nt-seamless](https://github.com/PenguinTruck/nt-seamless), powered by an ultra-thin C++17 shell dynamically linked against Qt6 (LGPLv3) communicating with the Bun/TypeScript `nt-bottle --rpc` backend.

## Features

- Bottle lifecycle management: Create / Clone / Reset / Delete / Start / Wake / Hibernate (`managedsave` integrated with `nt-fs-host`) / Shutdown / Force-Off.
- Dual-engine switching (`RealNT KVM` ↔ `Wine over kernel ntfs3`) with per-Bottle GPU (`nvidia`/`intel`), display transport (`IVSHMEM`/`VSOCK`/`TCP`, cursor-park), browser default wizard (native X11 RAIL embed), and low-latency IVSHMEM audio controls with `SCHED_FIFO` RT authorization & live latency telemetry.
- Built-in views for Windows apps, mounted `C:\` files, `lsw queue` / 3D branch conflicts & diff viewer, Windows Registry browser/sync, and host daemon / polkit mount helper setup.
- Dark & light Bottle-glass themes auto-detected from desktop palette (`--dark` / `--light` overrides).
- `--screenshot <dir>` offscreen verification mode capturing every tab and dialog.

## Dependencies (Ubuntu 24.04)

```sh
sudo apt install -y qt6-base-dev qt6-declarative-dev cmake g++ \
  qml6-module-qtqml qml6-module-qtqml-models qml6-module-qtqml-workerscript \
  qml6-module-qtquick qml6-module-qtquick-controls \
  qml6-module-qtquick-layouts qml6-module-qtquick-templates qml6-module-qtquick-window
```

## Build & Run

```sh
make build
./lsw-ui
# or specify nt-seamless checkout:
NT_SEAMLESS_DIR=/path/to/nt-seamless ./lsw-ui
```

## License

See [LICENSE](LICENSE).
