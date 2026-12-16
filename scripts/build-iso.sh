#!/usr/bin/env bash
set -Eeuo pipefail

SOURCE_ISO="${1:?Usage: build-iso.sh SOURCE.iso OUTPUT.iso}"
OUTPUT_ISO="${2:?Usage: build-iso.sh SOURCE.iso OUTPUT.iso}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
TREE="$WORK/iso"
trap 'rm -rf "$WORK"' EXIT

for tool in xorriso mcopy mdir; do
  command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 1; }
done

mkdir -p "$TREE"
echo "Extracting source ISO..."
xorriso -osirrox on -indev "$SOURCE_ISO" -extract / "$TREE" >/dev/null
# ISO files may be extracted with read-only permissions; make the working copy editable.
chmod -R u+rwX "$TREE"
install -m 0644 "$ROOT/preseed.cfg" "$TREE/preseed.cfg"

# Add locale and keyboard parameters to installer kernel command lines.
python3 - "$TREE" <<'PY'
from pathlib import Path
import re
import sys
root = Path(sys.argv[1])
changed = []
suffix = " locale=en_US.UTF-8 keymap=us preseed/file=/cdrom/preseed.cfg"
for path in root.rglob("*"):
    if not path.is_file() or path.suffix.lower() not in {".cfg", ".txt"}:
        continue
    try:
        original = path.read_text(encoding="utf-8")
    except (UnicodeDecodeError, OSError):
        continue
    lines = original.splitlines(keepends=True)
    output = []
    touched = False
    for line in lines:
        if re.match(r"^\s*(append|linux|linuxefi)\s+", line, re.I) and "locale=en_US.UTF-8" not in line:
            ending = "\n" if line.endswith("\n") else ""
            body = line[:-1] if ending else line
            line = body + suffix + ending
            touched = True
        output.append(line)
    if touched:
        path.write_text("".join(output), encoding="utf-8")
        changed.append(str(path.relative_to(root)))
if not changed:
    raise SystemExit("No installer kernel command lines found; refusing to build an unmodified ISO.")
print("Patched boot configuration:")
for name in changed:
    print(" -", name)
PY

# Patch GRUB config embedded in the UEFI FAT image, if present.
EFI_IMAGE="$TREE/boot/grub/efi.img"
if [[ -f "$EFI_IMAGE" ]]; then
  EFI_TMP="$WORK/efi-grub.cfg"
  if mdir -i "$EFI_IMAGE" ::/EFI/BOOT >/dev/null 2>&1 && mcopy -i "$EFI_IMAGE" ::/EFI/BOOT/grub.cfg "$EFI_TMP" >/dev/null 2>&1; then
    python3 - "$EFI_TMP" <<'PY'
from pathlib import Path
import re
import sys
p = Path(sys.argv[1])
s = p.read_text(encoding="utf-8")
suffix = " locale=en_US.UTF-8 keymap=us preseed/file=/cdrom/preseed.cfg"
s2 = re.sub(r"(?m)^(\s*(?:linux|linuxefi)\s+[^\n]*)(\n|$)",
    lambda m: m.group(1) if "locale=en_US.UTF-8" in m.group(1) else m.group(1) + suffix + m.group(2), s)
if s2 == s:
    raise SystemExit("UEFI GRUB config found, but no patchable Linux kernel line was found.")
p.write_text(s2, encoding="utf-8")
PY
    mcopy -o -i "$EFI_IMAGE" "$EFI_TMP" ::/EFI/BOOT/grub.cfg
    echo "Patched embedded UEFI GRUB configuration."
  else
    echo "WARNING: No EFI/BOOT/grub.cfg found in efi.img; inspect UEFI boot defaults."
  fi
fi

# Replay original El Torito/UEFI boot metadata and replace modified files.
mkdir -p "$(dirname "$OUTPUT_ISO")"
rm -f "$OUTPUT_ISO"
ARGS=(-indev "$SOURCE_ISO" -outdev "$OUTPUT_ISO" -boot_image any replay)
while IFS= read -r -d '' file; do
  rel="${file#"$TREE"/}"
  ARGS+=(-map "$file" "/$rel")
done < <(find "$TREE" -type f \( -name '*.cfg' -o -name '*.txt' -o -name 'efi.img' -o -name 'preseed.cfg' \) -print0)
ARGS+=(-commit)
xorriso "${ARGS[@]}" >/dev/null

echo "Verifying output ISO and boot catalog..."
xorriso -indev "$OUTPUT_ISO" -report_el_torito plain >/dev/null
test -s "$OUTPUT_ISO"
sha256sum "$OUTPUT_ISO" | tee "$OUTPUT_ISO.sha256"
echo "Created: $OUTPUT_ISO"
