#!/usr/bin/env bash
set -e
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

echo "How would you like to configure /opt?"
echo "  1) Use existing /opt only (build container + generate launchers)"
echo "  2) Use existing /opt AND download/install extra tools"
echo "  3) Fresh setup (download/install selected tools into /opt)"
read -rp "Select mode [1/2/3, default 1]: " MODE
MODE="${MODE:-1}"

CHOICES=""
if [[ "$MODE" == "2" || "$MODE" == "3" ]]; then
  echo ""
  echo "Select tools to download & install:"
  echo "  1) Magic VLSI + ngspice"
  echo "  2) Quartus II 13.1 + ModelSim-Altera"
  echo "  3) Quartus Prime Lite (25.1std or 20.1.1 w/ ModelSim)"
  echo "  4) MathWorks MATLAB (R2025b or custom)"
  echo "  5) AMD Vivado & Vitis (2025.2 or latest web installer)"
  echo "  6) Xilinx ISE 14.7 (native Linux release)"
  echo "  7) All of the above"
  read -rp "Enter choice(s) separated by spaces (e.g. '1 5'): " CHOICES
fi

podman build -t edabox2404:latest .
distrobox assemble create --file distrobox.ini

grep -q "run_spice" ~/.magicrc 2>/dev/null || cat << 'MAGIC' >> ~/.magicrc
proc run_spice {{net ""}} { if {$net eq ""} { set net [cellname list top].spice; extract all; ext2spice lvs; ext2spice -o $net }; exec xterm -e "ngspice $net" & }
macro s "run_spice"
MAGIC
[ -f ~/.spiceinit ] || printf "set ngbehavior=hsa\nset num_threads=4\n" > ~/.spiceinit

install_magic_spice() {
  sudo mkdir -p /opt/vlsi && sudo chown -R "$USER:$USER" /opt/vlsi
  distrobox enter edabox2404 -- bash -lc '
    set -e
    NG_URL="https://sf.net""/p/ngspice/ngspice"
    MG_URL="https://github.com""/RTimothyEdwards/magic.git"
    git clone --depth 1 "$NG_URL" /tmp/ngspice && cd /tmp/ngspice
    ./autogen.sh && ./configure --prefix=/opt/vlsi --with-x --enable-xspice --enable-cider --enable-openmp --with-readline=yes --disable-debug
    make -j$(nproc) && make install && rm -rf /tmp/ngspice
    git clone --depth 1 "$MG_URL" /tmp/magic && cd /tmp/magic
    ./configure --prefix=/opt/vlsi && make -j$(nproc) && make install && rm -rf /tmp/magic
  '
}
install_quartus13() {
  sudo mkdir -p /opt/altera/13.1 && sudo chown -R "$USER:$USER" /opt/altera
  TAR="/tmp/Quartus-web-13.1.0.162-linux.tar"
  Q13_URL="https://intel.com""/akdlm/software/acdsinst/13.1/162/ib_tar/Quartus-web-13.1.0.162-linux.tar"
  wget -c "$Q13_URL" -O "$TAR"
  mkdir -p /tmp/q13 && tar -xf "$TAR" -C /tmp/q13
  distrobox enter edabox2404 -- /tmp/q13/setup.sh --mode unattended --unattendedmodeui minimal --installdir /opt/altera/13.1 --accept_eula 1
  VCO="/opt/altera/13.1/modelsim_ase/vco"
  [ -f "$VCO" ] && chmod u+w "$VCO" && sed -i 's/linux_rh60/linux/g; s/MTI_VCO_MODE:-""/MTI_VCO_MODE:-"32"/g' "$VCO"
  rm -rf /tmp/q13 "$TAR"
}

