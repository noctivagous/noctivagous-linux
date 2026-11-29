# NCT boot experience - RIG STAGING BUNDLE

Status: **STAGING** (built 2026-11-27, build machine).
Repo: branch feat/boot-experience-staging, src/core/boot/.
Plan: src/plans/BOOT-EXPERIENCE.md (decisions D1-D7).

## Already on the rig (not in this bundle)

Slices A+B are DONE and seat-proven (build logs 40+41):
the guest seat already runs the ThorVG labwc fork via the
nct-labwc 0.8.3-nct1 deb + rebuilt foundation deb, staged
in the rig clone by the compositor chat. Nothing here
replaces or reinstalls them.

## In this bundle

| Piece | State | Rig step |
|---|---|---|
| plymouth-theme-nct/ | Slice C, staging: written, API-verified against Plymouth sources, layout mock checked. NOT yet run under plymouthd. | Manual install per its README (copy to /usr/share/plymouth/themes/nct, plymouth-set-default-theme nct, update-initramfs -u), reboot, screenshot the boot on VirtualBox AND QEMU (plan D6), judge legibility + rotation cost. Escape hatch: plymouth.enable=0. |
| nct-bootsplash/ (source + build.sh + nct-bootsplash.bin) | Slice D prototype: offline ThorVG buffer rendering proven (binary 523,096 B, ~3-4 ms/frame, frames in repo). NOT a boot component yet: no framebuffer output, not fully static, no event input. | No install. Optional: run the .bin on the rig/WSL to reproduce frames. Real rig work is the plan's measurement task: when does a drawable surface exist per rig vs plymouthd's first frame? |
| assets/ | Logo separated from ground, re-centred (render-measured). | Reference copies; the theme carries its own logo.png. |

## Transfer

Copy this directory to the rig by the established
single-connection scp -O route (see TOOLS.md), verify
against MANIFEST.sha256 after transfer, and hash-check on
the host (certutil -hashfile) before use.

## Not claimed

Nothing in this bundle has booted on a rig. Theme = first
plymouthd run still owed; bootsplash = prototype only.
