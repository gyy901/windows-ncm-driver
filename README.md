# Windows NCM Driver

使用入口：[编译、下载、安装与验证 README 指南](docs/README-编译下载与安装指南.md)。

本项目用于在 Windows 10 上为通过 USB 连接的嵌入式设备 BeeOne 实现 NCM（Network Control Model）网卡驱动，使用户无需手动安装专用驱动即可使用设备网络能力。当前仓库包含 Microsoft NCM 驱动参考快照，以及一个不修改系统状态的 Windows PnP/USB 设备探测器。

## 当前能力

- `src/beeone-detector/`：使用 Windows SetupAPI 和 Config Manager 枚举设备、读取 PnP 属性，并沿父节点链确认 USB/USB Hub 连接。
- `docs/references/NCM-Driver-for-Windows/`：Microsoft NCM release_21H2 离线参考，不作为 2004 构建输入。
- `tests/`：跨平台文本匹配测试和发布完整性检查。
- GitHub Actions：下载固定的 Microsoft NCM release_2004 与 DMF，使用 WDK 19041 头文件/库构建 x64 Release，打包 PC 所需的 Host 测试驱动、BEEONE 探测器，并发布阿里云 OSS。Actions 矩阵包含 Windows 10 2004 与 22H2 两个 x64 目标。
- Windows EXE 安装器：Actions 使用固定 Inno Setup 打包，提供管理员安装、Driver Store 验证及卸载；已通过真实安装、重复安装、卸载及 OSS 下载后重测，见 [安装器说明](installer/README.md)。

## Windows 目标

| Actions 目标 | 最低系统 build | 驱动/EXE | 发布位置 |
| --- | ---: | --- | --- |
| `2004` | 19041 | 原有文件名与安装位置保持兼容 | `releases/latest/` |
| `22h2` | 19045 | `windows-ncm-driver-windows10-22h2-x64-*`，独立安装目录与 AppId | `releases/windows10-22h2/latest/` |

两目标分别构建、签名、测试、发布，不互相覆盖 manifest。22H2 INF 使用 `NTamd64.10.0...19045`；二者均沿用锁定的 release_2004/DMF、WDK/SDK 19041、KMDF 1.31、NetAdapterCx 2.0。目标系统 build 与编译 API 基线是不同字段。两目标已通过运行 47030315604 的编译、安装卸载与 OSS 下载验收，结果见 [22H2 构建记录](docs/testing/Windows10-22H2构建端到端验证.md)。真实 BeeOne 匹配、加载和联网仍待硬件验证。

## 已验证下载