install_quartus_lite() {
  echo "  a) 25.1std.0.1129 (Latest + Questa-Altera)"
  echo "  b) 20.1.1.720 (Last release with ModelSim-Altera)"
  read -rp "Select version [a/b, default a]: " QVER
  CDN="https://intel.com""/akdlm/software/acdsinst"
  if [[ "$QVER" == "b" ]]; then
    VER="20.1.1.720"; URL="$CDN/20.1std.1/720/ib_tar/Quartus-lite-20.1.1.720-linux.tar"
  else
    VER="25.1std.0.1129"; URL="$CDN/25.1std/1129/ib_tar/Quartus-lite-25.1std.0.1129-linux.tar"
  fi
  DEST="/opt/altera_lite/$VER"
  sudo mkdir -p "$DEST" && sudo chown -R "$USER:$USER" /opt/altera_lite
  TAR="/tmp/Quartus-lite-$VER-linux.tar"
  wget -c "$URL" -O "$TAR"
  mkdir -p /tmp/qlite && tar -xf "$TAR" -C /tmp/qlite
  distrobox enter edabox2404 -- /tmp/qlite/setup.sh --mode unattended --unattendedmodeui minimal --installdir "$DEST" --accept_eula 1
  VCO="$DEST/modelsim_ase/vco"
  [ -f "$VCO" ] && chmod u+w "$VCO" && sed -i 's/linux_rh60/linux/g; s/MTI_VCO_MODE:-""/MTI_VCO_MODE:-"32"/g' "$VCO"
  rm -rf /tmp/qlite "$TAR"
}

install_matlab() {
  read -rp "MATLAB release [R2025b]: " REL; REL="${REL:-R2025b}"
  sudo mkdir -p "/opt/MATLAB/$REL" && sudo chown -R "$USER:$USER" "/opt/MATLAB/$REL"
  MPM_URL="https://mathworks.com""/mpm/glnxa64/mpm"
  wget -q "$MPM_URL" -O /tmp/mpm && chmod +x /tmp/mpm
  /tmp/mpm install --release="$REL" --destination="/opt/MATLAB/$REL" --products MATLAB Simulink HDL_Coder
  rm -f /tmp/mpm
}

install_amd() {
  echo "  a) 2025.2 (AMD Unified Web Installer)"
  echo "  b) Latest / Custom AMD Web Installer URL"
  read -rp "Select Vivado & Vitis option [a/b, default a]: " AVER
  if [[ "$AVER" == "b" ]]; then
    read -rp "Paste AMD Linux Web Installer download URL: " AMD_URL
  else
    AMD_URL="https://xilinx.com""/member/forms/download/xef.html?filename=FPGAs_AdaptiveSoCs_Unified_SDI_2025.2_Lin64.bin"
  fi
  sudo mkdir -p /opt/Xilinx && sudo chown -R "$USER:$USER" /opt/Xilinx
  BIN="/tmp/amd_unified_web.bin"
  wget -c "$AMD_URL" -O "$BIN" && chmod +x "$BIN"
  "$BIN" --target /tmp/amd --noexec
  if [ -f "$REPO_DIR/vivado_batch.txt" ]; then
    distrobox enter edabox2404 -- /tmp/amd/xsetup -b AuthTokenGen
    distrobox enter edabox2404 -- /tmp/amd/xsetup --agree XilinxEULA,3rdPartyEULA --batch Install --config "$REPO_DIR/vivado_batch.txt"
  else
    distrobox enter edabox2404 -- /tmp/amd/xsetup
  fi
  rm -rf /tmp/amd "$BIN"
}

install_ise147() {
  read -rp "Paste Xilinx ISE 14.7 Linux .tar download URL: " ISE_URL
  sudo mkdir -p /opt/Xilinx/14.7 && sudo chown -R "$USER:$USER" /opt/Xilinx
  TAR="/tmp/Xilinx_ISE_DS_Lin_14.7_1015_1.tar"
  wget -c "$ISE_URL" -O "$TAR"
  mkdir -p /tmp/ise147 && tar -xf "$TAR" -C /tmp/ise147
  XSET=$(find /tmp/ise147 -name xsetup | head -n 1)
  distrobox enter edabox2404 -- "$XSET"
  for L in /opt/Xilinx/14.7/ISE_DS/ISE/lib/lin64/libstdc++.so.6 /opt/Xilinx/14.7/ISE_DS/common/lib/lin64/libstdc++.so.6; do
    [ -f "$L" ] && mv "$L" "$L.bak"
  done
  rm -rf /tmp/ise147 "$TAR"
}
for C in $CHOICES; do
  case "$C" in
    1) install_magic_spice ;;
    2) install_quartus13 ;;
    3) install_quartus_lite ;;
    4) install_matlab ;;
    5) install_amd ;;
    6) install_ise147 ;;
    7) install_magic_spice; install_quartus13; install_quartus_lite; install_matlab; install_amd; install_ise147 ;;
  esac
