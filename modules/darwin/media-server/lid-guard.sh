# Run as root under launchd. An optional positive duration bounds a local trial.
set -eu
export LC_ALL=C
duration=${1:-0}
start=$(/bin/date +%s)
restore() {
  /usr/bin/pmset -a disablesleep 0
}
trap restore EXIT
trap 'exit 0' HUP INT TERM
state=unknown
while :; do
  now=$(/bin/date +%s)
  if [ "$duration" -gt 0 ] && { [ "$now" -lt "$start" ] || [ "$now" -ge "$((start + duration))" ]; }; then
    break
  fi
  desired=0
  if power=$(/usr/bin/pmset -g batt) && [ "${power%%$'\n'*}" = "Now drawing from 'AC Power'" ]; then
    desired=1
  fi
  if [ "$state" != "$desired" ]; then
    /usr/bin/pmset -a disablesleep "$desired"
    state=$desired
  fi
  if [ "$duration" -gt 0 ]; then
    [ "$state" = 1 ] || break
    if ! /usr/sbin/ioreg -r -c IOPMrootDomain | /usr/bin/grep -q '"SleepDisabled" = Yes'; then
      echo "Sleep override lost, ending trial" >&2
      exit 1
    fi
    echo "$now"
    /usr/sbin/ioreg -r -c IOPMrootDomain | /usr/bin/grep -E '"(SleepDisabled|AppleClamshellState)"'
  fi
  /bin/sleep 3
done
