# ZWRT-CI

为 [fxfall/ZWRT](https://github.com/fxfall/ZWRT) 的 **`nnp`** 分支编写的云编译 CI。

本仓库不存放上游源码，只存放「编译哪两组平台 / 编哪些插件 / 怎么编」。每次构建实时克隆 `fxfall/ZWRT@nnp`，产物发布到本仓库的 Releases。

## 两组平台

| 配置组 | 关键配置项 | 源码子目标 | 产物目录 |
|---|---|---|---|
| `ZTE-ZX279132` | `CONFIG_TARGET_zte_zx279132=y` | `target/linux/zte/zx279132` | `bin/targets/zte/zx279132/` |
| `ZTE-ZX279133` | `CONFIG_TARGET_zte_zx279133=y` | `target/linux/zte/zx279133` | `bin/targets/zte/zx279133/` |

两组使用 `CONFIG_TARGET_MULTI_PROFILE=y` + `CONFIG_TARGET_PER_DEVICE_ROOTFS=y`，各自默认编译以下机型（在对应 `Config/ZTE-ZX2791xx.txt` 中修改 `CONFIG_TARGET_DEVICE_*`，或改用 `CONFIG_TARGET_ALL_PROFILES=y` 编该 subtarget 全部机型）：

| 配置组 | 默认机型 | Profile ID |
|---|---|---|
| `ZTE-ZX279132` | 中兴 G7615A | `zte_g7615a` |
| `ZTE-ZX279133` | 中兴 G7615AV5、中兴 G7716V6 | `zte_g7615av5`、`zte_g7716v6` |

两组子目标在 Kconfig 中互斥，因此拆成独立配置、由 matrix 并行调用同一编译核心。

## 目录结构

```
ZWRT-CI/
├── Config/
│   ├── ZTE-ZX279132.txt        # ZX279132 组平台配置
│   ├── ZTE-ZX279133.txt        # ZX279133 组平台配置
│   ├── GENERAL.txt             # 两组共用的插件 / ccache / 镜像参数
│   └── PRIVATE.txt             # 可选：本机私有追加配置（不提交也可）
├── Scripts/
│   ├── Settings.sh             # 默认 IP、主机名、版本标识、手动插件
│   ├── Packages.sh             # 第三方插件 / Feed 扩展入口
│   ├── Handles.sh              # 上游修补入口
│   └── PRIVATE.sh              # 可选：私有扩展脚本
├── files/etc/uci-defaults/
│   └── 99-zx279133-theme       # 默认主题切到 Lusion（与 ZWRT-Build 一致）
├── .github/
│   ├── scripts/
│   │   ├── prepare-build-host.sh    # 复用宿主 Go / LLVM 工具链
│   │   └── collect-build-reports.sh # 收集 commit / .config / ccache 统计
│   └── workflows/
│       ├── WRT-CORE.yml        # 公用编译核心（workflow_call）
│       ├── ZTE-ALL.yml         # 主 CI：两组 matrix，自动 + 手动触发
│       ├── WRT-TEST.yml        # 仅校验 / 输出 .config，不编译
│       ├── Auto-Clean.yml      # 每日清理旧 Release / Workflow 记录后触发 ZTE-ALL
│       └── Cache-Clean.yml     # 每周清理构建缓存
└── README.md
```

## 触发方式

- **自动**：每天北京时间 21:13 由 `Auto-Clean` 完成后触发 `ZTE-ALL`，两组并行构建并分别发布 Release。
- **手动**：Actions → `ZTE-ALL` → `Run workflow`，可指定 `SOURCE`（默认 `fxfall/ZWRT`）、`BRANCH`（默认 `nnp`）、`PACKAGE`（追加 `CONFIG_PACKAGE_xxx=y`）、`TEST`、`ALL_KMODS`、`CCACHE`。
- **配置校验**：Actions → `WRT-TEST` → 选择 `ZTE-ZX279132` 或 `ZTE-ZX279133`，默认只跑 `make defconfig` 并上传 `.config`，不耗时长编译。

## ccache 加速与缓存

参考官方教程 [fxfall/ZWRT#269](https://github.com/fxfall/ZWRT/issues/269) 的避坑要点：

- `CONFIG_DEVEL=y` 与 `CONFIG_CCACHE=y` 在 `Config/GENERAL.txt` 中同时开启（缺少 `DEVEL` 会被 `make defconfig` 静默清掉）。
- 设置 `CCACHE_COMPILERCHECK=content`，避免 CI 重建工具链时 gcc 时间戳变化导致缓存全失效。
- 通过 `actions/cache/restore@v4` + `actions/cache/save@v4` 按 `仓库-分支-平台-源码 commit` 增量保存 `.ccache`、`dl`、`staging_dir/host*`、`staging_dir/tool*`，并用 `cache-rollover` 任务删除同组旧缓存，避免超出 10 GB 限额。
- 首次编译约 45～90 分钟，命中缓存后通常 15～25 分钟。

## 自定义

1. **改插件**：`Config/GENERAL.txt` 的插件清单与 [shuishihan/ZWRT-Build](https://github.com/shuishihan/ZWRT-Build) 的 `plugins.conf` 保持一致（已等价转为 `CONFIG_PACKAGE_<包名>=y/n`）；`luci-theme-lusion` 由 `Scripts/Packages.sh` 拉取外部源码。修改插件直接编辑 `GENERAL.txt`，或在运行工作流时用 `PACKAGE` 临时追加。
2. **改默认 IP / 主机名 / Wi-Fi**：编辑 `ZTE-ALL.yml` 中的 `WRT_IP` / `WRT_NAME` / `WRT_SSID` / `WRT_WORD` 传参。
3. **加第三方插件**：在 `Scripts/Packages.sh` 中取消注释 `UPDATE_PACKAGE` / `UPDATE_FEED` 示例。
4. **私有配置**：添加 `Config/PRIVATE.txt` 或 `Scripts/PRIVATE.sh`（不提交到公开仓库也可在本仓库 Actions 中使用私有分支）。

## 注意事项

- `nnp` 是 ZWRT 的测试分支，日常稳定使用可在 `ZTE-ALL.yml` 的 `BRANCH` 默认值改为 `next`。
- 上游对 `ZTE ZXSLC SR7420` 不附带 `sr7420-uboot.bin` / `sr7420-header.bin`，未传入对应环境变量时会自动跳过其 `squashfs-sysupgrade.bin`，属正常行为。
- 固件文件名保持上游原样，以便 Release 中的 `sha256sums` 可直接校验。
- 固件问题请提交到 [fxfall/ZWRT issues](https://github.com/fxfall/ZWRT/issues)。
