#!/bin/bash
# install.sh - puts SDR Scanner on a Raspberry Pi 4 or a Debian or Ubuntu computer (installer SPEC 2 and 3).
#
#   curl -fsSL https://ADDRESS/install.sh | sudo bash
#   curl -fsSL https://ADDRESS/install.sh | sudo bash -s -- --without digital --name kitchen
#
#   --name NAME      the host name; then it does not ask
#   --record yes|no  record calls, or only list them without sound; then it does not ask
#   --record-new yes|no  with recording: also the channels that are added later (yes)
#   --with digital   downloads and builds digital voice (mbevocoder, DSD-FME); then it does not ask
#   --without PART   leaves a part out: time gps speaker digital hdradio pagers meter (again for each, or with commas)
#   --undo           takes away what this script installed; settings and recordings stay
#
# What it does, and only this: 1 looks at this computer, changing nothing  2 asks for the host name, whether
# to record, and whether to build digital voice; after that it needs nobody  3 adds the scanner's package
# source with its signing key and installs the package `sdrscanner` with apt  4 runs `sdrscanner setup`, which is in that package.
# Everything is in functions that the last line starts: a download that is cut off runs nothing. The signing key is in this file,
# so apt refuses a package that somebody changed on the way. Address, version and key are filled in by repo.js at a release.

ADDRESS='https://theferalgentleman.github.io/sdrscanner'
VERSION='1.0.0'
KEY='-----BEGIN PGP PUBLIC KEY BLOCK-----

mDMEazGzoRYJKwYBBAHaRw8BAQdAP/NsOMg/GOnZ0JzUJ5NyWaru0/MxFq/RaT3A
PSwpwt60FFNEUiBTY2FubmVyIHJlbGVhc2VziJAEExYKADgWIQQwkTpMPNn37fGV
m0hVXGn7Ov4ghAUCazGzoQIbAwULCQgHAgYVCgkICwIEFgIDAQIeAQIXgAAKCRBV
XGn7Ov4ghIdjAQCCMhuvm0zavwxqexE2RZnjz8kvpmR59WNUe+VBnmhISAEAjPtd
5+fU4PUs0e2rYZofwiRpRTrwl7HzvB+4VNe2HAs=
=nF6N
-----END PGP PUBLIC KEY BLOCK-----'

LOG=/var/log/sdrscanner-install.log
KEYRING=/etc/apt/keyrings/sdrscanner.asc
SOURCES=/etc/apt/sources.list.d/sdrscanner.sources
PIN=/etc/apt/preferences.d/sdrscanner
AUTO=/etc/apt/apt.conf.d/52sdrscanner
NEED_MB=4000

# scanner_from_folder: does this computer run the scanner from a folder of its own (a clone of the repository, or the old Pi's
# set-up), not from our package? Prints that folder and returns 0; returns 1 when not. Only looks.
# One text for all three places that must stop then: install.sh, the package's preinst, `sdrscanner setup`.
scanner_from_folder() {
  for u in sdrscanner-engine sdrscanner-netlisten sdrscanner-portal sdrscanner-hydration node-test sdr-recorder sdr-netlisten; do
    for d in /etc/systemd/system /run/systemd/system /usr/local/lib/systemd/system; do
      [ -e "$d/$u.service" ] || continue
      [ "$(readlink -f "$d/$u.service")" != /dev/null ] || continue
      w=$(sed -n 's/^WorkingDirectory=-*//p' "$d/$u.service" | tail -n 1)
      case "$w" in /usr/lib/sdrscanner/*) continue ;; esac
      printf '%s\n' "${w:-$d/$u.service}"; return 0
    done
  done
  for p in /proc/[0-9]*; do
    w=$(readlink "$p/cwd" 2>/dev/null) || continue
    case "$w" in
      /usr/lib/sdrscanner/*) ;;
      */apps/engine|*/apps/netlisten|*/apps/portal|*/apps/freq-hydration)
        case "$(readlink "$p/exe" 2>/dev/null)" in */node|*/nodejs) printf '%s\n' "$w"; return 0 ;; esac ;;
    esac
  done
  return 1
}

