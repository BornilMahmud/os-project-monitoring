# SMD-TUI 2.0
## Linux Hardware Intelligence & Interactive Terminal Monitor

[![Bash](https://img.shields.io/badge/language-Bash%205.x-blue.svg)](https://www.gnu.org/software/bash/)
[![Platform](https://img.shields.io/badge/platform-Linux%20%7C%20WSL2-green.svg)](https://kernel.org)
[![License](https://img.shields.io/badge/license-MIT-orange.svg)](LICENSE)
[![Safety](https://img.shields.io/badge/safety-Strictly%20Read--Only-brightgreen.svg)](docs/SAFETY.md)
[![Tests](https://img.shields.io/badge/tests-57%20passed-success.svg)](tests/)

**SMD-TUI 2.0** is a lightweight, strictly read-only interactive Linux and WSL2 hardware monitor and telemetry exporter written entirely in **pure GNU Bash 5.0+**. It delivers real-time hardware intelligence across 10 dedicated views (`1–9, 0`), bounded trend charts, deduplicated multi-tier informational alerts, WSL2 host-guest hardware bridging (including laptop battery, motherboard probes, GPU, and host processes), and instant HTML/TXT/CSV reporting—without requiring `sudo` or external runtimes.

---

## Core Architecture & Main Components

SMD-TUI 2.0 follows a clean, modular 4-layer pure-Bash architecture orchestrated by [`app.sh`](app.sh):

1. **Telemetry Collectors (`collectors/`)** — Strictly read-only kernel and host probes:
   - [`collectors/system.sh`](collectors/system.sh): Parses `/etc/os-release`, `/proc/uptime`, `/proc/version`, and `/proc/sys/kernel/hostname`; detects Bare Metal, Docker/Podman containers, VMs, and **WSL2** (querying Windows host physical RAM, uptime, and GPU via `powershell.exe`).
   - [`collectors/cpu.sh`](collectors/cpu.sh): Reads `/proc/cpuinfo`, `/proc/loadavg`, `/proc/stat`, and `cpufreq` to compute physical vs. logical cores, clock MHz, load averages, runnable/total tasks, and overall + per-core delta utilization.
   - [`collectors/memory.sh`](collectors/memory.sh): Parses `/proc/meminfo` for Total, Used (`MemTotal - MemAvailable`), Available, Free, Buffers/Cache, and Swap telemetry.
   - [`collectors/processes.sh`](collectors/processes.sh): Scans live Linux processes sorted by both **Top CPU** (`--sort=-%cpu`) and **Top Memory** (`--sort=-%mem`), plus Windows host top memory/CPU processes when running under WSL2.
   - [`collectors/thermals.sh`](collectors/thermals.sh): Discovers `/sys/class/thermal/thermal_zone*` and `/sys/class/hwmon/hwmon*` temperatures (°C) and fan RPMs on Linux, and enumerates Windows SMBIOS motherboard probes (`Win32_TemperatureProbe`) and cooling devices (`Win32_Fan`) under WSL2.
   - [`collectors/storage.sh`](collectors/storage.sh): Computes live Disk Read/Write throughput (`B/s` from 512-byte sectors in `/proc/diskstats`) and mounted volume usage (`df -P -k`), filtering out virtual and read-only kernel-header (`/usr/src`) / `/snap` mounts.
   - [`collectors/network.sh`](collectors/network.sh): Tracks per-interface RX/TX speeds, cumulative byte totals, and `/sys/class/net/<iface>/operstate` (excluding loopback from aggregate speeds).
   - [`collectors/battery.sh`](collectors/battery.sh): Reads `/sys/class/power_supply/` on bare-metal Linux or bridges `Win32_Battery` under WSL2 to report real laptop battery model, charge %, charging/discharging state, estimated runtime, voltage, and health.

2. **Core Analytics & Exporters (`core/`)**:
   - [`core/calculations.sh`](core/calculations.sh): Pure-Bash integer and scaled fixed-point math (`calc_percent`, `calc_rate`, `clamp`) plus unit formatters (`format_bytes`, `format_speed`, `format_duration`).
   - [`core/history.sh`](core/history.sh): Bounded in-memory ring buffers (`HIST_CPU`, `HIST_MEM`, `HIST_TEMP`, `HIST_NET_RX/TX`, `HIST_DISK_R/W`) with min/max/avg statistics.
   - [`core/alerts.sh`](core/alerts.sh): Non-intrusive, deduplicated multi-tier threshold evaluator (`WARNING` / `CRITICAL`) separating current active alerts (`ALERT_ACTIVE_MSGS`) from the capped history log.
   - [`core/export.sh`](core/export.sh): Generates self-contained dark-mode **HTML reports**, **plain-text reports**, and time-series **CSV logs** under XDG paths (plus `./exports/` for HTML when writable).

3. **Interactive Terminal UI (`ui/`)**:
   - [`ui/components.sh`](ui/components.sh): Alternate screen buffer management (`tput smcup`/`rmcup`, `stty -echo`/`echo`), adaptive sizing (`78`/`90`/`104` columns), and 5 themes (`default`, `cyan`, `green`, `amber`, `monochrome`).
   - [`ui/graphs.sh`](ui/graphs.sh): Unicode block and ASCII gauge bars, sparklines, and multi-line trend charts.
   - [`ui/navigation.sh`](ui/navigation.sh) & [`ui/input.sh`](ui/input.sh): Non-blocking `0.2s` keyboard polling (arrow keys, `1–9`/`0`, `Tab`, `j`/`k`, `P`, `R`, `E`, `H`/`?`, `Q`/`Esc`) mutating state in the main shell without subshell forks.
   - [`ui/dashboard.sh`](ui/dashboard.sh): Flicker-free buffered renderer (`\033[K` line clearing, `\033[J` trailing clear, exact ANSI-stripped box border padding) across all 10 hardware views.

4. **Safe Configuration (`config/`)**:
   - [`config/defaults.conf`](config/defaults.conf) & [`config/loader.sh`](config/loader.sh): Loads defaults → `$XDG_CONFIG_HOME/smd-tui/config.conf` → `--config <file>` using regex-validated `KEY=VALUE` parsing without `source` or `eval`.

---

## The 10 Interactive Views (`1–9, 0`)

| Key | Tab | Description |
| :---: | :--- | :--- |
| **`1`** | **Overview** | Host & guest identity, CPU/RAM gauges, Disk/Net throughput, thermal/battery health, active alerts. |
| **`2`** | **CPU** | Processor specs, physical/logical core counts, clock MHz, load averages, live CPU trend chart, per-core bars. |
| **`3`** | **RAM** | Host vs. VM RAM (WSL2), Used/Available/Free/Cache breakdown, Swap usage, live RAM trend chart. |
| **`4`** | **Procs** | Side-by-side Linux Top CPU & Top Memory processes, plus Windows host top memory processes in WSL2. |
| **`5`** | **Thermals** | Linux `/sys` thermal zones & fan RPMs, or WSL2 SMBIOS motherboard temperature probes & cooling devices. |
| **`6`** | **Disk** | Live Disk Read/Write I/O rates and mounted filesystem capacity/usage gauge bars. |
| **`7`** | **Net** | Aggregate Download/Upload speeds and per-interface state, RX/TX rates, and cumulative totals. |
| **`8`** | **Battery** | Live battery charge gauge, device name, charging/discharging state, health, runtime, and voltage. |
| **`9`** | **Alerts** | Deduplicated timestamped informational threshold alert log (`WARNING` / `CRITICAL`). |
| **`0`** | **Config** | Active refresh interval, theme, graph style, retention, thresholds, and XDG file paths. |

---

## Quickstart & Usage

### Launch Interactive Monitor
```bash
./app.sh
```
With custom theme and 1-second refresh interval:
```bash
./app.sh -t cyan -i 1
```

### Headless Checks & Reporting
```bash
# Verify required and recommended system utilities
./app.sh --check-deps

# Export self-contained HTML report, plain-text report, or CSV telemetry row
./app.sh --export-html report.html
./app.sh --export-report report.txt
./app.sh --export-csv metrics.csv
```

### Install in User Space (`~/.local/bin`)
```bash
bash scripts/install.sh
smd-tui
```
Note: Ensure `~/.local/bin` is in your `$PATH` (`export PATH="$HOME/.local/bin:$PATH"`). To uninstall: `bash scripts/install.sh --uninstall`.

---

## Keyboard Navigation

| Key | Function |
| :--- | :--- |
| **`1` – `9`, `0`** | Direct Tab Selection (`1`: Overview … `5`: Thermals … `8`: Battery, `9`: Alerts, `0`: Config) |
| **`Tab` / `Left` / `Right`** | Cycle or step between monitoring tabs |
| **`Up` / `Down`, `j` / `k`** | Scroll process tables |
| **`P`** | Pause / Resume live metric updates |
| **`R`** | Force immediate hardware refresh |
| **`E`** | Export live HTML report, plain-text report, and CSV telemetry |
| **`H` or `?`** | Toggle keyboard shortcuts help overlay |
| **`Q` or `Esc`** | Cleanly quit and restore terminal state |

---

## OBE Alignment & Complex Engineering Mapping (CO1, CO2, EP1–EP3)

See [`docs/OBE_EP_MAPPING.md`](docs/OBE_EP_MAPPING.md) for the exact file-and-function traceability matrix covering:
- **CO1**: Read-only kernel telemetry across `/proc`, `/sys`, `df`, and WSL2 host CIM/WMI sensors.
- **CO2**: Live OS process CPU & memory scheduling inspection (`ps`), `MemAvailable`/swap accounting, and multi-core load analysis.
- **EP1 (Knowledge Depth K3–K6)**: Direct kernel virtual filesystem parsing, pure-Bash scaled fixed-point math, and raw ANSI/TTY terminal control.
- **EP2 (Conflicting Requirements)**: `0.2s` UI polling vs. `2s` telemetry sampling, injection-safe config parsing vs. flexibility, bare-metal vs. WSL2 sensor/mount handling, and flicker-free terminal buffering.
- **EP3 (Depth of Analysis)**: Delta I/O/CPU rate modeling, bounded ring-buffer statistics, deduplicated multi-tier threshold alerting, and multi-format reporting.

---

## Testing & Strict Read-Only Safety

SMD-TUI 2.0 guarantees zero `sudo` usage, zero writes to `/proc` or `/sys`, zero process `kill`/`pkill`/`killall` signals, and writes strictly to user-owned XDG paths (see [`docs/SAFETY.md`](docs/SAFETY.md)).

Run syntax checks and the automated suite of **57 tests across 16 `.bats` files**:
```bash
bash tests/run_tests.sh
```
- **Unit Tests (14 suites, 46 tests)**: Math/formatting, safe config validation, ring buffers, deduplicated alerts, graphs, UI navigation/input, and all 8 collectors using mocked `/proc`/`/sys` fixtures.
- **Integration Tests (1 suite, 6 tests)**: CLI flags (`--help`, `--version`, `--check-deps`), headless HTML/TXT/CSV exports.
- **Regression Safety Audit (1 suite, 5 tests)**: Static scan enforcing strict read-only compliance across all application scripts.

---

## License

Licensed under the **MIT License**. See [`LICENSE`](LICENSE) for details.