done

XDRV=$(find /opt/Xilinx -path "*/cable_drivers/lin64/install_script/install_drivers" 2>/dev/null | head -n 1)
[ -n "$XDRV" ] && sudo "$XDRV"
{ [ -d /opt/altera ] || [ -d /opt/Altera ] || [ -d /opt/altera_lite ]; } && printf 'SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", MODE="0666"\n' | sudo tee /etc/udev/rules.d/51-altera.rules >/dev/null
sudo udevadm control --reload-rules && sudo udevadm trigger

ICON_DIR="$HOME/.local/share/icons"
APP_DIR="$HOME/.local/share/applications"
DESK_DIR=$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")
mkdir -p "$ICON_DIR" "$APP_DIR" "$DESK_DIR"
cp -f "$REPO_DIR/assets/"*.png "$ICON_DIR/" 2>/dev/null || true

make_icon() {
  for DIR in "$APP_DIR" "$DESK_DIR"; do
    printf "[Desktop Entry]\nVersion=1.0\nType=Application\nName=%s\nExec=distrobox enter edabox2404 -- bash -lc \"%s\"\nIcon=%s\nTerminal=%s\nCategories=Development;Electronics;Engineering;\nStartupNotify=true\n" "$2" "$3" "$4" "$5" > "$DIR/$1.desktop"
    chmod +x "$DIR/$1.desktop"
  done
  gio set "$DESK_DIR/$1.desktop" metadata::trusted true 2>/dev/null || true
}

MAGIC_BIN=$( [ -x /opt/vlsi/bin/magic ] && echo "/opt/vlsi/bin/magic" || echo "/usr/local/bin/magic" )
make_icon "magic-vlsi" "Magic VLSI" "$MAGIC_BIN -d XR" "$ICON_DIR/magic-vlsi.png" "true"
make_icon "magic-scmos" "Magic VLSI (SCMOS)" "$MAGIC_BIN -d XR -T scmos" "$ICON_DIR/magic-vlsi.png" "true"
make_icon "ngspice-edabox2404" "ngspice (edabox2404)" "export PATH=\$PATH:/opt/vlsi/bin; ngspice" "utilities-terminal" "true"

for B in /opt/Xilinx/Vivado/*/bin/vivado; do [ -f "$B" ] && V=$(basename "$(dirname "$(dirname "$B")")") && make_icon "vivado-$V-edabox2404" "Vivado $V" "unset SESSION_MANAGER; export QT_QPA_PLATFORM=xcb; source /opt/Xilinx/Vivado/$V/settings64.sh && vivado" "/opt/Xilinx/Vivado/$V/doc/images/vivado_logo.ico" "false"; done
for B in /opt/Xilinx/Vitis/*/bin/vitis; do [ -f "$B" ] && V=$(basename "$(dirname "$(dirname "$B")")") && make_icon "vitis-$V-edabox2404" "Vitis $V" "unset SESSION_MANAGER; export QT_QPA_PLATFORM=xcb; source /opt/Xilinx/Vitis/$V/settings64.sh && vitis" "/opt/Xilinx/Vitis/$V/doc/images/vitis_logo.ico" "false"; done
if [ -f /opt/Xilinx/14.7/ISE_DS/settings64.sh ]; then
  ISE_ICO=$(find /opt/Xilinx/14.7 -type f \( -iname "*ise*.png" -o -iname "*.ico" \) 2>/dev/null | head -n 1)
  [ -n "$ISE_ICO" ] && python3 -c "from PIL import Image; Image.open('$ISE_ICO').convert('RGBA').save('$ICON_DIR/ise-14.7.png')" 2>/dev/null && ISE_ICO="$ICON_DIR/ise-14.7.png" || ISE_ICO="applications-electronics"
  make_icon "ise-14.7-edabox2404" "Xilinx ISE 14.7" "unset SESSION_MANAGER; export QT_QPA_PLATFORM=xcb; source /opt/Xilinx/14.7/ISE_DS/settings64.sh && ise" "$ISE_ICO" "false"
