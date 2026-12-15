#!/bin/sh

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
FIRMWARE_DIR="$SCRIPT_DIR/firmware"
[ ! -d "$FIRMWARE_DIR" ] && FIRMWARE_DIR="/firmware" 

confirm() {
    while true; do
        printf "%s [y/N]: " "$1"
        read -r response
        case "$response" in
            [Yy]* ) return 0 ;;
            [Nn]* | "" ) return 1 ;;
            * ) echo "Please answer 'y' or 'n'." ;;
        esac
    done
}

if [ "$(id -u)" -ne 0 ]; then
    echo "[!] Must be root (sudo)."
    exit 1
fi

echo "================================================="
echo "  Auto Script Setup Wi-Fi MT7601U (FreeBSD)"
echo "================================================="

if confirm "1. Do you want to load driver and install packages/firmware?"; then
    echo "[i] Loading driver (if_mtw)..."
    if ! kldstat -q -n if_mtw 2>/dev/null; then
        kldload if_mtw
    fi
    if ! sysrc -n kld_list 2>/dev/null | grep -qw "if_mtw"; then
        sysrc kld_list+=" if_mtw" >/dev/null
    fi

    if confirm "    Install online 'pkg install wpa_supplicant wifi-firmware-mt7601u-kmod' (recommended)?"; then
        pkg update && pkg install -y wpa_supplicant wifi-firmware-mt7601u-kmod
    elif [ -d "$FIRMWARE_DIR" ]; then
        LOCAL_PKG=$(ls "$FIRMWARE_DIR"/*.pkg 2>/dev/null)
        if [ -n "$LOCAL_PKG" ] && confirm "    Install local packages via 'pkg add'?"; then
            for pkg in "$FIRMWARE_DIR"/*.pkg; do
                echo "[+] Installing $pkg ..."
                pkg add "$pkg"
            done
        fi
    else
        echo "[!] Directory $FIRMWARE_DIR does not exist for local packages."
    fi
else
    echo "[->] Skipping package installation."
fi

echo ""

if confirm "2. Do you want to create/update /etc/wpa_supplicant.conf?"; then
    printf "Enter Wi-Fi SSID: "; read -r WIFI_SSID
    printf "Enter Wi-Fi Password: "
    trap 'stty echo; exit 1' INT TERM
    stty -echo
    read -r WIFI_PASS
    stty echo
    trap - INT TERM
    printf "\n"
    if [ -z "$WIFI_SSID" ] || [ -z "$WIFI_PASS" ]; then
        echo "[!] SSID/PASS empty, cancelled."
    elif [ "${#WIFI_PASS}" -lt 8 ] || [ "${#WIFI_PASS}" -gt 63 ]; then
        echo "[!] Passphrase must be 8-63 characters (got ${#WIFI_PASS}), cancelled."
    else
        [ -f /etc/wpa_supplicant.conf ] && cp /etc/wpa_supplicant.conf /etc/wpa_supplicant.conf.bak
        cat <<EOF > /etc/wpa_supplicant.conf
ctrl_interface=/var/run/wpa_supplicant
eapol_version=2
ap_scan=1
EOF
        if command -v wpa_passphrase >/dev/null 2>&1; then
            wpa_passphrase "$WIFI_SSID" "$WIFI_PASS" >> /etc/wpa_supplicant.conf
        else
            ESC_SSID=$(printf '%s' "$WIFI_SSID" | sed 's/\\/\\\\/g; s/"/\\"/g')
            ESC_PASS=$(printf '%s' "$WIFI_PASS" | sed 's/\\/\\\\/g; s/"/\\"/g')
            cat <<EOF >> /etc/wpa_supplicant.conf
network={
    ssid="$ESC_SSID"
    psk="$ESC_PASS"
}
EOF
        fi
        chmod 600 /etc/wpa_supplicant.conf
        echo "[+] wpa_supplicant.conf created."
    fi
fi

echo ""

if confirm "3. Do you want to add interface to /etc/rc.conf?"; then
    DETECTED_IF=$(sysctl -n net.wlan.devices 2>/dev/null | grep -oE "mtw[0-9]+" | head -1)
    [ -z "$DETECTED_IF" ] && DETECTED_IF=$(dmesg | grep -oE "mtw[0-9]+" | tail -1)
    [ -z "$DETECTED_IF" ] && DETECTED_IF="mtw0"
    
    printf "Enter driver interface name (detected: %s): " "$DETECTED_IF"
    read -r INPUT_IF
    DRIVER_IF=${INPUT_IF:-$DETECTED_IF}
    
    ifconfig wlan0 destroy 2>/dev/null
    ifconfig wlan0 create wlandev "$DRIVER_IF" 2>/dev/null && echo "[+] wlan0 created from $DRIVER_IF" || echo "[!] Failed create wlan0, try replugging ur usb wifi or check dmesg"

    if ! sysrc -n kld_list 2>/dev/null | grep -qw "if_mtw"; then
        sysrc kld_list+=" if_mtw" >/dev/null
    fi
    sysrc wlans_${DRIVER_IF}="wlan0"
    sysrc ifconfig_wlan0="WPA DHCP"
    sysrc wpa_supplicant_enable="YES"
    echo "[+] rc.conf updated."
fi

echo ""

if confirm "4. Restart network and connect now? (Do NOT run over SSH)"; then
    service netif restart
    service routing restart
    sleep 2
    ifconfig wlan0
    echo "[+] Done! Check connection with: ping 8.8.8.8"
else
    echo "[->] Skipping. Reboot needed."
fi