# ---- the screen and the log ----
colors() {
  if [ -t 1 ]; then B=$'\e[1m' G=$'\e[32m' R=$'\e[31m' Y=$'\e[33m' D=$'\e[2m' N=$'\e[0m'; else B='' G='' R='' Y='' D='' N=''; fi
}
to_log() { if [ "$LOGGING" = 1 ]; then printf '%s\n' "$1" >> "$LOG"; else EARLY="$EARLY$1"$'\n'; fi; }
say() { still; printf '%s\n' "$1"; to_log "$(printf '%s' "$1" | sed 's/\x1b\[[0-9;]*m//g')"; }
# row <label> <text> <result> <color>; wait_row shows it with "..." until the result is there (only on a screen)
row() {
  local t; still; t=$(printf '  %-18s%-44s' "$1" "$2")
  if [ -t 1 ]; then printf '\r%s%s%s%s\e[K\n' "$t" "$4" "$3" "$N"; else printf '%s%s\n' "$t" "$3"; fi
  to_log "$t$3"
}
# after 3 seconds the row shows the time that it runs, so that a long step does not look stuck
CLOCK=''
still() { if [ -n "$CLOCK" ]; then kill -9 "$CLOCK" 2>/dev/null; wait "$CLOCK" 2>/dev/null; CLOCK=''; fi; }
wait_row() {
  still; [ -t 1 ] || return 0
  printf '\r  %-18s%-44s%s...%s\e[K' "$1" "$2" "$D" "$N"
  ( trap - INT TERM HUP; n=0; while sleep 1 && kill -0 $$ 2>/dev/null; do n=$((n+1)); [ $n -lt 3 ] || printf '\r  %-18s%-44s%s%d:%02d%s\e[K' "$1" "$2" "$D" $((n/60)) $((n%60)) "$N"; done ) < /dev/null 2> /dev/null 4>&- 9>&- &
  CLOCK=$!
}
# nothing was changed so far: the reason, and what to do
refuse() { say ""; say "$R$1 Nothing was changed.$N"; if [ -n "${2:-}" ]; then say ""; say "$2"; fi; exit 1; }
# something was changed: which step, and how to go on or back
failed() {
  say ""; say "${R}The installation stopped at: $1$N"
  if [ -n "${2:-}" ]; then say ""; say "$2"; fi
  say ""
  say "  To carry on, paste the same line again. What is done already is kept."
  say "  To take it away again:  curl -fsSL $ADDRESS/install.sh | sudo bash -s -- --undo"
  say "  What happened is in $LOG"
  exit 1
}
start_log() {
  # /var/log belongs to root; a link there is not followed
  if [ -L "$LOG" ] || { [ -e "$LOG" ] && [ ! -f "$LOG" ]; }; then rm -f "$LOG"; fi
  if [ ! -e "$LOG" ]; then ( umask 077; : > "$LOG" ); fi
  chmod 0600 "$LOG"
  LOGGING=1
  printf '\n==== %s  install.sh %s\n%s' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$VERSION" "$EARLY" >> "$LOG"
}

# how_long: the same words as TIME in command/info.js (Bryan, 2026-12-26; measured: 6 minutes 13 seconds on a Raspberry Pi 4)
how_long() {
  say "Installing should take less than 10 minutes."
  say "After that comes a second part, in your browser: downloading and filling"
  say "the databases, and setting up the programming. How long that takes depends"
  say "on your internet speed and, on a Raspberry Pi, on the speed of the memory"
  say "card."
}

# ---- 1. what is this computer ----
os_value() { sed -n "s/^$1=//p" /etc/os-release 2>/dev/null | head -n 1 | tr -d '"'; }
installed() { [ "$(dpkg-query -W -f '${db:Status-Status}' sdrscanner 2>/dev/null)" = installed ]; }

