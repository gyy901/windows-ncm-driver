# 旧 WDK 与 VS2022 集成

已于 2026-12-01 通过运行 46571157078 验收：19041/1.31/2.0 实际求值、Host 编译、INF CLI、签名及公开包复验通过。构建工具最终取 26100，见下方补充决策及 [测试记录](../../testing/编译部署端到端验证.md)。

## 问题描述与背景

运行 `46568027338`、`46568398075` 均成功安装 19041 头文件与库，但安装器不提供 VS2022 的旧版 MSBuild 集成。诊断 artifact 显示只有 `build/10.0.26100.0/` 含完整构建属性；VS2022 Toolset.props 按 WDKBuildFolder 导入规则，默认指向 19041 时无对应文件，导致内核配置被静默跳过。

## 可选方案

1. 安装 VS2019 整套工具链及旧扩展：匹配官方旧 WDK，下载和维护成本较高。
2. VS2022 使用预装 26100 MSBuild 集成规则，头文件、库、工具仍显式取 19041，并固定真实框架属性：保留当前 runner，必须从日志和产物验证无新框架混入。

## 最终决策

先采用方案 2，设置 `WDKBuildFolder=10.0.26100.0`、`WindowsTargetPlatformVersion=10.0.19041.0`、`KmdfVersion=1.31`、`NETADAPTER_VERSION_MAJOR=2`、`NETADAPTER_VERSION_MINOR=0`。此前 NetAdapterCxVersion* 并非实际规则读取的属性，移除。若出现不可解决的规则不兼容再转方案 1。编译输出与 INF 必须验证 1.31/2.0 目标，不能仅凭工作流绿色宣称兼容。

## 参考与验收

- 来源为 runner 诊断 artifact 内微软 Toolset.props、WindowsDriver.*.props。
- 验收要求正确的内核 CL 参数、19041 头文件/库路径、KMDF 1.31/NetAdapterCx 2.0 绑定，以及完整包和 OSS 匿名下载。

## 打包校验与签名补充决策

DPVerifierTask 的 native DLL 加载失败属于集成问题，不代表 INF 已通过。设置 SkipPackageVerification 仅替换该 MSBuild 适配器，构建后使用已安装的 InfVerif.exe 显式校验生成 INF，退出码非零仍阻止发布。SHA256 必须通过 Host 工程的 DriverSign item definition 元数据设置。CLI 校验日志、签名匹配检查均纳入验收。
