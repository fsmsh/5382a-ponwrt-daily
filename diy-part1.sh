#!/bin/bash
set -e

# 源码换成 wuziwei/ponwrt-AN7581（build.yml / release.yml 的 REPO_URL）。
# 本脚本只做三件事：换掉树内自带的 NPU 状态页、固定 pon_userspace、精简 overlay。
# 不执行源码树里的 scripts/customize.sh，也不打他的任何 feed 补丁。

# ① luci-app-airoha-npu 用 Enceka 版（1.4.0：多了温度、cpufreq 持久化）。
#    源码树自带了 rchen14b 的 1.0.1-3，同名包不能共存，必须先删再拉。
rm -rf package/luci-app-airoha-npu
git clone --depth 1 https://github.com/Enceka/luci-app-airoha-npu.git package/luci-app-airoha-npu
grep -q '^PKG_VERSION:=1.4' package/luci-app-airoha-npu/Makefile

# ② pon_userspace 固定到你实测能注册的版本（10G-EPON），绝不跟随上游最新版
#    feeds 支持 仓库地址^commit 写法：clone 后 checkout 到该 commit，之后的 feeds update 也不会把它拉到最新
PON_USERSPACE_COMMIT=cce9d756742487b378749c606b30e13ee9b0f093
sed -i -E "/^src-git pon_userspace /{ s/\^[0-9a-fA-F]+$//; s|$|^${PON_USERSPACE_COMMIT}| }" feeds.conf.default
# 确认确实固定住了：上游若改了 feeds 行的写法，这里直接失败，避免静默跟到最新版本
grep -Eq "^src-git pon_userspace \S+\^$PON_USERSPACE_COMMIT$" feeds.conf.default
grep -n '^src-git pon_userspace' feeds.conf.default

# ③ overlay 白名单：只保留 PON 相关的几项，其余（wifi / honk / tailscale / maofan+vantage
#    主题 / IPTV 代理 / 全局 sysctl / uci-defaults）全部丢弃。
#    重点：他的 etc/uci-defaults/99-custom-settings 在没装 maofan、honk 时会把 LuCI 主题
#    指到不存在的目录、给 fw4 挂不存在的 include、并创建 pon0.45/0.50 的 br-iptv。
KEEP='etc/init.d/airoha-pond
etc/sysupgrade.conf
usr/sbin/backup-fiberhome-pon.sh
usr/sbin/restore-fiberhome-pon.sh'

if [ -d files ]; then
  tmp=$(mktemp -d)
  while read -r f; do
    if [ -z "$f" ]; then continue; fi
    if [ ! -f "files/$f" ]; then
      echo "overlay 里缺少 $f，上游结构变了，请检查" >&2
      rm -rf "$tmp"
      exit 1
    fi
    mkdir -p "$tmp/$(dirname "$f")"
    cp -a "files/$f" "$tmp/$f"
  done <<EOF
$KEEP
EOF
  rm -rf files
  mkdir -p files
  cp -a "$tmp/." files/
  rm -rf "$tmp"
fi

# 自检：PON 初始化脚本还在，有害的默认设置与主题资源已消失
[ -f files/etc/init.d/airoha-pond ] || { echo 'overlay: airoha-pond 初始化脚本丢了' >&2; exit 1; }
[ ! -e files/etc/uci-defaults/99-custom-settings ] || { echo 'overlay: 99-custom-settings 仍在' >&2; exit 1; }
[ ! -d files/www ] || { echo 'overlay: www 主题资源仍在' >&2; exit 1; }
