#!/bin/bash
# Runs INSIDE the guest as root (vagrant ssh + sudo), AFTER a
# themed boot. Collects the timing evidence for the plan's
# slice-D measurement: when the drawable surface exists vs
# when plymouthd shows its first frame, plus the update-status
# traffic the theme actually received.
echo "== systemd-analyze =="
systemd-analyze 2>/dev/null | head -3
echo "== kernel: drm/fb registration times =="
dmesg | grep -E "vmwgfx|fb0|framebuffer|Initialized" | head -8
echo "== plymouth debug log: display + splash lines =="
grep -E "create_pixel_display|adding.*display|show splash|device is initialized|drm.*driver|renderer.*backend" /var/log/plymouth-debug.log 2>/dev/null | head -14
echo "== plymouth debug log: first + last timestamps =="
head -2 /var/log/plymouth-debug.log 2>/dev/null
tail -2 /var/log/plymouth-debug.log 2>/dev/null
echo "== update-status traffic sample (what systemd sent) =="
grep -oE "update status[^,]*" /var/log/plymouth-debug.log 2>/dev/null | head -5
grep -c "on_update_status\|update_status" /var/log/plymouth-debug.log 2>/dev/null || true
echo "== journal: plymouth units =="
journalctl -b -o short-monotonic --no-pager -u plymouth-start.service -u plymouth-quit.service 2>/dev/null | grep -E "Starting|Started|Finished" | head -6
echo FACTS_DONE
