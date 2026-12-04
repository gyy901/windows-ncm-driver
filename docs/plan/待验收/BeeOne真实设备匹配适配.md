# BeeOne 真实设备匹配适配

## 问题与背景

2026-12-02 用户反馈实际设备在最新 EXE 安装后仍提示未安装驱动。已验证发布包只启用上游 `USB\MS_COMP_WINNCM` 匹配；尚无 BeeOne 的真实硬件/兼容 ID。详见 [问题记录](../../problems/待处理/BeeOne入库后设备未匹配.md)。

## 需求拆解

- 确认 Driver Store 入库与具体设备驱动选择的差异。
- 采集真实 Windows、问题代码、USB 设备与接口标识；核对 NCM 功能形态。
- 根据证据修正匹配并重建签名包，保留安装/卸载与公开下载回归。
- 补做真实设备绑定、加载和联网验收。

## 方案比较

1. **加入真实 VID/PID/接口硬件 ID**：范围明确，适合 BeeOne 专用适配；必须知道正确接口及确认该接口是 NCM，不能将整个复合设备误绑到网络驱动。
2. **启用通用 NCM 类兼容 ID**：适用于确实上报对应 NCM class/subclass/protocol 的设备；范围会扩展到其他 NCM 设备，需验证接口描述符和适配范围。
3. **保持样例 INF，先获取证据**：不能立即修复设备绑定，但避免猜测 VID/PID、误绑接口或把非 NCM 功能当成 NCM。

## 当前决策

2026-12-03 根据真实 Mac USB 描述符采取方案 1：单 NCM 功能设备精确 `USB\VID_0525&PID_A4A1&REV_0601`，不猜 MI、不开放通用类。INF 在 CAT/签名前修改并完整重建，1.0.1 已经双目标发布与自动验收。Mac DHCP/ping 已通过；Windows 实机绑定/加载/联网尚未直接观察。详细范围与证据见 [真机修复计划](BeeOne真机USB匹配修复.md)。

## 验收与参考

- CI 继续验证编译、INF/CAT/SYS、安装/卸载与 OSS 下载。
- 真实 Windows + BeeOne 验证：选中目标 INF、设备状态正常、网卡存在、实际通信及插拔通过；云端无硬件时不能替代。
- [Microsoft INF Models](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/inf-models-section)
- [Microsoft USB 标识](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/standard-usb-identifiers)


## 2026-12-03 决策更新

已取得 macOS 直连设备的原始配置描述符，决策由方案 3 转为方案 1：对单一 NCM 功能设备加入 VID/PID/REV 精确匹配，不猜 MI、不开放通用类。细节见 [真机修复计划](BeeOne真机USB匹配修复.md) 和 [测试证据](../../testing/BeeOne真机USB与匹配验证.md)。Windows 真实绑定和联网仍待验收，后续按实测结果继续处理。


## 正常 Windows 对照后的补充

已验证一台 2004/19041.1 使用微软 UsbNcm 正式签名 SYS 正常加载与通信，精确硬件 ID 和整设备实例形式也已由 Windows 直接确认。但这不是自编译 UsbNcmSample 的验收，另一故障机尚不能访问；当前不将 VID/PID 精确匹配认定为根因。后续先按 [微软 NCM 对照路线](../待决策/正常机微软NCM驱动对照路线.md) 比较故障机，再决定实现方案。

## 2026-12-04 手工解决与后续方向

用户确认指定 Microsoft/UsbNcm Host Device 后可安装成功。原精确匹配测试包不是该成功路径的证明；Windows 关联已获用户确认，故障机启动/通信/插拔数据仍待收集。自动化按 [独立微软 NCM 工具计划](../待实施/微软NCM自动关联工具.md) 考虑，尚未实现。
