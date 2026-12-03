# 增加 Windows 10 22H2 构建目标

日期：2026-12-03。

## 需求与背景

用户要求 GitHub Actions 新增 Windows 10 22H2 驱动和 EXE 构建目标，保留 2004。当前只有固定 release_2004、WDK/SDK 19041、KMDF 1.31、NetAdapterCx 2.0 的 x64 流程，打包/安装器/公开校验/OSS manifest 都写死 2004。

## 需求拆解

1. Actions matrix 同时构建 2004 与 22H2，两目标独立 ZIP/EXE/artifact/诊断。
2. 22H2 目标应有实际 INF OS build 限制、EXE 最低 build 19045、正确目标名称及 manifest；在重新生成 catalog/签名前修改 INF。
3. 保留现有 2004 下载地址，22H2 独立发布命名空间，杜绝并行任务相互覆盖 manifest/latest。
4. 两目标运行完整真实 EXE 安装/重复安装/卸载、归属保护、预存资源保护、OSS 下载重测和本机公开下载校验。
5. 同步文档、实施报告，提交推送并跟踪本轮到完成。

## 方案分析与比较

- 复制整套工作流/脚本：重复多且容易漏改，放弃。
- 改用 Windows 11 22H2 的 WDK 22621/NetAdapterCx 新版：混淆 Windows 10/11，引入框架路线变更，放弃。
- 只重命名现有文件：不能反映真实 INF/安装门槛，放弃。
- 参数化 Windows 目标配置、矩阵独立构建，在相同 Windows 10 内核 API 基线上生成专属 INF/CAT/EXE：采纳。Windows 10 2004～22H2 共用系统核心，不虚构 19045 SDK；两目标继续使用已验证的锁定源码和 19041 工具链。22H2 INF Models 限制 NTamd64.10.0...19045，2004 沿用现状；编译 API 最低基线仍为 19041。

## 最终决策

目标配置作为单一来源，向 PowerShell 与 Python 校验共享。矩阵 target=2004/22h2，fail-fast=false。22H2 独立 AppId、默认安装目录和目标归属字段，防止覆盖旧安装记录；2004 原 AppId/目录保留。保留现有 `releases/latest` 与版本路径，22H2 使用 `releases/windows10-22h2/latest` 及对应独立版本路径。公开校验显式接受 expected-target，对 manifest、内部 manifest、INF decoration、安装门槛及产物命名核对，拒绝串包。新增有意义的发布隔离和串包负向测试。

真实 Windows 10 22H2 + BeeOne 硬件加载/联网仍未验证。新增构建目标不自动解决现有 INF 的样例硬件 ID 匹配问题，不猜测 VID/PID，不启用通用 NCM 匹配。

## 参考链接

- https://support.microsoft.com/en-us/servicing/os/windows-10/2022/06/kb5015684-featured-update-to-windows-10-version-22h2-by-using-an-enablement-package
- https://learn.microsoft.com/en-us/windows-hardware/drivers/install/inf-manufacturer-section
- https://learn.microsoft.com/en-us/windows/apps/windows-sdk/downloads-archive
- https://learn.microsoft.com/en-us/windows-hardware/drivers/netcx/netadaptercx-version-overview

## 验收规划

本机 Python/CMake/CTest、配置/语法检查；推送触发矩阵，检查双目标编译、INF 校验与 SYS/CAT 签名、安装及保护回归、OSS 隔离和下载后重测；本机从两套公开 manifest 下载复验。保留 SHA、run ID、最终目标配置与问题记录，成功后归档计划。

## 最终结果

运行 [47030315604](https://github.com/gyy901/windows-ncm-driver/actions/runs/47030315604) 双目标成功，构建提交 `425c56bb077226a8414106b5038f6888bd2cb20f`。编译、INF/签名校验、中文 EXE 全流程验收、预存资源保护、OSS 发布和下载 EXE 重测均通过；本机已验证两目标公开地址、哈希、内部 manifest 与真实 INF OS decoration，并取回四套 artifact。2004 原路径保持，22H2 独立路径有效。详细结果见 [测试记录](../../testing/Windows10-22H2构建端到端验证.md)。真实设备适配仍按单独待决策计划处理。
