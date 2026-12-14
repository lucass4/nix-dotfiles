# One attempt per launch. Let launchd retry if the PIA daemon is still starting.
set -eu
pia='/Applications/Private Internet Access.app/Contents/MacOS/piactl'
settings=/Library/Preferences/com.privateinternetaccess.vpn/settings.json
[ -x "$pia" ] || exit 1
# The CLI cannot set Advanced Kill Switch. Do not silently accept split routing.
for pair in killswitch:on blockIPv6:true allowLAN:true splitTunnelEnabled:false portForward:false overrideDNS:pia; do
  if [ "$(/usr/bin/plutil -extract "${pair%:*}" raw "$settings")" != "${pair#*:}" ]; then
    /usr/bin/logger -t media-server-pia "Review PIA setting: ${pair%:*}"
    exit 1
  fi
done
"$pia" background enable
case "$("$pia" get connectionstate)" in
  Connected) exit 0 ;;
  Disconnected) "$pia" connect ;;
esac
for attempt in {1..10}; do
  /bin/sleep 3
  if [ "$("$pia" get connectionstate)" = Connected ]; then exit 0; fi
done
exit 1
