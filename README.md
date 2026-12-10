# EdaBox2404 (`edabox2404`)

A reproducible **Ubuntu 24.04 LTS** container environment (powered by **Podman** and **Distrobox**) designed to decouple heavy FPGA, ASIC/VLSI, and simulation toolchains stored in `/opt` from your host operating system.

By isolating legacy 32-bit (`i386`) and Ubuntu 24.04 runtime libraries inside the `edabox2404` container while bind-mounting `/opt` and USB/JTAG hardware directly from the host, your tools survive host OS upgrades (such as Ubuntu 26.04 LTS), work across different Linux distributions, and run on Windows via WSL2 without reinstalling multi-gigabyte toolchains.

---

## Supported Tools

| Domain | Tool | Install Path | Notes |
| :--- | :--- | :--- | :--- |
| **Custom IC / VLSI** | **Magic VLSI** + **ngspice** | `/opt/vlsi` | Compiled from source with XSPICE, CIDER, and `~/.magicrc` SPICE macro (`s`) integration |
| **Intel / Altera FPGA** | **Quartus II 13.1** + **ModelSim-Altera** | `/opt/altera/13.1` | Includes 32-bit `i386` multiarch libs and `vco` kernel patch |
| **Intel / Altera FPGA** | **Quartus Prime Lite** (`25.1std` / `20.1.1`) | `/opt/altera_lite` | Supports Questa-Altera (`25.1std`) or ModelSim-Altera (`20.1.1`) |
| **AMD / Xilinx FPGA** | **Vivado** & **Vitis** | `/opt/Xilinx` | Unattended batch installation via `xsetup` + `vivado_batch.txt` |
| **System Modeling** | **MathWorks MATLAB** | `/opt/MATLAB` | Unattended CLI installation via MathWorks Package Manager (`mpm`) |

---

## Repository Structure

```text
EdaBox2404/
├── Containerfile        # Ubuntu 24.04 image with 32-bit multiarch, X11/Qt, Tcl/Tk & OpenGL deps
├── distrobox.ini        # Declarative container config (/opt mount, USB passthrough, Qt XCB fix)
├── setup_eda_box.sh     # Interactive installer, udev rule configurator & launcher generator
├── setup_eda_box.bat    # Windows 10/11 WSL2 + Ubuntu 24.04 automated bootstrapper
└── assets/              # Application icons for Magic VLSI and Altera/Questa launchers
```

---

## Prerequisites

### Linux (Ubuntu 24.04 / 26.04, Fedora, Arch, etc.)
* `podman` and `distrobox`
* `curl`, `wget`, `python3`, and `python3-pil`

```bash
sudo apt update && sudo apt install -y podman distrobox curl wget python3 python3-pil
```

### Windows 10 / 11
* Windows Subsystem for Linux 2 (**WSL2**) with **WSLg** enabled (automatically checked and installed by `setup_eda_box.bat`).

---

## Quick Start

### 1. Linux / Ubuntu
Clone the repository and run the interactive setup script:

```bash
git clone https://github.com<YOUR_GITHUB_USERNAME>/EdaBox2404.git
cd EdaBox2404
./setup_eda_box.sh
```

When prompted, select which tools you want to download and install into `/opt` (or choose `7` to skip downloads if your `/opt` directory is already populated):

```text
Select /opt tools to download & install:
  1) Magic VLSI + ngspice
  2) Quartus II 13.1 + ModelSim-Altera
  3) Quartus Prime Lite (25.1std or 20.1.1 w/ ModelSim)
  4) MathWorks MATLAB (R2025b)
  5) AMD Vivado / Vitis (requires local .bin + vivado_batch.txt)
  6) All of the above   7) None (skip downloads)
```

### 2. Windows (via WSL2)
Double-click **`setup_eda_box.bat`** (or run it from Command Prompt/PowerShell). It will:
1. Verify WSL2 and Ubuntu 24.04 are installed (installing them if missing).
2. Enable `systemd` inside WSL2 and install `podman` and `distrobox`.
3. Launch `./setup_eda_box.sh` inside WSL2's native Linux `/opt` filesystem.

---

## Post-Install & Usage

### Desktop & Show Apps Launchers
`setup_eda_box.sh` automatically creates `.desktop` launchers in both `~/Desktop` and `~/.local/share/applications` (**Show Apps**) for every detected tool in `/opt`, pre-configured with `distrobox enter edabox2404` and `QT_QPA_PLATFORM=xcb`:
* **Magic VLSI** (`magic -d XR`) and **Magic VLSI (SCMOS)** (`magic -d XR -T scmos`)
* **ngspice**
* **Vivado** & **Vitis**
* **Quartus Prime**, **ModelSim-Altera**, & **Questa-Altera**
* **MATLAB**

### Interactive Shell Access
To open a shell directly inside the Ubuntu 24.04 container:

```bash
distrobox enter edabox2404
```

### Unattended AMD Vivado / Vitis Installation (Option 5)
Because AMD Unified Installer downloads require an interactive account login, download `FPGAs_AdaptiveSoCs_Unified_*_Lin64.bin` from AMD's website first. To generate your `vivado_batch.txt` selection file on an existing install:

```bash
/opt/Xilinx/.xinstall/Vivado_<version>/xsetup -b ConfigGen
cp ~/.Xilinx/install_config.txt ./vivado_batch.txt
```

### USB / JTAG Hardware Access
The setup script automatically configures host `udev` rules for **AMD/Xilinx JTAG** cables (including Kria KR260) and **Intel/Altera USB-Blaster** devices, and passes `/dev/bus/usb` into `edabox2404`.
