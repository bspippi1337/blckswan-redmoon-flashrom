#!/usr/bin/env bash
set -euxo pipefail
STOCK_URL="${1:-}"
[ -n "$STOCK_URL" ] || { echo "Missing stock_url workflow input"; exit 1; }

sudo apt update
sudo apt install -y unzip zip curl e2fsprogs android-sdk-libsparse-utils erofs-utils file rsync

mkdir -p work out mnt tree
curl -L "$STOCK_URL" -o work/stock.zip
unzip -oq work/stock.zip -d work/stock
PRODUCT="$(find work/stock -type f -iname 'product.img' | head -1)"
[ -f "$PRODUCT" ] || { echo "No product.img found"; exit 1; }

cp app/build/outputs/apk/debug/app-debug.apk work/BlckswanAbout.apk

if file "$PRODUCT" | grep -qi sparse; then simg2img "$PRODUCT" work/product.raw.img; else cp "$PRODUCT" work/product.raw.img; fi

FS="$(file work/product.raw.img)"
echo "$FS"

if echo "$FS" | grep -qi erofs; then
  sudo mount -o loop,ro work/product.raw.img mnt
  rsync -a mnt/ tree/
  sudo umount mnt
  mkdir -p tree/app/BlckswanAbout tree/media
  cp work/BlckswanAbout.apk tree/app/BlckswanAbout/BlckswanAbout.apk
  cat >> tree/build.prop <<'PROP'

ro.blckswan.version=42
ro.blckswan.codename=Restless
ro.blckswan.edition=RED MOON
ro.soc.manufacturer=BLCKSWAN
PROP
  mkfs.erofs -zlz4hc out/product.img tree
else
  sudo e2fsck -fy work/product.raw.img || true
  sudo resize2fs work/product.raw.img 4096M || true
  sudo mount -o loop,rw work/product.raw.img mnt
  sudo mkdir -p mnt/app/BlckswanAbout mnt/media
  sudo cp work/BlckswanAbout.apk mnt/app/BlckswanAbout/BlckswanAbout.apk
  echo "" | sudo tee -a mnt/build.prop
  echo "ro.blckswan.version=42" | sudo tee -a mnt/build.prop
  echo "ro.blckswan.codename=Restless" | sudo tee -a mnt/build.prop
  echo "ro.blckswan.edition=RED MOON" | sudo tee -a mnt/build.prop
  echo "ro.soc.manufacturer=BLCKSWAN" | sudo tee -a mnt/build.prop
  sudo umount mnt
  e2fsck -fy work/product.raw.img || true
  img2simg work/product.raw.img out/product.img
fi

cat > out/flash_redmoon_fastbootd.sh <<'FLASH'
#!/usr/bin/env bash
set -eux
adb reboot fastboot
fastboot flash product product.img
fastboot reboot
FLASH
chmod +x out/flash_redmoon_fastbootd.sh

cat > out/README_FLASH.txt <<'TXT'
BLCKSWAN OS 42 RED MOON flashable product ROM.

Flash from PC:
1. unzip BLCKSWAN_OS42_RED_MOON_FASTBOOTD.zip
2. ./flash_redmoon_fastbootd.sh

Manual:
adb reboot fastboot
fastboot flash product product.img
fastboot reboot
TXT

cd out
zip -r BLCKSWAN_OS42_RED_MOON_FASTBOOTD.zip product.img flash_redmoon_fastbootd.sh README_FLASH.txt
sha256sum BLCKSWAN_OS42_RED_MOON_FASTBOOTD.zip > BLCKSWAN_OS42_RED_MOON_FASTBOOTD.zip.sha256