当前真机匹配版 **1.0.1** 已通过 [运行 47032365495](https://github.com/gyy901/windows-ncm-driver/actions/runs/47032365495)：[22H2 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/586f407b6cad38f799e7f3e0d1af796d82fd15fc/47032365495-1/windows-ncm-driver-windows10-22h2-x64-Setup.exe)、[2004 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/586f407b6cad38f799e7f3e0d1af796d82fd15fc/47032365495-1/windows-ncm-driver-windows10-2004-x64-Setup.exe)。两套 latest 均已更新；包含实测 REV 0601 精确匹配，Windows 真机绑定仍待验收。


2026-12-03，[双目标运行 47030315604](https://github.com/gyy901/windows-ncm-driver/actions/runs/47030315604) 成功。Windows 10 22H2 x64：[中文 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/windows-ncm-driver-windows10-22h2-x64-Setup.exe)、[完整驱动 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/windows-ncm-driver-windows10-22h2-x64-Release.zip)、[manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/manifest.json)。该轮曾更新 2004 原地址；当前 latest 以以上 1.0.1 为准，以下 12 月 1 日记录为历史验收。


2026-12-01，[中文安装器回归 46582341677](https://github.com/gyy901/windows-ncm-driver/actions/runs/46582341677) 已完成编译、INF 与签名校验、EXE 安装/重复安装/卸载、OSS 发布和下载后重测，以及 runner/本机匿名下载验收。

- [下载 Windows 10 2004 x64 EXE 安装程序](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/windows-ncm-driver-windows10-2004-x64-Setup.exe)
- [下载最新 Windows 10 2004 x64 Release 包](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/windows-ncm-driver-windows10-2004-x64-Release.zip)
- [公开 manifest 与 SHA-256](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json)
- [EXE 端到端记录与固定版本链接](docs/testing/EXE安装程序端到端验证.md)
- [初版 ZIP 发布测试记录](docs/testing/编译部署端到端验证.md)

macOS 和 Windows runner 的 CTest 均通过，探测器 Windows 原生目标已成功编译；真实 BEEONE 插拔验证尚未执行。

2026-12-02 真实测试反馈：安装包完成但 BeeOne 仍提示驱动未安装。当时发布 INF 只有上游样例 `USB\MS_COMP_WINNCM` 匹配。2026-12-03 已通过 Mac 真机采集 0525/A4A1/0601 和 NCM 描述符，加入精确 REV 匹配，Windows 真机错误码与绑定/联网结果仍待确认，见 [问题记录](docs/problems/待处理/BeeOne入库后设备未匹配.md)。

## 构建与测试

Windows 环境需要 Visual Studio C++ 工具链和 Windows SDK：

```powershell
cmake -S . -B build -A x64
cmake --build build --config Release
ctest --test-dir build -C Release --output-on-failure
```

运行探测器：

```powershell
./build/src/beeone-detector/Release/beeone-detector.exe
./build/src/beeone-detector/Release/beeone-detector.exe --json
```

默认退出码为：`0` 找到并确认 USB，`1` 未找到或未确认 USB，`2` 参数或枚举错误。详细说明见 [src/beeone-detector/README.md](src/beeone-detector/README.md)。

## 文档

- [架构说明](docs/architecture.md)
- [顶层设计](docs/design.md)
- [测试规范](docs/testing/README.md)
- [BEEONE 探测器实施计划](docs/plan/待验收/BEEONE设备USB探测器.md)
- [参考代码说明](docs/references/README.md)
- [GitHub Actions 工作流说明](.github/workflows/README.md)
- [构建与发布脚本说明](scripts/README.md)
- [已完成的编译部署计划](docs/plan/已完成/GitHub%20Actions编译部署.md)

## 构建与发布方向

本机为 macOS，Windows 驱动通过 GitHub Actions 的 `windows-2022` runner 编译；目标是 Windows 10 version 2004 x64，固定 WDK/SDK `10.0.19041.0`、KMDF 1.31、NetAdapterCx 2.0。源码来自 `release_2004` 固定提交，原离线参考保持独立。

在 GitHub 仓库的 **Actions → Build and publish Windows 10 NCM (2004 and 22H2) → Run workflow** 手动触发。主分支代码推送也会触发，纯 Markdown 修改不触发。成功后 Job Summary 输出 OSS 的 latest、版本包和 manifest 公开下载链接，并且已经由工作流匿名下载校验。

压缩包包含完整 Host 驱动目录（SYS/已处理 INF/CAT）、公开测试证书、许可证、探测器和文件哈希。产物为测试签名参考驱动，已加入实测 BeeOne 0525/A4A1/0601 精确硬件匹配；真实 Windows 10 2004 加载和联网仍需硬件验收。Windows USB Function 示例不用于 PC 接入 BeeOne，暂不构建发布。Secrets 配置和验收步骤见 [`docs/testing/README.md`](docs/testing/README.md)。

EXE 默认简体中文，复制后显示驱动阶段与滚动进度，阶段耗时写入安装目录 `logs/`。双击后经管理员提升，明确选择测试证书信任项才继续安装；不修改 Secure Boot 或自动开启测试模式。应用列表提供卸载入口，只清理自有包和新增证书，保留预先存在资源。EXE 本身未做正式 Authenticode 签名，Windows 可能显示未知发布者；当前面向专用测试机。

当前真机适配包版本 1.0.1，实测身份、匹配范围、Windows ID 采集与验收步骤见 [BeeOne 真机 USB 与匹配验证](docs/testing/BeeOne真机USB与匹配验证.md)。Mac DHCP/ping 成功不等同 Windows 真机加载成功。

Windows 真机对照更新：已在 Windows 10 Pro 2004/19041.1 上验证微软正式签名的 `UsbNcm.sys` 正常运行、ProblemCode=0、与 BeeOne 通信成功；[对照记录](docs/testing/Windows正常机NCM对照验证.md)。这不等于项目自编译参考包完成实机验收，另一故障机仍待当前状态采集。

2026-12-04，用户确认通过设备管理器手动选择“网络适配器 → Microsoft → UsbNcm Host Device”解决 BeeOne 驱动安装关联。操作步骤与 EXE 可行性见 [手动关联微软 NCM 驱动](docs/BeeOne手动关联微软NCM驱动与EXE自动化分析.md)。建议的自动关联工具尚未实现，现有自编译测试包保持独立。
