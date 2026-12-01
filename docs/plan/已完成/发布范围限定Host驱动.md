# 发布范围限定 Host 驱动

已于 2026-12-01 完成：运行 46571157078 构建发布 Host，Function 未构建/发布，相关旧 WDF 问题继续保留。

## 问题描述与背景

用户需要 Windows 10 2004 PC 通过 USB 连接 BeeOne 的 NCM 驱动。原计划顺带构建 Function 示例，但它是 Windows 设备端 USB Function 栈驱动，不用于 PC 连接 BeeOne。运行 `46568806253` 已成功编译 Host SYS；Function 的 19041 kusbfnclasslib.lib 依赖 `WdfFunctions_01015`，与当前 KMDF 1.31 头文件符号不一致。

## 可选方案

1. 为 Function 增加 WDF 符号别名：可能掩盖 ABI 问题，且没有设备端硬件验证条件。
2. 安装整套 VS2019/旧 WDK，继续支持无关的 Function：增加维护成本，偏离本轮 PC 目标。
3. 只构建发布 Host，保留 Function 源码与独立问题记录：满足 PC 目标，避免发布未经验证的额外驱动。

## 最终决策

采用方案 3，替代本轮计划中的双驱动要求。使用 solution 的 `host` 目标及其真实依赖；包内只承诺 UsbNcmSample 的 SYS、INF、CAT、公开证书、许可证、PDB、探测器。Function 问题不影响 Host 发布，但不能标为已修复。

此外，新 MSBuild 规则调用的 InfVerif/DrvCat 不存在于旧 WDK 工具目录。保留 19041 的头文件/库，将构建工具目录固定到预装 26100，使校验与 catalog 工具同规则版本匹配，仍执行 INF 检查而非跳过。

## 参考与验收

- https://github.com/microsoft/NCM-Driver-for-Windows/tree/release_2004/host
- https://github.com/microsoft/NCM-Driver-for-Windows/tree/release_2004/function
- 验收 Host 编译、框架属性、完整签名包、OSS 无凭证下载。安装和 BeeOne 联网另行硬件验证。
