#!/bin/bash
# Daily backup of rhel-lab to the SSD labelled "backup", mounted on /backup.
# Each run makes one dated folder. Files that did not change are hard links
# to the previous backup, so they take no extra space.
# Must run as root, because it reads system files.
set -euo pipefail
umask 077

DEST=/backup
KEEP=14
LAB_USER=aetorius
SERVICES=(unifi prometheus grafana)

log() { echo "$(date '+%F %T')  $*"; }
user_ctl() { systemctl --user -M "${LAB_USER}@" "$@"; }

[ "$(id -u)" -eq 0 ] || { echo "Run this with sudo."; exit 1; }

# Safety: without the SSD we would fill the old disk instead.
mountpoint -q "$DEST" || { echo "$DEST is not mounted. Stopping."; exit 1; }
[ "$(findmnt -no LABEL "$DEST")" = backup ] || { echo "Wrong disk on $DEST. Stopping."; exit 1; }

# Safety: if root cannot reach the user services, they would look "stopped"
# and we would copy databases that are still being written to.
user_ctl show-environment >/dev/null || { echo "Cannot reach the services of $LAB_USER. Stopping."; exit 1; }

# Only one backup at a time.
exec 9>/run/rhel-lab-backup.lock
flock -n 9 || { echo "A backup is already running."; exit 1; }

# Always start the services again, even if the copy fails.
stopped=()
start_services() {
  if [ "${#stopped[@]}" -gt 0 ]; then
    log "Starting: ${stopped[*]}"
    user_ctl start "${stopped[@]}" || log "WARNING: a service did not start"
    stopped=()
  fi
}
trap start_services EXIT

list_backups() { find "$DEST" -mindepth 1 -maxdepth 1 -type d -name '20??-??-??_????' | sort; }

new="$DEST/$(date +%F_%H%M)"
work="$DEST/unfinished"
last="$(list_backups | tail -n 1)"
[ ! -e "$new" ] || { echo "$new already exists. Stopping."; exit 1; }
rm -rf --one-file-system "$work"
mkdir "$work"

# copy <source> <folder name> [extra rsync options]
copy() {
  local src=$1 name=$2 rc=0; shift 2
  local link=()
  if [ -n "$last" ]; then link=(--link-dest="$last/$name"); fi
  log "Copying $src"
  rsync -aAXHx --numeric-ids "${link[@]}" "$@" "$src" "$work/$name/" || rc=$?
  # 24 = a file disappeared during the copy. Normal on a running system.
  [ "$rc" -eq 0 ] || [ "$rc" -eq 24 ] || { log "rsync failed, code $rc"; exit "$rc"; }
}

# /home first, with the databases stopped, so the stop is as short as possible.
for s in "${SERVICES[@]}"; do
  if user_ctl is-active --quiet "$s"; then stopped+=("$s"); fi
done
if [ "${#stopped[@]}" -gt 0 ]; then
  log "Stopping: ${stopped[*]}"
  user_ctl stop "${stopped[@]}"
fi
copy /home/ home
start_services

# Skip the SSD's own folder. It has no SELinux label, and rsync fails on that.
copy / root --exclude="$DEST" --exclude='/tmp/*' --exclude='/var/tmp/*' --exclude='/var/cache/dnf/*'
copy /boot/ boot

# Only a complete backup gets a date as its name.
mv "$work" "$new"
sync
log "Backup complete: $new"

# Remove the oldest backups, keep the newest $KEEP.
list_backups | head -n "-$KEEP" | while IFS= read -r old; do
  log "Removing old backup: $old"
  rm -rf --one-file-system "$old"
done
df -h "$DEST"