too_old() {
  if [ "$PI" = 1 ]; then
    refuse "This system is too old for the scanner." "  The scanner needs a 64-bit system with Debian 13.
  With Raspberry Pi Imager, write this to the card:
    ${B}Raspberry Pi OS Lite (64-bit)$N

  Writing it erases the card. Copy off anything you want to keep first."
  fi
  refuse "This system is too old for the scanner." "  The scanner needs a 64-bit system with Debian 13 or Ubuntu 26.04."
}
check_system() {
  local arch id ver name model bits
  arch=$(dpkg --print-architecture 2>/dev/null); id=$(os_value ID); ver=$(os_value VERSION_ID); name=$(os_value NAME)
  model=$(cat /proc/device-tree/model 2>/dev/null | tr -d '\0')
  case "$model" in 'Raspberry Pi'*) PI=1 ;; esac
  case "$arch" in amd64|arm64) bits=64-bit ;; '') bits='' ;; *) bits=32-bit ;; esac
  case "$model/$arch" in
    'Raspberry Pi 4'*|'Raspberry Pi Compute Module 4'*) row 'Runs on' 'Raspberry Pi 4' ok "$G" ;;
    'Raspberry Pi 5'*|'Raspberry Pi Compute Module 5'*) row 'Runs on' 'Raspberry Pi 5, tested less than the 4' ok "$G" ;;
    'Raspberry Pi'*) row 'Runs on' "${model:0:42}" no "$R"; refuse "This Raspberry Pi is too old for the scanner." "  The scanner needs a Raspberry Pi 4 or 5, or a 64-bit Intel or AMD computer." ;;
    */amd64) row 'Runs on' 'Computer, 64-bit Intel or AMD' ok "$G" ;;
    */i386) row 'Runs on' 'Computer, 32-bit system' no "$R"; too_old ;;
    *) row 'Runs on' "another kind of computer (${arch:-unknown})" no "$R"; refuse "The scanner does not run on this kind of computer." "  The scanner needs a Raspberry Pi 4 or 5, or a 64-bit Intel or AMD computer." ;;
  esac
  case "$id" in debian) name=Debian ;; ubuntu) name=Ubuntu ;; raspbian) name='Raspberry Pi OS' ;; '') name='unknown system' ;; esac
  name="${name:0:24} ${ver:0:8}"; name="${name% }${bits:+, $bits}"
  case "$bits/$id/$ver" in
    64-bit/debian/13|64-bit/ubuntu/26.04) ;;
    32-bit/*|*/debian/[0-9]|*/debian/1[0-2]|*/raspbian/*|*/ubuntu/1*|*/ubuntu/2[0-5].*) row System "$name" no "$R"; too_old ;;
    *) row System "$name" no "$R"; refuse "The scanner has not been tested on this system." "  The scanner needs a 64-bit system with Debian 13 or Ubuntu 26.04." ;;
  esac
  row System "$name" ok "$G"
  if [ ! -d /run/systemd/system ] || systemd-detect-virt --quiet --container 2>/dev/null; then
    refuse "This is a container, or a system without systemd." "  The scanner needs a whole computer or a virtual machine: it uses USB, sound and the clock."
  fi
}
check_disk() {
  local mem free f d
  mem=$(awk '/^MemTotal:/ {n=int($2/1048576+0.5); print (n<1?1:n)}' /proc/meminfo)
  free=999999999
  for d in /usr /var; do f=$(df -Pm "$d" 2>/dev/null | awk 'NR==2 {print $4}'); if [ -n "$f" ] && [ "$f" -lt "$free" ]; then free=$f; fi; done
  if [ "$free" -lt "$NEED_MB" ]; then
    row 'Memory and disk' "$mem GB memory, $free MB free" no "$R"
    refuse "There is not enough free disk space." "  The scanner needs $((NEED_MB / 1000)) GB free to install, and more for recordings."
  fi
  row 'Memory and disk' "$mem GB memory, $((free / 1000)) GB free" ok "$G"
}
fetch() { curl -fsS --proto "$PROTO" --max-redirs 5 --proto-redir "$PROTO" --connect-timeout 15 -m 60 -A sdrscanner-install "$@"; }
check_internet() {
  local arch code; arch=$(dpkg --print-architecture)
  wait_row Internet ''
  code=$(fetch -o /dev/null -w '%{http_code}' "$ADDRESS/apt/dists/stable/main/binary-$arch/Packages" 2>/dev/null)
  case "$code" in
    200) row Internet working ok "$G" ;;
    404) row Internet working ok "$G"; refuse "There is no version of the scanner for this kind of computer yet ($arch)." ;;
    *) row Internet 'the download address does not answer' no "$R"
       refuse "The scanner cannot be downloaded now." "  Is this computer connected to the internet? When it is, paste the same line again." ;;
  esac
}
# port_user <port>: the name of the program that listens on it, or nothing. Our own services do not count.
port_user() {
  local l pid
  l=$(ss -Hltnp "sport = :$1" 2>/dev/null | head -n 1); [ -n "$l" ] || return 0
  pid=$(printf '%s' "$l" | sed -n 's/.*pid=\([0-9]*\).*/\1/p')
  case "$(readlink "/proc/${pid:-x}/exe" 2>/dev/null)" in /usr/lib/sdrscanner/*) return 0 ;; esac
  l=$(printf '%s' "$l" | sed -n 's/.*users:(("\([A-Za-z0-9._+-]*\)".*/\1/p')
  printf '%s' "${l:-another program}"
}
check_ports() {
  local p who
  for p in 443 80; do
    who=$(port_user $p); [ -n "$who" ] || continue
    row 'Ports 80 and 443' "port $p is used by $who" no "$R"
    [ "$who" != 'another program' ] || refuse "Another web server is running here." "  The scanner needs ports 80 and 443 for its own web pages, and port $p is in use."
    refuse "Another web server is running here." "  The scanner needs ports 80 and 443 for its own web pages, and
  $B$who$N is using $p.

  If you don't need $who:   sudo systemctl disable --now $who
  If you do need it:           install the scanner on another computer

  Then paste the same line again."
  done
  row 'Ports 80 and 443' free ok "$G"
  for p in 8654 8657 61652; do
    who=$(port_user $p)
    [ -z "$who" ] || refuse "Port $p is in use." "  The scanner needs it, and $who is using it. Stop that program, then paste the same line again."
  done
}
# sets IP: the address used for the internet. Nothing is contacted: `ip` only says which way it would go
check_address() {
  local dev
  IP=''; dev=$(ip -4 route get 192.0.2.1 2>/dev/null | sed -n 's/.* dev \([^ ]*\).*/\1/p' | head -n 1)
  IP=$(ip -4 route get 192.0.2.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -n 1)
  [ -n "$IP" ] || { row Address 'none yet' note "$Y"; return 0; }
  if ip -4 -o address show dev "$dev" 2>/dev/null | grep -F " $IP/" | grep -qw dynamic; then
    row Address "$IP, from your router" note "$Y"
    say ""
    say "  ${Y}NOTE$N  Your router gave this computer its number, $IP,"
    say "        and may give it another one later. Then you would not find the"
    say "        scanner at the number you know. You can tell your router to always"
    say "        give it the same one. Routers call that \"address reservation\" or"
    say "        \"DHCP reservation\". You don't have to do anything now. After the"
    say "        installation, this shows you how:"
    say "          sudo sdrscanner address"
  else row Address "$IP, fixed on this computer" ok "$G"; fi
}

