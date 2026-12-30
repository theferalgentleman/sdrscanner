# SDR Scanner

*Brought to you by KE4LPL*

**Hear the whole window, not one channel at a time.**

Start with one SDR receiver and scale from there. SDR Scanner turns a Raspberry Pi or a Linux PC into a scanner that decodes, records and replays what it hears. Plug in a speaker, or listen anywhere on your network with a browser.

**Limited only by your SDR receivers and the power of the computer that runs them.**

## Install it with one line

Paste this into a terminal on the Raspberry Pi or PC and press Enter:

```
curl -fsSL https://theferalgentleman.github.io/sdrscanner/install.sh | sudo bash
```

It works on a Raspberry Pi 4 with 64-bit Raspberry Pi OS (Debian 13), and on a 64-bit Intel or AMD computer with Debian 13 or Ubuntu 26.04. It asks up to four questions, then usually finishes in less than 10 minutes.

When it is done, open the scanner in a browser. A setup guide helps you plug in your SDR receivers and choose your first channels.

**New to this? Follow the [install steps](INSTALL.md)**, from an empty memory card to your first call.

<a href="architecture.jpg"><img src="architecture.jpg" width="100%" alt="How SDR Scanner works: SDR receivers sweep windows of channels, parallel decoders and a DVR queue turn them into calls, and every call can be recorded while selected groups play live"></a>

<a href="docs/img/dashboard-example.png"><img src="docs/img/dashboard-example.png" width="50%" alt="Example dashboard: sdr1 is receiving two analog calls at once, sdr2 a DMR call with the call sign looked up, sdr3 is scanning an HF group, and an internet group follows 20 DMR talkgroups, two of them active, and 4 D-STAR reflectors"></a>

*Example with made-up calls. Click the picture to see it full size.*

## What makes it different

A conventional scanner stops on one frequency at a time. An RTL-SDR receiver hears about 1.8 MHz at once, so SDR Scanner groups your channels into windows of that width and listens to everything in a window together.

| | Conventional scanner | SDR Scanner |
| --- | --- | --- |
| **Listens to** | One channel at a time | Every channel in the window |
| **Two calls at once** | You hear one | Both are decoded, and recorded if you want |
| **Programming** | Rigid: frequency, mode and tone set for every channel | Just a frequency. It detects the mode, the tones and even a station's CW ID |
| **Changing your mind** | One and done. To go back, you program it again | Undo any single change before you commit it. Nothing is saved until you do. Every save makes a backup, so you can roll back a whole group of changes later |
| **To cover more** | Buy another scanner | Add another SDR receiver |
| **After the call** | Gone, unless you recorded it | Saved, searchable and ready to replay |

Mode detection covers FM and digital voice. For AM, SSB, CW and NXDN channels, you pick the mode.

In one test, three SDR receivers on a Raspberry Pi 4 swept 270 frequencies in 2.4 seconds.

## What it does

- **Analog and digital, side by side.** FM, AM, SSB and CW, plus DMR, P25 Phase 1 and 2, System Fusion, D-STAR, NXDN, dPMR and M17. It follows P25 trunked systems too. Digital voice needs a separate program, which the installer can download and build for you. [It asks first](INSTALL.md#2-run-the-installer).
- **Shortwave and HF.** With an SDR receiver that reaches HF, such as the RTL-SDR Blog V4Lc, coverage starts at 0.5 MHz. Scan your HF calling channels, tune the shortwave and ham bands in AM, USB, LSB or CW, and check the guide for which broadcasts are on the air now.
- **Recordings you can search.** Find a call by time, channel, tone, talkgroup or call sign, then play or download it. You choose during the install whether sound is recorded at all.
- **Secure recordings.** Every recording gets a SHA-256 fingerprint, tracked with its details. Change the audio and the fingerprint no longer matches, so tampering shows.
- **Easy to program.** Pick channels near you from FCC licences and ham repeater lists. Add your own RadioReference Premium account (not included) for agencies and trunked systems.
- **Flexible setup.** You decide how to group channels, which SDR receivers each group uses, and whether each channel is played, recorded or both.
- **Who is talking.** Digital calls show talkgroups and radio IDs, and ham calls show call signs. A report charts who talks, where and when.
- **Tune by hand.** VFO mode gives you a live spectrum and waterfall, great for exploring a band or tracking down an unknown signal. Automatic identification gives its best guess at what you found.

There is more: self-setting squelch, weather alerts (never your only source of warnings), BrandMeister and D-STAR over the internet for licensed hams, a page made for phones, and an API. Call transcripts are coming later. See [all features](https://github.com/theferalgentleman/sdrscanner/wiki/Features) and [modes and bands](https://github.com/theferalgentleman/sdrscanner/wiki/Modes-and-bands).

It doesn't play encrypted calls or follow NXDN or IDAS trunking.

## What you need

- **A 64-bit computer.** The installer stops on 32-bit systems and on versions older than these:
    - Raspberry Pi 4 with 64-bit Raspberry Pi OS, based on Debian 13, and the official power supply
    - Intel or AMD computer with 64-bit Debian 13 or Ubuntu 26.04
- **One USB SDR receiver to start.** Tested so far: the Nooelec NESDR SMArt v5 and the RTL-SDR Blog V4Lc. Others with the same RTL2832U chip will likely work, and more will be tested in the future
- **An antenna** for the bands you want to hear
- **A home network.** Internet is only needed to install, to download channel lists and for online features such as call sign lookups

No account is needed to scan. See the [full list](https://github.com/theferalgentleman/sdrscanner/wiki/What-you-need) and [recommended hardware](https://theferalgentleman.github.io/sdrscanner/hardware.html).

SDR Scanner is made for your home network, so don't open it to the internet. Laws on listening to and recording radio calls differ from place to place, so check yours.

## Learn more

- [Install steps](INSTALL.md): from an empty memory card to your first call
- [Website](https://theferalgentleman.github.io/sdrscanner/): the short tour
- [Brochure](SDR-Scanner-brochure.pdf): ten pages, PDF
- [Wiki](https://github.com/theferalgentleman/sdrscanner/wiki): features, accounts, listening and installing
- [Privacy](https://github.com/theferalgentleman/sdrscanner/wiki/Privacy): what stays at home, and which services the scanner contacts
- [Questions](https://github.com/theferalgentleman/sdrscanner/wiki/Questions): short answers

## Request a feature or report a bug

- [Request a feature](https://github.com/theferalgentleman/sdrscanner/discussions/categories/ideas), or vote for one that somebody else asked for
- [Ask a question](https://github.com/theferalgentleman/sdrscanner/discussions/categories/q-a)
- [Report a bug](https://github.com/theferalgentleman/sdrscanner/issues/new/choose)

You need a free GitHub account. Everything you post is public, so leave out your address and passwords.

## About this repository

This is the public home of SDR Scanner: its documentation and its [downloads](https://github.com/theferalgentleman/sdrscanner/releases). The source code is not published here. The terms of use are in [LICENSE.md](LICENSE.md).

## Say thanks

SDR Scanner is free for personal use. If it earned a spot in your shack, buy me a cigar. If it replaced your $700 scanner, I won't turn down a box.

- Venmo: [@theferalgentleman](https://venmo.com/theferalgentleman)
- PayPal: [@theferalgentleman](https://paypal.me/theferalgentleman)

Totally optional. It unlocks nothing extra and isn't tax-deductible. Please write SDR Scanner in the payment note.
