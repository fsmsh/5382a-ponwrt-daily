#!/bin/bash
set -e

# luci-app-airoha-npu：rpcd 后端 + JS 视图 + menu/acl（不是 feed 里的包，必须自己拉）
git clone --depth 1 https://github.com/luanmuc/luci-app-airoha-npu.git \
  package/luci-app-airoha-npu

# pon_userspace 固定到指定 commit，不再跟随上游最新版本
# feeds 支持 仓库地址^commit 写法：clone 后 checkout 到该 commit，之后的 feeds update 也不会把它拉到最新
PON_USERSPACE_COMMIT=cce9d756742487b378749c606b30e13ee9b0f093
sed -i -E "/^src-git pon_userspace /{ s/\^[0-9a-fA-F]+$//; s|$|^${PON_USERSPACE_COMMIT}| }" feeds.conf.default
# 确认确实固定住了：上游若改了 feeds 行的写法，这里直接失败，避免静默跟到最新版本
grep -Eq "^src-git pon_userspace \S+\^$PON_USERSPACE_COMMIT$" feeds.conf.default
grep -n '^src-git pon_userspace' feeds.conf.default
