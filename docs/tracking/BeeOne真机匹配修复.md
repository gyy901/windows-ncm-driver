# BeeOne 真机匹配修复

日期：2026-12-03。用户要求读取本机真机 USB 身份，解决 Windows 包已安装但未关联 BeeOne。

文档先行：[实施计划](../plan/待验收/BeeOne真机USB匹配修复.md)。先通过 system_profiler/IORegistry 和 IOUSBLib 缓存描述符确认 0525/A4A1/0601、设备 02/00/00、唯一 NCM IAD 与 0/1 控制/数据接口，随后按微软枚举规则决定绑定单 NCM 设备的精确 REV 硬件 ID。macOS 已识别 en3，DHCP 和 ping 均通过。

改动：共享设备策略与脱敏原始描述符；统一 INF 准备/范围核验脚本在 CAT 签名前加入精确 BeeOne 项和测试网卡名称，保留样例项、不启用泛匹配、不修改离线参考；2004/22H2 保留各自 OS 约束并完整重签打包。manifest/安装状态记录匹配策略；CI 从实际 Driver Store INF 检查新匹配，公开下载复验也核对策略与匹配范围。EXE 版本改为 1.0.1，说明更新；只读 macOS 采集工具保留以便后续固件复验。

本机 Python 14/14 通过，包含真实描述符和复合/其他固件/截断/错误接口、旧 INF 缺项、去 REV/猜 MI/泛类匹配等负向检查。Windows/OSS 自动验收已通过运行 [47032365495](https://github.com/gyy901/windows-ncm-driver/actions/runs/47032365495)，详见后文。已询问 Windows 测试机可用性；当前宿主 macOS 无法验证 Windows 的驱动选择与内核加载，不冒充完成硬件修复验收。下一步：双目标 CI、产物公开复验、用户 Windows 真机重测。

用户随后询问 Windows 真机如何采集 ID，已提供设备管理器“硬件 ID/兼容 ID/设备实例路径”、常规页错误码与 winver 采集方法。尚未提供 Windows 远程环境或直接 PnP 输出；继续完成安装包，不以 Mac 结果代替 Windows 加载结论。


最终代码/分发验收：2026-12-03 12:07（北京时间），[47032365495](https://github.com/gyy901/windows-ncm-driver/actions/runs/47032365495) success，提交 `586f407b6cad38f799e7f3e0d1af796d82fd15fc`。两目标编译、签名、INF、1.0.1 EXE 全流程与资源保护、OSS 下载重测均通过；本机两目标 latest/固定版本公开下载和实际 INF 允许列表复验通过，已取回两套诊断 artifact。每套发布 9 文件，状态记录策略且 hardware_binding_verified=false。详细固定链接和哈希见 [真机验证记录](../testing/BeeOne真机USB与匹配验证.md)。

源码和文档已同步，已将本轮计划与原适配决策转为待验收；原问题不关闭。下一步依用户 Windows ID/错误码对照真实枚举与驱动加载，再完成联网和插拔。
