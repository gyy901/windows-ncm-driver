# BeeOne 真机匹配修复

日期：2026-12-03。用户要求读取本机真机 USB 身份，解决 Windows 包已安装但未关联 BeeOne。

文档先行：[实施计划](../plan/实施中/BeeOne真机USB匹配修复.md)。先通过 system_profiler/IORegistry 和 IOUSBLib 缓存描述符确认 0525/A4A1/0601、设备 02/00/00、唯一 NCM IAD 与 0/1 控制/数据接口，随后按微软枚举规则决定绑定单 NCM 设备的精确 REV 硬件 ID。macOS 已识别 en3，DHCP 和 ping 均通过。

改动：共享设备策略与脱敏原始描述符；统一 INF 准备/范围核验脚本在 CAT 签名前加入精确 BeeOne 项和测试网卡名称，保留样例项、不启用泛匹配、不修改离线参考；2004/22H2 保留各自 OS 约束并完整重签打包。manifest/安装状态记录匹配策略；CI 从实际 Driver Store INF 检查新匹配，公开下载复验也核对策略与匹配范围。EXE 版本改为 1.0.1，说明更新；只读 macOS 采集工具保留以便后续固件复验。

本机 Python 14/14 通过，包含真实描述符和复合/其他固件/截断/错误接口、旧 INF 缺项、去 REV/猜 MI/泛类匹配等负向检查。Windows/OSS 验收结果待本轮运行补充。已询问 Windows 测试机可用性；当前宿主 macOS 无法验证 Windows 的驱动选择与内核加载，不冒充完成硬件修复验收。下一步：双目标 CI、产物公开复验、用户 Windows 真机重测。