fi
if [ -x /opt/Xilinx/DocNav/docnav ]; then
  DICO=$(find /opt/Xilinx/DocNav -type f \( -iname "*.png" -o -iname "*.ico" \) 2>/dev/null | head -n 1)
  [ -n "$DICO" ] && python3 -c "from PIL import Image; Image.open('$DICO').convert('RGBA').save('$ICON_DIR/docnav.png')" 2>/dev/null && DICO="$ICON_DIR/docnav.png" || DICO="applications-electronics"
  make_icon "docnav-edabox2404" "Documentation Navigator" "unset SESSION_MANAGER; export QT_QPA_PLATFORM=xcb; /opt/Xilinx/DocNav/docnav" "$DICO" "false"
fi
for B in /opt/MATLAB/*/bin/matlab; do [ -f "$B" ] && V=$(basename "$(dirname "$(dirname "$B")")") && make_icon "matlab-$V-edabox2404" "MATLAB $V" "unset SESSION_MANAGER; export QT_QPA_PLATFORM=xcb; $B -desktop" "/opt/MATLAB/$V/bin/glnxa64/cef_resources/matlab_icon.png" "false"; done

SALT_ENV=""; [ -f /usr/local/flexlm/licenses/LR-289296_License.dat ] && SALT_ENV="export SALT_LICENSE_SERVER=/usr/local/flexlm/licenses/LR-289296_License.dat; "
for QROOT in /opt/altera/13.1 /opt/Altera/* /opt/altera_lite/*; do
  [ -d "$QROOT" ] || continue
  V=$(basename "$QROOT")
  QICON=$(find "$QROOT" -type f \( -iname "*questa*.png" -o -iname "quartusii.png" -o -iname "*quartus*.png" -o -iname "vrm.ico" -o -iname "*.ico" \) 2>/dev/null | head -n 1)
  if [ -n "$QICON" ]; then
    python3 -c "from PIL import Image; Image.open('$QICON').convert('RGBA').save('$ICON_DIR/altera-$V.png')" 2>/dev/null || cp "$QICON" "$ICON_DIR/altera-$V.png"
    QICON="$ICON_DIR/altera-$V.png"
  elif [ -f "$REPO_DIR/assets/questa-altera.png" ]; then
    cp "$REPO_DIR/assets/questa-altera.png" "$ICON_DIR/altera-$V.png"
    QICON="$ICON_DIR/altera-$V.png"
  else
    QICON="applications-electronics"
  fi
  [ -f "$QROOT/quartus/bin/quartus" ] && make_icon "quartus-$V-edabox2404" "Quartus Prime $V" "${SALT_ENV}export PATH=\$PATH:$QROOT/quartus/bin:$QROOT/modelsim_ase/bin:$QROOT/questa_fse/bin; quartus --64bit" "$QICON" "false"
  [ -f "$QROOT/modelsim_ase/bin/vsim" ] && make_icon "modelsim-$V-edabox2404" "ModelSim-Altera $V" "$QROOT/modelsim_ase/bin/vsim" "$QICON" "true"
  [ -f "$QROOT/questa_fse/bin/vsim" ] && make_icon "questa-$V-edabox2404" "Questa-Altera $V" "${SALT_ENV}$QROOT/questa_fse/bin/vsim" "$QICON" "true"
done

killall gjs 2>/dev/null || true
update-desktop-database "$APP_DIR" 2>/dev/null || true
echo "Done! All tools and launchers are ready."
