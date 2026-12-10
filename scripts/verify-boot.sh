#!/bin/bash
set -euo pipefail

# Verify the boot partition contract: every file and fdtdir referenced by
# extlinux.conf (what U-Boot loads) must exist under /boot.
# A missing entry means an unbootable image, so fail the build here
# rather than shipping a brick.

CONF="/boot/extlinux/extlinux.conf"

if [ ! -f "$CONF" ]; then
  echo "ERROR: $CONF not found"
  exit 1
fi

STATUS=0
while read -r key value _; do
  case "$key" in
    kernel|fdt|initrd)
      if [ -f "/boot$value" ]; then
        echo "OK: $key $value"
      else
        echo "ERROR: $CONF references '$value' but /boot$value is missing"
        STATUS=1
      fi
      ;;
    fdtdir)
      # U-Boot loads ${fdtfile} from this directory: it must hold DTBs.
      DTBS=$(find "/boot$value" -maxdepth 1 -name '*.dtb' -printf '%f ' 2>/dev/null || true)
      if [ -n "$DTBS" ]; then
        echo "OK: $key $value (${DTBS% })"
        # A Fairphone 2 U-Boot older than its setup detection asks for this
        # name: without it, it boots the kernel on its own device tree.
        if [ -f "/boot$value/qcom-msm8974pro-fairphone-fp2.dtb" ] &&
           [ ! -f "/boot$value/qcom/msm8974-fairphone-fp2.dtb" ]; then
          echo "ERROR: /boot$value lacks qcom/msm8974-fairphone-fp2.dtb, the phone tree for older U-Boot"
          STATUS=1
        fi
      else
        echo "ERROR: $CONF references directory '$value' but /boot$value holds no DTB"
        STATUS=1
      fi
      ;;
  esac
done < "$CONF"

if [ "$STATUS" -ne 0 ]; then
  echo "ERROR: boot partition verification failed"
  ls -la /boot
fi
exit $STATUS
