# ImmortalWrt Actions 自动编译项目

这个项目用于通过 GitHub Actions 自动编译 ImmortalWrt 固件。当前只维护两个构建目标：

- `orangepi-r1-plus`：香橙派 Orange Pi R1 Plus，`rockchip/armv8`，设备 profile 为 `xunlong_orangepi-r1-plus`
- `x86-64`：通用 x86-64，`x86/64`，设备 profile 为 `generic`

旧设备专用内容已经移除，包括旧 profile、设备树散热曲线补丁、指定 5G 模块 USB 识别补丁、对应 WebUI/AT 本地包，以及相关默认软件包。

默认软件包不再安装 QModem、QMI、MBIM、WWAN 等 5G Modem 上网组件；如需临时启用，请在 workflow 的 `extra_packages` 中手动追加。

## 使用方式

1. 进入 GitHub 仓库的 `Actions` 页面。
2. 选择 `编译 ImmortalWrt 固件`。
3. 点击 `Run workflow`。
4. 在 `profile` 中选择：
   - `orangepi-r1-plus`
   - `x86-64`
5. 选择 ImmortalWrt 版本：
   - `openwrt-25.12`
   - `v25.12.0-rc2`
   - `master`
   - `custom`，并在 `custom_ref` 填入分支、tag 或 commit

构建完成后，固件会作为 artifact 上传，名称格式类似：

```text
immortalwrt-<run_number>-<profile>-<ref>
```

## Profile 结构

```text
profiles/
  common/
    config.config
    packages.txt
  orangepi-r1-plus/
    target.config
    packages.txt
  x86-64/
    target.config
    packages.txt
```

- `profiles/common/config.config`：两个目标共用的原始 Kconfig，例如 LuCI 语言、ccache、eBPF/BTF。
- `profiles/common/packages.txt`：两个目标共用的软件包，只写软件包名。
- `profiles/<profile>/target.config`：目标平台、设备 profile 和镜像格式。
- `profiles/<profile>/packages.txt`：单个设备额外需要的软件包。

包列表支持三种写法：

```text
luci-app-example
-luci-app-example
```

原始 Kconfig 请写入 `profiles/common/config.config`、`profiles/<profile>/target.config`、`configs/custom.config` 或 workflow 的 `extra_config`。

## 补丁

保留的补丁只有通用 BBRv3 补丁集：

```text
patches/kernel/bbrv3/
```

`scripts/stage-bbrv3-patches.sh` 会根据当前 profile 的 `CONFIG_TARGET_BOARD` 自动读取对应 target 的 `KERNEL_PATCHVER`，然后选择匹配的 BBRv3 补丁目录。

如果需要追加普通内核补丁：

- 通用补丁放到 `patches/kernel/generic/`
- 平台补丁放到 `patches/kernel/<target-board>/`，例如 `patches/kernel/rockchip/` 或 `patches/kernel/x86/`

## 第三方包

- `feeds/*.feeds`：作为 OpenWrt feed 合并到 `feeds.conf.default`
- `feeds/package-sources.conf`：直接克隆源码到 `package/custom`
- `local-packages/`：放本地 OpenWrt 包源码目录

只有源码存在还不够，仍需要把包名加入 `profiles/common/packages.txt`、对应 profile 的 `packages.txt`，或者在 workflow 的 `extra_packages` 输入中临时加入。

## 私有 Overlay

`files/` 会被复制进 ImmortalWrt 源码树，作为 rootfs overlay。需要隐藏网络配置、初始化脚本或自用配置时，可以使用 `编译 ImmortalWrt 固件（支持私有配置仓库）` workflow 从私有仓库拉取 overlay。

最小使用流程：

1. 新建私有仓库，并把 rootfs 文件放到仓库的 `files/` 目录，例如 `files/etc/uci-defaults/99-custom`。
2. 在当前编译仓库的 GitHub Actions secrets 中添加 `CUSTOM_CONFIG_TOKEN`，token 需要能读取该私有仓库。
3. 运行 `编译 ImmortalWrt 固件（支持私有配置仓库）`。
4. 填写 `custom_config_repo`、`custom_config_branch`，建议把 `custom_config_required` 设为 `true`。

详细目录结构、参数和 `/usr/bin` 多架构二进制处理规则见 `docs/PRIVATE-OVERLAY.md`。

## 常用维护入口

- 改共用 Kconfig：编辑 `profiles/common/config.config`
- 改默认软件包：编辑 `profiles/common/packages.txt`
- 改某个设备的软件包：编辑 `profiles/<profile>/packages.txt`
- 改目标平台或镜像格式：编辑 `profiles/<profile>/target.config`
- 临时追加包：workflow 的 `extra_packages`
- 临时追加 Kconfig：workflow 的 `extra_config`

更多细节见 `docs/`。
