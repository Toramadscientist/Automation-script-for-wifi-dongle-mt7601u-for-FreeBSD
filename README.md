# freebsd-mt7601u-wifi-fix
> Automated script to get MediaTek MT7601U Wi-Fi adapters working seamlessly on FreeBSD

## Problem
I needed to set up a wireless network connection on a FreeBSD box using an affordable USB Wi-Fi dongle powered by the MediaTek MT7601U chipset. While FreeBSD supports this hardware through the `mtw(4)` driver (`if_mtw`) and `wifi-firmware-mt7601u-kmod`, getting it to work properly is far from straightforward for most users.

The main issues preventing a plug-and-play experience on FreeBSD are:

* The required kernel module (`if_mtw`) and firmware package (`wifi-firmware-mt7601u-kmod`) are not loaded/installed by default.
* The system requires manual editing of multiple system configuration files (`/boot/loader.conf`, `/etc/rc.conf`, and `/etc/wpa_supplicant.conf`) just to create the `wlan0` interface and associate with an Access Point.
* Network configuration on FreeBSD can be error-prone if done manually, especially when setting up WPA/WPA2 authentication and DHCP sequentially.

## Fix
This repository provides a shell script that automates the entire driver loading and network setup process. It modifies the necessary configuration files and sets up the network interface interactively.

Here is a breakdown of what the fix does:

* Automatically loads the `if_mtw` driver into the running kernel and installs `wifi-firmware-mt7601u-kmod`.
* Appends `if_mtw` to `kld_list` in `/etc/rc.conf` to ensure persistence across reboots.
* Configures `/etc/rc.conf` to automatically create the `wlan0` interface tied to `mtw0` and enable DHCP.
* Interactively prompts for the Wi-Fi SSID and passphrase, then generates a proper `/etc/wpa_supplicant.conf` file.
* Restarts the FreeBSD `netif` and `routing` services so you get connected immediately without needing a reboot.

## Installation
**WARNING** - *This script modifies core system configuration files (`loader.conf`, `rc.conf`, `wpa_supplicant.conf`). Make sure your Wi-Fi dongle is plugged in before proceeding, and ensure you have root access.*

These instructions were tested on FreeBSD 15.x. The offline package in `firmware/` (`wifi-firmware-mt7601u-kmod.pkg`) is built for **FreeBSD 15.1**.

1. Install `git` if you haven't already (or use `fetch` to download the raw script):

   ```
   pkg install git
   ```
2. Clone this repository:

   ```
   git clone https://github.com/Toramadscientist/Automation-script-for-wifi-dongle-mt7601u-for-FreeBSD.git
   ```
3. Change to the repository directory:

   ```
   cd Automation-script-for-wifi-dongle-mt7601u-for-FreeBSD
   ```
4. Make the script executable:

   ```
   chmod +x setup-wifi.sh
   ```
5. Run the setup script as root:

   ```
   ./setup-wifi.sh
   ```
6. Follow the on-screen prompts to enter your Wi-Fi SSID and WPA password.

7. Verify that your interface is active and has received an IP address:

   ```
   ifconfig wlan0
   ping -c 10 1.1.1.1
   ```
8. If after rebooting `wlan0` is missing, try replugging the USB Wi-Fi dongle.
