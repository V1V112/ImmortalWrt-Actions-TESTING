# BBRv3 补丁

workflow 可以在生成 `.config` 之前应用项目内置的 BBRv3 补丁集。

补丁脚本会读取所选 profile 里的 `CONFIG_TARGET_BOARD`，再到 ImmortalWrt 源码树的 `target/linux/<board>/Makefile` 中检测 `KERNEL_PATCHVER`。

本地补丁集目录：

```text
patches/kernel/bbrv3/kernel-<version>/bbr3/
```

如果在 workflow 里关闭 `enable_bbrv3`，构建会保留 ImmortalWrt 默认的 BBR 实现。
