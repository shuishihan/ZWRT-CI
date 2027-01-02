# ZWRT-CI

为 [fxfall/ZWRT](https://github.com/fxfall/ZWRT) 的 **`master`** 分支编写的云编译 CI。

本仓库不存放上游源码，只存放「编译哪些机型 / 编哪些插件 / 怎么编」。每次构建实时克隆 `fxfall/ZWRT@master`，产物发布到本仓库的 Releases。

## 逐机型独立编译任务

每个机型一个独立配置组、一个独立 Actions job（各自独占 runner 磁盘空间），避免多机型共享同一次构建导致空间不足：

| 配置组 | 机型 | 关键配置项 | 产物目录 |
|---|---|---|---|
| `ZTE-ZX279132-G7615` | 中兴 G7615 | `CONFIG_TARGET_zte_zx279132_DEVICE_zte_g7615=y` | `bin/targets/zte/zx279132/` |
| `ZTE-ZX279133-G7615AV5` | 中兴 G7615AV5 | `CONFIG_TARGET_zte_zx279133_DEVICE_zte_g7615av5=y` | `bin/targets/zte/zx279133/` |
| `ZTE-ZX279133-G7716V6` | 中兴 G7716V6 | `CONFIG_TARGET_zte_zx279133_DEVICE_zte_g7716v6=y` | `bin/targets/zte/zx279133/` |

三个配置组均**不开启** `CONFIG_TARGET_MULTI_PROFILE` 与 `CONFIG_TARGET_PER_DEVICE_ROOTFS`，每次只构建一个机型的 rootfs 与镜像；发布时按平台（subtarget）汇总，同平台多机型收进同一 Release。缓存按配置组隔离（`CCACHE_MAXSIZE=2G`），避免同 subtarget 的两个机型互相覆盖或撑爆 10 GB 缓存限额。

新增机型只需在 `Config/` 下新增一份单 Profile 配置，并把名字加入 `ZTE-ALL.yml` 的 matrix 与 `WRT-TEST.yml` 的选项列表。

## 目录结构

```
ZWRT-CI/
├── Config/
│   ├── ZTE-ZX279132-G7615.txt      # 中兴 G7615 单机型配置
│   ├── ZTE-ZX279133-G7615AV5.txt   # 中兴 G7615AV5 单机型配置
│   ├── ZTE-ZX279133-G7716V6.txt    # 中兴 G7716V6 单机型配置
│   ├── GENERAL.txt             # 所有机型共用的插件 / ccache / 镜像参数
│   └── PRIVATE.txt             # 可选：本机私有追加配置（不提交也可）
├── Scripts/
│   ├── Settings.sh             # 默认 IP、主机名、版本标识、手动插件
│   ├── Packages.sh             # 第三方插件 / Feed 扩展入口
│   ├── Handles.sh              # 上游修补入口（安装 patches/ 到对应包）
│   ├── patches/
│   │   └── open-app-filter-001-linux-string.patch  # 修复 OpenAppFilter 在 Linux 7.x 编译
│   └── PRIVATE.sh              # 可选：私有扩展脚本
├── .github/
│   ├── scripts/
│   │   ├── prepare-build-host.sh    # 复用宿主 Go / LLVM 工具链
│   │   └── collect-build-reports.sh # 收集 commit / .config / ccache 统计
│   └── workflows/
│       ├── WRT-CORE.yml        # 公用编译核心（workflow_call）
│       ├── ZTE-ALL.yml         # 主 CI：三机型 matrix，自动 + 手动触发
│       ├── WRT-TEST.yml        # 仅校验 / 输出 .config，不编译
│       ├── Auto-Clean.yml      # 每日清理旧 Release / Workflow 记录后触发 ZTE-ALL
│       └── Cache-Clean.yml     # 每周清理构建缓存
└── README.md
```

## 触发方式

- **自动**：每天北京时间 21:13 由 `Auto-Clean` 完成后触发 `ZTE-ALL`，三个机型任务各自在独立 runner 上并行构建，产物**按平台汇总发布**：每个平台（`zx279132` / `zx279133`）一个 Release，包含该平台所有机型的固件与发布说明。
- **手动**：Actions → `ZTE-ALL` → `Run workflow`，可指定 `SOURCE`（默认 `fxfall/ZWRT`）、`BRANCH`（默认 `master`）、`PACKAGE`（追加 `CONFIG_PACKAGE_xxx=y`）、`TEST`、`ALL_KMODS`、`CCACHE`。
- **配置校验**：Actions → `WRT-TEST` → 选择任一机型配置，默认只跑 `make defconfig` 并上传 `.config`，不耗时长编译。

## ccache 加速与缓存

参考官方教程 [fxfall/ZWRT#269](https://github.com/fxfall/ZWRT/issues/269) 的避坑要点：

- `CONFIG_DEVEL=y` 与 `CONFIG_CCACHE=y` 在 `Config/GENERAL.txt` 中同时开启（缺少 `DEVEL` 会被 `make defconfig` 静默清掉）。
- 设置 `CCACHE_COMPILERCHECK=content`，避免 CI 重建工具链时 gcc 时间戳变化导致缓存全失效。
- 通过 `actions/cache/restore@v4` + `actions/cache/save@v4` 按 `仓库-分支-机型-源码 commit` 增量保存 `.ccache`、`dl`、`staging_dir/host*`、`staging_dir/tool*`，并用 `cache-rollover` 任务删除同机型旧缓存，避免超出 10 GB 限额。
- 首次编译约 45～90 分钟，命中缓存后通常 15～25 分钟。

## 自定义

1. **改插件**：`Config/GENERAL.txt` 的插件清单与 [shuishihan/ZWRT-Build](https://github.com/shuishihan/ZWRT-Build) 的 `plugins.conf` 保持一致（已等价转为 `CONFIG_PACKAGE_<包名>=y/n`），主题沿用上游默认 Design（不使用 Lusion）。修改插件直接编辑 `GENERAL.txt`，或在运行工作流时用 `PACKAGE` 临时追加。
2. **改默认 IP / 主机名 / Wi-Fi**：编辑 `ZTE-ALL.yml` 中的 `WRT_IP` / `WRT_NAME` / `WRT_SSID` / `WRT_WORD` 传参。Wi-Fi 设置由编译期生成的 `files/etc/uci-defaults/99-custom-wifi` 应用（上游已改用 ucode `mac80211.uc` 生成无线默认值），仅在固件仍为出厂 `ZWRT-*` SSID 时生效，不会覆盖用户改过的配置。
3. **加第三方插件**：在 `Scripts/Packages.sh` 中取消注释 `UPDATE_PACKAGE` / `UPDATE_FEED` 示例。
4. **私有配置**：添加 `Config/PRIVATE.txt` 或 `Scripts/PRIVATE.sh`（不提交到公开仓库也可在本仓库 Actions 中使用私有分支）。

## 注意事项

- 上游原 `nnp` 分支已合并至 `master` 并删除，因此本仓库默认分支为 `master`；后续如切换其他分支，可在 `ZTE-ALL.yml` / `WRT-TEST.yml` 的 `BRANCH` 中修改。
- `Scripts/Handles.sh` 会为 `luci-app-appfilter` 安装 `Scripts/patches/open-app-filter-001-linux-string.patch`，补齐 OpenAppFilter 内核源码缺失的 `<linux/string.h>`，修复 Linux 7.x 下的 `strncpy` 隐式声明编译错误；如上游包后续修复，可移除该补丁。
- 上游对 `ZTE ZXSLC SR7420` 不附带 `sr7420-uboot.bin` / `sr7420-header.bin`，未传入对应环境变量时会自动跳过其 `squashfs-sysupgrade.bin`，属正常行为。
- 固件文件名保持上游原样，以便 Release 中的 `sha256sums` 可直接校验。
- 固件问题请提交到 [fxfall/ZWRT issues](https://github.com/fxfall/ZWRT/issues)。