# ---- 2. the host name ----
good_name() { [[ "$1" =~ ^[a-z0-9]([a-z0-9-]{0,13}[a-z0-9])?$ ]] && ! [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" != localhost ]; }
# taken <name>: the address of another device on this network that answers to name.local, or nothing (one question, 2 seconds)
taken() {
  local a; a=$(perl -MSocket -e '
    my $n = shift; socket(my $s, PF_INET, SOCK_DGRAM, 17) or exit; bind($s, sockaddr_in(0, INADDR_ANY)) or exit;
    my $q = pack("n6", 0, 0, 1, 0, 0, 0) . pack("C/a*C/a*C", $n, "local", 0) . pack("nn", 1, 1);
    for my $try (1, 2) {
      send($s, $q, 0, sockaddr_in(5353, inet_aton("224.0.0.251")));
      my $end = time + 1; my $r = "";
      while (time <= $end) {
        vec($r, fileno($s), 1) = 1; next unless select($r, undef, undef, 0.5) > 0;
        recv($s, my $m, 2000, 0); next if length($m) < 12; my ($f, $c) = (unpack("n6", $m))[1, 3]; next unless $f & 0x8000 and $c;
        next unless index(lc $m, pack("C/a*C/a*C", $n, "local", 0)) == 12 or index(lc $m, pack("C/a*", $n)) >= 12;
        if ($m =~ /\x00\x01[\x00\x80]\x01.{4}\x00\x04(.{4})/s) { print inet_ntoa($1); exit }
      }
    }' "$1" 2>/dev/null)
  [ -n "$a" ] || return 0
  if ip -4 -o address show 2>/dev/null | grep -qF " $a/"; then return 0; fi
  printf '%s' "$a"
}
name_rule() { say "${Y}  Use at most 15 small letters, digits and hyphens. No hyphen first or last,"; say "  and not digits only.$N"; say ""; }
# sets NAME ('' = keep) and ANSWERED
ask_name() {
  local now new other='' by='' n a tty ok=1
  now=$(hostname 2>/dev/null); now=${now%%.*}; NAME=''; ANSWERED=0
  if [ -n "$WANT_NAME" ]; then
    a=$(taken "$WANT_NAME")
    if [ -n "$a" ] && [ "$WANT_NAME" != "$now" ]; then refuse "Another device already uses \"$WANT_NAME\": $a."; fi
    NAME=$WANT_NAME; ANSWERED=1; say "  Host name: $NAME"; return 0
  fi
  good_name "${now,,}" || ok=0                 # root's jobs refuse a longer one: then it cannot stay
  if [ $ok = 1 ] && [ -e /etc/sdrscanner/name.json ]; then say "  Host name: $now"; return 0; fi
  tty=$KEYS
  if [ $tty = 0 ] && [ $ok = 0 ]; then refuse "The host name $now cannot be used for the scanner." "  Choose one: put  -s -- --name NAME  behind the word bash in the line."; fi
  if [ $tty = 0 ]; then say "  Host name: $now, kept. To change it later:  sudo sdrscanner name"; return 0; fi
  new=sdrscanner
  if [ "$now" != "$new" ]; then
    other=$(taken $new)
    if [ -n "$other" ]; then by=$other; for n in 2 3 4 5 6 7 8 9; do new=sdrscanner$n; [ "$new" != "$now" ] || break; [ -n "$(taken $new)" ] || break; done; fi
  fi
  say "  Host name now:          $B$now$N"
  if [ "$new" != "$now" ]; then say "  Suggested name:         $B$new$N"; else say "  That is the suggested name."; fi
  if [ -n "$by" ]; then say "  $Y(another device already uses \"sdrscanner\": $by)$N"; fi
  say ""
  say "  The host name is how you find the scanner. On any phone or computer on"
  say "  your network you open"
  say "      https://$new.local"
  say "  and don't have to remember a number like ${IP:-192.168.1.50}."
  say ""
  say "  Your router shows this name in its list of devices, and it is written in"
  if [ $ok = 1 ]; then
    say "  the scanner's certificate. If other devices already find this computer"
    say "  by the name $now, keep it."
  else
    say "  the scanner's certificate. The name $now cannot stay:"
    say "  a name has at most 15 small letters, digits and hyphens."
  fi
  say ""
  if [ "$new" != "$now" ]; then say "    ${B}Y$N          change it to $new"; fi
  say "    ${B}a name$N     use your own name instead"
  if [ $ok = 1 ]; then say "    ${B}Enter$N      keep $now"; fi
  say ""
  say "  You can change it later:  sudo sdrscanner name"
  say ""
  while :; do
    printf '  Y, a name, or Enter: ' >&4
    IFS= read -r -u 4 a || { KEYS=0; say ""; say "  Host name: $now, kept. To change it later:  sudo sdrscanner name"; return 0; }
    a=${a//[$' \t\r']/}
    case "$a" in '') if [ $ok = 1 ]; then NAME=$now; else NAME=$new; fi ;; y|Y|yes|Yes|YES) NAME=$new ;; *) NAME=$a ;; esac
    if [ $ok = 1 ] && [ "$NAME" = "$now" ]; then break; fi
    if ! good_name "$NAME"; then name_rule; continue; fi
    other=$(taken "$NAME")
    if [ -n "$other" ]; then say "${Y}  Another device already uses \"$NAME\": $other.$N"; say ""; continue; fi
    break
  done
  ANSWERED=1; to_log "  Host name chosen: $NAME"
}

# ---- record? digital voice? ----
# What was answered before is in setup.json, also after --undo: then it is not asked again. The words are the same as RECORDING,
# NEW_CHANNELS and DIGITAL in command/info.js, which asks them where the package is there already (Bryan, 2026-12-26); a test compares them.
answered() { [ -s /etc/sdrscanner/setup.json ] && perl -0777 -ne "exit(/\"$1\"\s*:\s*$2/ ? 0 : 1)" /etc/sdrscanner/setup.json 2>/dev/null; }
about_recording() {
  say "  NOTICE: Before you turn recording on, check whether there are"
  say "  restrictions on recording radio audio where you live."
  say ""
  say "  Yes  Active calls are recorded, with their details: who, when, how"
  say "       long, and on which channel."
  say ""
  say "  No   Only the details of active calls are kept, not the sound. A"
  say "       weather alert (NOAA) still keeps its sound."
  say ""
  say "  You can change this later with a command on this computer:"
  say "    sudo sdrscanner recording"
}
about_new_channels() {
  say "  When you program a channel, should recording be on by default? You can"
  say "  still turn it on or off for each channel, and change the default later"
  say "  in Settings > Recordings."
}
# yes_no <question>: Enter is yes. Sets YES to yes or no; fails when the keyboard is gone
yes_no() {
  local a
  while :; do
    printf '  %s Y or N (Enter = yes): ' "$1" >&4
    IFS= read -r -u 4 a || { KEYS=0; say ""; return 1; }
    case "${a//[$' \t\r']/}" in ''|y|Y|yes|Yes|YES) YES=yes ;; n|N|no|No|NO) YES=no ;; *) say "$Y  Type Y or N.$N"; continue ;; esac
    return 0
  done
}
# sets RECORD: yes, no, or '' (nobody said: the scanner stays as it is, which is yes on a new one), and RECORD_NEW for the channels that
# are added. An answer that is there already stays, whatever the options say: only `sdrscanner recording` changes it (setup.js says so)
ask_record() {
  if [ -e /etc/sdrscanner/recording.json ] || answered recording '(true|false)' || answered record '(true|false)'; then say "  Record the calls: as it is set now"; return 0; fi
  if [ -n "$RECORD" ]; then say "  Record the calls: $RECORD"; return 0; fi
  if [ $KEYS = 1 ]; then
    about_recording; say ""
    if yes_no 'Turn recording on?'; then
      RECORD=$YES; to_log "  Record the calls: $RECORD"
      if [ $RECORD = yes ] && [ -z "$RECORD_NEW" ]; then say ""; about_new_channels; say ""; if yes_no 'Record new channels by default?'; then RECORD_NEW=$YES; to_log "  Record new channels: $RECORD_NEW"; fi; fi
      return 0
    fi
  fi
  say "  Record the calls: yes. To change it later:  sudo sdrscanner recording"
}
# Nobody here knows whether a patent applies: don't write that one does, or does not, or that something is allowed
about_digital() {
  say "  mbevocoder is not distributed with this installer. Would you like me to"
  say "  download it and build it for you now, to enable DMR and D-STAR?"
  say ""
  say "  mbevocoder is a free program that turns the speech of digital radios"
  say "  back into sound. P25, NXDN, YSF and other digital modes need it too. It"
  say "  is built together with DSD-FME, a program of others that reads digital"
  say "  radio signals. Both belong to their makers. The method mbevocoder uses"
  say "  (AMBE) may be covered by patents, and the rules differ by country."
  say "    https://github.com/srcejon/mbevocoder"
  say ""
  say "  Everything else works without it. You can change your mind later:"
  say "    sudo sdrscanner add digital       (or: remove digital)"
}
# sets DIGITAL: yes or no. Only a yes, typed or as an option, downloads it: no default, and no without a keyboard
ask_digital() {
  local a
  case " $WITHOUT " in *' digital '*) DIGITAL=no; say "  Digital voice: left out. To add it later:  sudo sdrscanner add digital"; return 0 ;; esac
  if [ "$DIGITAL" = yes ] || answered with '\[[^\]]*"digital"'; then DIGITAL=yes; say "  Digital voice: mbevocoder is downloaded and built on this computer"; return 0; fi
  if ! answered without '\[[^\]]*"digital"' && [ $KEYS = 1 ]; then
    about_digital; say ""
    while :; do
      printf '  Download and build mbevocoder? Y or N: ' >&4
      IFS= read -r -u 4 a || { KEYS=0; say ""; break; }
      case "${a//[$' \t\r']/}" in y|Y|yes|Yes|YES) DIGITAL=yes ;; n|N|no|No|NO) DIGITAL=no ;; *) say "$Y  Type Y or N.$N"; continue ;; esac
      to_log "  Digital voice: $DIGITAL"; break
    done
  fi
  if [ "$DIGITAL" != yes ]; then
    WITHOUT="$WITHOUT digital"
    [ "$DIGITAL" = no ] || { say "  Digital voice: left out. mbevocoder is not distributed with this"; say "  installer. To add it later:  sudo sdrscanner add digital"; }
    DIGITAL=no
  fi
}

