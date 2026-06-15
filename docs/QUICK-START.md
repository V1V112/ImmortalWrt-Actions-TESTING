# 快速开始

1. 打开 GitHub 仓库。
2. 进入 `Actions` 页面。
3. 选择 `编译 ImmortalWrt 固件`。
4. 选择 `profile`：
   - `orangepi-r1-plus`
   - `x86-64`
5. 选择 `immortalwrt_version`。
6. 运行 workflow，等待完成后下载上传的 artifact。

如果需要从私有仓库拉取 `files/` overlay，请使用 `编译 ImmortalWrt 固件（支持私有配置仓库）` workflow：

1. 在当前编译仓库的 Actions secrets 中添加 `CUSTOM_CONFIG_TOKEN`。
2. 运行 workflow 时填写 `custom_config_repo`，例如 `https://github.com/你的用户名/my-openwrt-overlay.git`。
3. 填写 `custom_config_branch`，例如 `main`。
4. 建议把 `custom_config_required` 设为 `true`，避免私有配置拉取失败后误用默认配置继续构建。

私有 overlay 仓库可以使用 `files/` 目录，也可以直接把 `etc/`、`usr/` 等目录放在仓库根目录。完整说明见 `docs/PRIVATE-OVERLAY.md`。
