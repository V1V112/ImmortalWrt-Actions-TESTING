# 维护说明

Profile 目录结构：

```text
profiles/common/packages.txt
profiles/common/config.config
profiles/orangepi-r1-plus/target.config
profiles/orangepi-r1-plus/packages.txt
profiles/x86-64/target.config
profiles/x86-64/packages.txt
```

`profiles/<profile>/target.config` 只放目标平台、设备 profile 和镜像格式。`profiles/common/config.config` 放两个目标共用的原始 Kconfig。`packages.txt` 只放软件包选择，不再混写 `CONFIG_*` 行。

补丁目录结构：

```text
patches/kernel/bbrv3/
patches/kernel/generic/
patches/kernel/<target-board>/
```

`<target-board>` 来自 profile 里的 `CONFIG_TARGET_BOARD`，例如 `rockchip` 或 `x86`。