# ---- 3. the package ----
# made_by_others: the main programs of other makers that come with the scanner, before they are put on (Bryan, 2026-12-26). What
# was left out is not named; small helpers are "a few small ones". The names of all are in the package and in the log.
made_by_others() {
  local without=" $WITHOUT "
  one() { case "$without" in *" $1 "*) ;; *) say "$(printf '    %-22s%s' "$2" "$3")" ;; esac; }
  say "  The scanner works with free programs made by others. They are added now:"
  one time    chrony          'keeps the clock right, from time servers (NTP)'
  one gps     gpsd            'reads a GPS receiver, if you have one'
  one always  ffmpeg          'makes the sound files'
  one digital 'DSD-FME, mbevocoder' 'digital voice, built on this computer'
  one hdradio nrsc5           'HD Radio, built on this computer'
  say "  and a few small ones. They belong to their makers, each with its own"
  say "  licence."
  case "$without" in *' time '*) ;; *) say "  chrony takes the place of any time program that is here now." ;; esac
  say ""
}
apt_get() { DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l LC_ALL=C.UTF-8 apt-get -q -o DPkg::Lock::Timeout=600 -o Dpkg::Use-Pty=0 -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold "$@" < /dev/null >> "$LOG" 2>&1; }
write() { ( umask 022; printf '%s\n' "$2" > "$1.new" && chmod 0644 "$1.new" && mv -f "$1.new" "$1" ); }
drop_source() { rm -f "$KEYRING" "$SOURCES" "$PIN" "$KEYRING.new" "$SOURCES.new" "$PIN.new" "$AUTO" "$AUTO.new" /etc/apt/preferences.d/00sdrscanner-skip; }
add_source() {
  local new=1; [ ! -e "$SOURCES" ] || new=0
  wait_row 'Package source' ''
  { install -d -m 0755 /etc/apt/keyrings && write "$KEYRING" "$KEY" && write "$SOURCES" "Types: deb
URIs: $ADDRESS/apt
Suites: stable
Components: main
Architectures: $(dpkg --print-architecture)
Signed-By: $KEYRING" && write "$PIN" "# this source may only bring the scanner, nothing else of this computer
Package: *
Pin: release o=SDR Scanner
Pin-Priority: -1

Package: sdrscanner
Pin: release o=SDR Scanner
Pin-Priority: 500" && write "$AUTO" "// the scanner is updated when its owner runs apt upgrade, never by itself at night
Unattended-Upgrade::Package-Blacklist { \"^sdrscanner$\"; };"; } >> "$LOG" 2>&1 || failed 'Package source' '  A file in /etc/apt could not be written. Is the disk full?'
  # only our own source, and strictly: a wrong signature stops here
  if ! apt_get update -o Dir::Etc::sourcelist="$SOURCES" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0 -o APT::Update::Error-Mode=any; then
    row 'Package source' 'refused: not signed with our key, or cut off' no "$R"
    if [ $new = 1 ]; then drop_source; say ""; say "  It was taken out again."; fi
    failed 'Package source' "  apt did not accept the scanner's package source. If this happens again,
  don't install it: somebody may have changed the files."
  fi
  row 'Package source' 'added, with its signing key' ok "$G"
}
install_package() {
  local plan gone
  wait_row 'SDR Scanner' downloading
  # finish what a power cut left half done, but only when that was ours
  if dpkg-query -W -f '${db:Status-Status}\n' 2>/dev/null | grep -qE '^(half-|unpacked|triggers-)' || [ -n "$(ls -A /var/lib/dpkg/updates 2>/dev/null)" ]; then
    if [ "$RESUMED" = 1 ]; then DEBIAN_FRONTEND=noninteractive dpkg --configure -a --force-confdef --force-confold < /dev/null >> "$LOG" 2>&1 || apt_get -f -y install || true
    else failed 'SDR Scanner' "  Another program on this computer is only half installed. First run:
    sudo dpkg --configure -a"; fi
  fi
  # the system's own lists: a source of somebody else that does not answer is no reason to stop
  apt_get update || to_log '  (some other package sources did not answer)'
  # look before installing: apt must not take other programs away. Only the clock's own program is replaced, by chrony.
  plan=$(LC_ALL=C apt-get -s -y -o DPkg::Lock::Timeout=600 install sdrscanner 2>> "$LOG") || { printf '%s\n' "$plan" >> "$LOG"; row 'SDR Scanner' 'something it needs cannot be installed' no "$R"; failed 'SDR Scanner' "  The package system says why, in the log."; }
  gone=$(printf '%s\n' "$plan" | sed -n 's/^Remv \([^ ]*\).*/\1/p' | grep -vxE 'systemd-timesyncd|ntpsec|ntp|openntpd' | tr '\n' ' ')
  if [ -n "$gone" ]; then row 'SDR Scanner' 'other programs would be taken away' no "$R"; failed 'SDR Scanner' "  Installing it would remove: $gone
  The installer does not do that."; fi
  apt_get -y install sdrscanner || { row 'SDR Scanner' 'the installation did not finish' no "$R"; failed 'SDR Scanner'; }
  installed || failed 'SDR Scanner'
  row 'SDR Scanner' "$(dpkg-query -W -f '${Version}' sdrscanner), with its own Node.js" ok "$G"
}

# ---- taking it away ----
undo() {
  say ""; say "${B}Taking SDR Scanner away$N"
  if W=$(scanner_from_folder); then refuse "The scanner runs on this computer from $W, not from the package."; fi
  start_log
  if dpkg-query -W -f '${db:Status-Status}\n' sdrscanner 2>/dev/null | grep -qvE '^(not-installed|config-files)$'; then
    apt_get -y remove sdrscanner || { say "  apt could not remove it. The reason is in $LOG"; exit 1; }
  fi
  drop_source
  say "  The programs, the package source and its key are gone."
  say "  Still here: your settings (/etc/sdrscanner), your recordings and lists"
  say "  (/var/lib/sdrscanner), the host name, and programs like ffmpeg that apt"
  say "  installed for it:  sudo apt autoremove  takes those away."
  exit 0
}

main() {
  set -u; umask 022
  PATH=/usr/sbin:/usr/bin:/sbin:/bin; export PATH; unset IFS CDPATH ENV BASH_ENV
  LOGGING=0 EARLY='' PI=0 WANT_NAME='' WITHOUT='' UNDO=0 IP='' RESUMED=0 NAME='' ANSWERED=0 RECORD='' RECORD_NEW='' DIGITAL='' KEYS=1 p=''
  colors
  while [ $# -gt 0 ]; do
    case "$1" in
      --name) WANT_NAME=${2:-}; good_name "$WANT_NAME" || { name_rule; exit 2; }; shift 2 ;;
      --without) [ $# -gt 1 ] || { echo '--without needs the name of a part' >&2; exit 2; }
        for p in ${2//,/ }; do case "$p" in time|gps|speaker|digital|hdradio|pagers|meter|wifi) WITHOUT="$WITHOUT $p" ;; *) echo 'There is no such part. The parts: time gps speaker digital hdradio pagers meter' >&2; exit 2 ;; esac; done; shift 2 ;;
      --with) [ "${2:-}" = digital ] || { echo '--with is for one part: digital' >&2; exit 2; }; DIGITAL=yes; shift 2 ;;
      --record) case "${2:-}" in yes|no) RECORD=$2 ;; *) echo '--record needs yes or no' >&2; exit 2 ;; esac; shift 2 ;;
      --record-new) case "${2:-}" in yes|no) RECORD_NEW=$2 ;; *) echo '--record-new needs yes or no' >&2; exit 2 ;; esac; shift 2 ;;
      --undo) UNDO=1; shift ;;
      *) echo 'Use: install.sh [--name NAME] [--record yes|no] [--record-new yes|no] [--with digital] [--without PART] [--undo]' >&2; exit 2 ;;
    esac
  done
  case "$DIGITAL $WITHOUT " in yes*' digital '*) echo 'digital: with it or without it? Use only one of the two.' >&2; exit 2 ;; esac
  case "$RECORD/$RECORD_NEW" in no/yes) echo '--record no: then nothing is recorded, also not of new channels' >&2; exit 2 ;; esac
  if [ "$(id -u)" != 0 ]; then echo "This needs sudo:  curl -fsSL $ADDRESS/install.sh | sudo bash" >&2; exit 3; fi
  if [ $UNDO = 1 ]; then undo; fi
  case "$ADDRESS" in https://*) PROTO='=https' ;; http://*) PROTO='=http,https' ;; *) echo 'This copy of the installer has no address in it: get it from the scanner'"'"'s page.' >&2; exit 1 ;; esac
  case "$KEY" in *'BEGIN PGP PUBLIC KEY BLOCK'*) ;; *) echo 'This copy of the installer has no signing key in it: get it from the scanner'"'"'s page.' >&2; exit 1 ;; esac

  say ""; say "${B}SDR SCANNER INSTALLER $VERSION$N"
  if W=$(scanner_from_folder); then
    refuse "The scanner already runs on this computer from a folder of its own." "  Folder: $W
  This installer is for a computer without a scanner. It would put a second
  one over the first."
  fi
  [ ! -f "$LOG" ] || RESUMED=1
  if installed; then
    exec 9> /run/sdrscanner-install.lock; flock -n 9 || refuse 'The installer is already running in another window.'
    start_log
    set -- setup --again; [ -z "$WANT_NAME" ] || set -- "$@" --name "$WANT_NAME"; for p in $WITHOUT; do set -- "$@" --without "$p"; done
    [ "$DIGITAL" != yes ] || set -- "$@" --with digital; [ -z "$RECORD" ] || set -- "$@" --record "$RECORD"; [ -z "$RECORD_NEW" ] || set -- "$@" --record-new "$RECORD_NEW"
    sdrscanner "$@" 9>&-; exit $?
  fi
  how_long
  say ""; say "${D}Nothing on this computer is changed until the checks are done.$N"; say ""
  say "${B}1 of 4  Checking this computer$N"
  check_system; check_disk; check_internet; check_ports; check_address
  exec 9> /run/sdrscanner-install.lock; flock -n 9 || refuse 'The installer is already running in another window.'

  { exec 4<>/dev/tty; } 2>/dev/null || KEYS=0
  say ""; say "${B}2 of 4  Your choices$N"
  say ""; say "${B}  Host name$N"; ask_name
  say ""; say "${B}  Recording$N"; ask_record
  say ""; say "${B}  Digital voice (DMR, D-STAR and others)$N"; ask_digital
  if [ $KEYS = 1 ]; then say ""; say "  That was all. The rest goes by itself."; fi

  start_log
  trap 'say ""; failed "it was interrupted"' INT TERM HUP
  say ""; say "${B}3 of 4  Installing$N"
  made_by_others
  add_source; install_package
  set -- setup --from-installer
  if [ $ANSWERED = 1 ]; then set -- "$@" --name "$NAME"; else set -- "$@" --no-question; fi
  for p in $WITHOUT; do set -- "$@" --without "$p"; done
  [ $DIGITAL = no ] || set -- "$@" --with digital; [ -z "$RECORD" ] || set -- "$@" --record "$RECORD"; [ -z "$RECORD_NEW" ] || set -- "$@" --record-new "$RECORD_NEW"
  trap - INT TERM HUP
  if ! sdrscanner "$@" 9>&-; then
    say ""; say "  To carry on, paste the same line again, or:  sudo sdrscanner setup"
    say "  What happened is in $LOG"; exit 1
  fi
  exit 0
}
# in braces: a file that ends in the middle of this line runs nothing either
{ main "$@"; exit $?; }
