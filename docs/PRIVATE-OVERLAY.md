# 私有 Overlay 使用说明

私有 Overlay 用来把不适合放进公开仓库的 rootfs 文件合进固件，例如默认网络配置、账号初始化脚本、私有服务配置、证书占位文件或自用脚本。

构建时会先拉取私有 Overlay，再合并本项目的 `files/`。如果两边有同名文件，本项目 `files/` 优先级更高。

## 1. 准备私有仓库

新建一个私有 GitHub 仓库，例如 `my-openwrt-overlay`。推荐结构如下：

```text
my-openwrt-overlay/
  files/
    etc/
      config/
        network
      uci-defaults/
        99-custom
    usr/
      bin/
        mytool
```

`files/` 下面的路径就是固件 rootfs 里的绝对路径：

- `files/etc/config/network` 会进入固件的 `/etc/config/network`
- `files/etc/uci-defaults/99-custom` 会进入固件的 `/etc/uci-defaults/99-custom`
- `files/usr/bin/mytool` 会进入固件的 `/usr/bin/mytool`

也支持把 overlay 直接放在仓库根目录：

```text
my-openwrt-overlay/
  etc/config/network
  etc/uci-defaults/99-custom
  usr/bin/mytool
```

如果仓库里存在顶层 `files/`，构建脚本会优先使用 `files/`；否则使用仓库根目录作为 overlay。

## 2. 配置访问 Token

私有仓库需要配置 GitHub Secret：

1. 打开当前编译仓库的 `Settings`。
2. 进入 `Secrets and variables` -> `Actions`。
3. 新增 secret：

```text
CUSTOM_CONFIG_TOKEN
```

这个 token 只需要能读取你的私有 Overlay 仓库。建议使用 fine-grained token，并只给目标仓库的只读 `Contents` 权限；如果使用 classic token，则需要能读取私有仓库。

如果 Overlay 仓库是公开仓库，可以不配置 token。

## 3. 运行私有 Overlay workflow

进入当前编译仓库的 `Actions` 页面，选择：

```text
编译 ImmortalWrt 固件（支持私有配置仓库）
```

点击 `Run workflow`，填写：

```text
profile: orangepi-r1-plus 或 x86-64
custom_config_repo: https://github.com/你的用户名/my-openwrt-overlay.git
custom_config_branch: main
custom_config_required: true
```

参数说明：

- `custom_config_repo`：私有 Overlay 仓库 URL。留空时只使用本项目 `files/`。
- `custom_config_branch`：私有仓库分支、tag 或引用，默认 `main`。
- `custom_config_required`：设为 `true` 时，如果私有仓库拉取失败就终止构建；设为 `false` 时会继续使用本项目 `files/` 构建。

## 4. `/usr/bin` 的特殊处理

普通 overlay 文件会按路径原样复制。`usr/bin/` 会额外处理权限和二进制选择：

- 直接放文件：复制到 `/usr/bin/<文件名>`，并自动设置为 `0755`。
- 放目录：脚本会在目录内寻找最像 Linux 可执行文件或脚本的文件。
- 放压缩包：支持 `tar`、`tar.gz`、`tar.xz`、`zip`、`gz`、`xz`、`zst` 等常见格式，解压后自动选择可执行文件。

构建 `orangepi-r1-plus` 时会优先选择 `arm64/aarch64` 文件；构建 `x86-64` 时会优先选择 `x86_64/amd64` 文件。

多架构工具可以这样放：

```text
files/usr/bin/mytool/
  linux-arm64/mytool
  linux-amd64/mytool
```

## 5. 常见示例

开机首次执行 UCI 初始化脚本：

```sh
#!/bin/sh
uci set system.@system[0].hostname='ImmortalWrt'
uci commit system
exit 0
```

保存为：

```text
files/etc/uci-defaults/99-custom
```

自定义配置文件：

```text
files/etc/config/network
files/etc/config/dhcp
files/etc/config/firewall
```

自用脚本：

```text
files/usr/bin/my-script
```

## 6. 注意事项

- 不要把明文密码、真实私钥、长期有效 token 直接写进 overlay。
- 私有仓库中的 `README*`、`LICENSE*`、`*.md`、`.git*`、`.gitkeep` 不会作为 overlay 文件复制。
- 私有 Overlay 适合放 rootfs 文件，不适合放 OpenWrt 软件包源码；软件包源码请放 `local-packages/`、feeds 或 `feeds/package-sources.conf`。
- 如果要临时追加软件包或 Kconfig，继续使用 workflow 的 `extra_packages` 和 `extra_config`。
