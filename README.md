# CleanDeb — Debian Installer Trixie RC 3 (US English)

CleanDeb produces a reproducible, bootable AMD64 installer image based on the Debian Installer Trixie RC 3 netinst ISO.

## What this build changes
- Sets installer language/locale to English (United States), en_US.UTF-8.
- Sets keyboard layout to US.
- Supplies a preseed limiting the configured supported locale to en_US.UTF-8.
- Keeps the normal interactive installer: partitioning, user setup, package selection, networking and bootloader configuration remain under the installer's control.
- Preserves the Debian installer payload and boot modes; the source ISO is checksum-verified before modification.

**Important scope note:** this first build defaults the installer to US English and avoids the language-selection step. It does not claim to remove every non-English translation file from Debian Installer udebs. Physically pruning those translations requires rebuilding the relevant Debian Installer components and is a separate, more invasive task.

## Build
1. Open Actions → Build CleanDeb ISO.
2. Select Run workflow.
3. Choose trixie-rc3 and run it.
4. Download the cleandeb-trixie-rc3-amd64 artifact when complete.

The workflow downloads the archived RC 3 AMD64 netinst image, verifies its SHA256 checksum against Debian's published checksum file, applies the English-US boot defaults, and uploads the resulting ISO plus checksum.

## Source image
Debian's Trixie RC 3 test-image archive:
https://wiki.debian.org/Teams/DebianCD/ReleaseTesting/Trixie_rc_3

RC 3 is historical test media, not a current Debian release. The archive may move or remove it. This project intentionally targets RC 3 rather than silently substituting a newer release.

## License
The build scripts and documentation are MIT-licensed. The resulting ISO contains Debian software and remains subject to the licenses of its individual components.
