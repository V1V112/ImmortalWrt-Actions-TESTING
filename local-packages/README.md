# 本地 OpenWrt 软件包

把本地 OpenWrt 软件包源码目录放在这里：

```text
local-packages/
  luci-app-example/
    Makefile
    root/
```

CI 构建时，每个软件包目录会在生成 `.config` 前复制到 `package/local/<name>`。随后需要把包名加入 `profiles/common/packages.txt`、所选 profile 的 `packages.txt`，或填入 workflow 的 `extra_packages` 输入框。
