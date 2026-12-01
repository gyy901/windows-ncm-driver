# Function 示例旧 WDF 符号依赖

## 现象与证据

2026-12-01，运行 `46568806253` 的 2004 Function 示例链接报 `kusbfnclasslib.lib ... unresolved external symbol WdfFunctions_01015`。它链接 19041 库，使用 KMDF 1.31，尚未完成设备端 ABI 验证。

## 当前处理

本轮用户目标为 Windows PC 的 USB Host，发布范围依照计划限定为 Host。Function 源码仍保留，暂不构建或发布；没有添加符号别名来掩盖链接问题。

## 后续

若确有 Windows USB Function 设备需求，在匹配的 VS2019/WDK 环境复现，核对微软 class library 的 WDF 绑定要求，并在实际设备端完成安装和通信测试后再启用发布。
