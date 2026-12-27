#!/usr/bin/env bash
# Run from a fresh 25.12 source tree after feeds install, before defconfig.
set -euo pipefail
test -f target/linux/x86/Makefile
test -d package/feeds/packages
test -d package/feeds/luci
test -f ../dae-source/luci-app-daeuniverse/Makefile

# Pin the external package definitions rather than following moving branches.
fetch_package() {
  local repo=$1 rev=$2 dest=$3
  git init -q "$dest"
  git -C "$dest" fetch -q --depth=1 "https://github.com/$repo.git" "$rev"
  git -C "$dest" checkout -q --detach FETCH_HEAD
  test "$(git -C "$dest" rev-parse HEAD)" = "$rev"
}

# Only unlink duplicate feed packages; keep the default feeds and SmartDNS.
unlink_feed() {
  local link=package/feeds/$1/$2
  if [[ -L $link ]]; then unlink "$link"; fi
  test ! -e "$link"
}

fetch_package Openwrt-Passwall/openwrt-passwall-packages 1d5eb4870e805bfac8a6ba22f88de62a1975de6f package/passwall-packages
rm -rf package/passwall-packages/smartdns
for mk in package/passwall-packages/*/Makefile; do
  unlink_feed packages "$(basename "$(dirname "$mk")")"
done
unlink_feed luci luci-app-passwall
fetch_package Openwrt-Passwall/openwrt-passwall 9e20a2ea452267014146b340739cd0347a91fffe package/passwall-luci
fetch_package nikkinikki-org/OpenWrt-momo 201584dde933e9b1b094bca313719466cd1a3910 package/OpenWrt-momo
fetch_package nikkinikki-org/OpenWrt-nikki 2f47af550bc2562f103b4966f494e456b0e0b931 package/OpenWrt-nikki
unlink_feed luci luci-app-openclash
fetch_package vernesong/OpenClash b7ef8671dfe90125b9f1ce668c148681c69db780 ../openclash-source
cp -a ../openclash-source/luci-app-openclash package/

# Keep 25.12 versioned Go toolchains and their host dependencies.
# Use the matching kdae and Honk recipes, including their binary validation stamps.
for pkg in dae honk; do
  unlink_feed packages "$pkg"
  cp -a "../dae-source/$pkg" package/
done
unlink_feed luci luci-app-daeuniverse
cp -a ../dae-source/luci-app-daeuniverse package/
for bin in dae/files/dae.bin honk/files/honk-core.bin; do
  test -s "package/$bin"
  test -s "package/$bin.stamp"
  chmod +x "package/$bin"
done
# Keep the upstream disabled UCI default. Do not overwrite restored settings.
grep -Eq "^[[:space:]]*option enabled '0'$" package/luci-app-daeuniverse/root/etc/config/daeuniverse
sed -i 's/192\.168\.1\.1/10.10.10.6/g' package/base-files/files/bin/config_generate
grep -Fq '10.10.10.6' package/base-files/files/bin/config_generate
