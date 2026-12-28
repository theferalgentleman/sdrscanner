# Install SDR Scanner

One line in a terminal turns a Raspberry Pi or a Linux PC into a scanner. After that, you do everything in a browser.

The steps are the same on both, apart from step 1.

**Have this ready**

- A Raspberry Pi 4, or an Intel or AMD computer with 64-bit Debian 13 or Ubuntu 26.04 ([full list](https://github.com/theferalgentleman/sdrscanner/wiki/What-you-need))
- For a Raspberry Pi: the official power supply (5.1 V, 3 A) with its own cable. A phone charger is often too weak, which makes the Pi slow and can damage the memory card
- One or more SDR receivers with an antenna. **Leave these, and any USB audio, unplugged until the setup guide asks for them**
- Your home network, with internet
- A phone or another computer, to open the scanner's pages

## 1. Get the computer ready

### Raspberry Pi

1. On your own computer, open [Raspberry Pi Imager](https://www.raspberrypi.com/software/). Pick your Pi, then **Raspberry Pi OS (other) › Raspberry Pi OS Lite (64-bit)**, then your memory card. Everything on the card is erased.
2. When it asks for settings, enter:
    - the host name `sdrscanner`
    - a user name and password
    - your Wi-Fi, unless you use a network cable
    - **Enable SSH**, with password
3. Write the card, put it in the Pi and switch it on. The first start can take a few minutes.
4. In a terminal on your own computer, connect to the Pi with the user name you chose:

```
ssh yourname@sdrscanner.local
```

### Debian or Ubuntu computer

Open a terminal on it. Your user needs `sudo`, and no web server may be running, because the scanner uses ports 80 and 443.

If `sudo` or `curl` is missing, sign in as root and run these two lines with your own user name. Then sign out and in again.

```
apt install sudo curl
/usr/sbin/adduser yourname sudo
```

## 2. Run the installer

Paste this line and press Enter:

```
curl -fsSL https://theferalgentleman.github.io/sdrscanner/install.sh | sudo bash
```

It checks your system first. If something isn't supported, it says why and changes nothing.

Then it asks up to four questions.

**1. The host name.** This is the name you use to find the scanner on your network.

| You type | What happens |
|---|---|
| Y | The computer gets the suggested name, normally `sdrscanner` |
| A name of your own | It uses that name: up to 15 small letters, digits and hyphens |
| Only Enter | It keeps the name it has now |

If the computer already has the suggested name, just press Enter. If you pick another name, use it below instead of `sdrscanner` in web addresses.

**2. Turn recording on?** First check whether there are restrictions on recording radio audio where you live.

| You answer | What is kept |
|---|---|
| Yes | The sound of calls, and their details: who, when, how long and on which channel |
| No | Only the details, not the sound. A NOAA weather alert still keeps its sound |

To change it later, run `sudo sdrscanner recording` on the scanner. It can't be changed from the web pages.

**3. Record new channels by default?** You only see this if you turned recording on. It sets what a channel starts with when you program it. You can still choose for each channel, and change the default in **Settings › Recordings**.

**4. Digital voice.** To hear DMR, D-STAR, P25, NXDN, System Fusion and other digital modes, the scanner needs a free program called [mbevocoder](https://github.com/srcejon/mbevocoder). It isn't included. If you say yes, the installer downloads it and builds it on your computer, together with DSD-FME. The method it uses (AMBE) may be covered by patents, and the rules differ by country.

If you say no, everything else still works. You can add it later with `sudo sdrscanner add digital`.

After the last question it goes on by itself, usually for less than 10 minutes. Building digital voice and HD Radio takes the longest, and a running time shows that it is still working. Keep the power on until it finishes.

At the end you get a sheet with the scanner's address, a fingerprint and a setup code. Write down the code, because the saved copy of the sheet leaves it out.

## 3. Trust the scanner

The scanner makes its own security certificate. Tell each phone or computer to trust it once, and your browser won't warn you.

1. On the same network, open `http://sdrscanner.local/ca`. Type `http`, not `https`.
2. Check that the fingerprint matches the one on your sheet. If it doesn't, stop.
3. Follow the steps for your device, then press **Check**.

On an iPhone or iPad there is a second step: turn on trust in **Settings › General › About › Certificate Trust Settings**.

## 4. Open it and follow the setup guide

Open `https://sdrscanner.local` and type the setup code. The guide helps you:

- make your Admin user
- plug in your SDR receivers one at a time, then GPS and USB audio if you have them
- set your place, by GPS or ZIP code
- download the free channel lists
- add your accounts for extra features, or skip them for now
- choose your first channels and start scanning

You can stop and come back. It continues where you left off.

**More than one SDR receiver?** Many are sold with the same serial number. Let the guide give each one its own number and name, and put a label with that name on it.

**GPS:** the guide only has to find the receiver. You don't have to wait until it knows its position. If it isn't found, go on: you can fix that later.

**Channel lists:** they are large, about 540 MB, plus about 215 MB for the ham lists. How long that takes depends on your internet speed and, on a Raspberry Pi, on the memory card. Bars show how far it is. The FCC site is sometimes down. Then you can go on, and the scanner keeps trying in the background.

### Accounts (optional)

You don't need any of these to scan. If you want one, have its details ready. If not, press **Skip for now** and add it later from **Settings › Setup guide**. BrandMeister and D-STAR need digital voice.

| Account | What it adds | Have ready |
|---|---|---|
| RadioReference | Agency names, talkgroups and trunked systems | Your sign-in for a paid Premium account, and your own free [API key](https://www.radioreference.com/account/api/apply). Apply early, because each request is reviewed |
| QRZ.com | Names for call signs outside the US | Your sign-in, with a paid subscription that includes XML data |
| BrandMeister (licensed hams) | Ham DMR talkgroups over the internet | Your call sign, DMR ID, hotspot password and API key. First get a free DMR ID at [radioid.net](https://radioid.net/), then [register with BrandMeister](https://brandmeister.network/). Volunteers approve new accounts, which can take more than 48 hours |
| D-STAR reflectors (licensed hams) | D-STAR over the internet | Your call sign, registered for D-STAR. [Register here](https://regist.dstargateway.org/) |

These are separate companies with their own fees and rules. [Accounts](https://github.com/theferalgentleman/sdrscanner/wiki/Accounts) has more about each one.

## 5. Set a static address (recommended)

Your router may give the scanner another number one day. To keep it the same, make a DHCP reservation for the scanner in your router, using its MAC address. This is recommended but not required.

Run this on the scanner to see how:

```
sudo sdrscanner address
```

The steps differ by router. To find yours, search the web for "DHCP reservation" and your router's model.

## If something goes wrong

| Problem | Try this |
|---|---|
| The installer stopped | Paste the same line again. It carries on and keeps your data |
| `sdrscanner.local` isn't found | Use the number on your sheet, such as `https://192.168.1.50` |
| The browser says the connection isn't private | Do step 3 on that device |
| You lost the setup code | `sudo sdrscanner setup-code` |
| No SDR receiver is found | Try another USB port, without a hub |
| The Raspberry Pi is slow, or receivers drop out | Use the official power supply and its own cable |
| You want to see if everything is running | `sdrscanner status` |
| You want to see the address and the commands again | `sdrscanner info` |
| You forgot the Admin password | `sudo sdrscanner recover-admin` |

Still stuck? [Ask a question](https://github.com/theferalgentleman/sdrscanner/discussions/categories/q-a).

## Updating and removing

Update the scanner together with the rest of the system:

```
sudo apt update && sudo apt upgrade
```

Remove it with `sudo apt remove sdrscanner`. Your recordings and settings are kept.
