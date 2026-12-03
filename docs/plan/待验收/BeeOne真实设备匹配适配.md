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

当前阶段采用方案 3，已向用户请求硬件 ID、兼容 ID、错误代码和系统版本。未取得证据前不发布猜测性匹配，也不指导用户强制选择不兼容的网卡驱动。

取得数据后，在此记录最终匹配方案及理由，再修改构建输入。INF 修改必须发生在生成 CAT/签名前，并完整重建 EXE；不能在已发布包上只改 INF。

## 验收与参考

- CI 继续验证编译、INF/CAT/SYS、安装/卸载与 OSS 下载。
- 真实 Windows + BeeOne 验证：选中目标 INF、设备状态正常、网卡存在、实际通信及插拔通过；云端无硬件时不能替代。
- [Microsoft INF Models](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/inf-models-section)
- [Microsoft USB 标识](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/standard-usb-identifiers)


## 2026-12-03 决策更新

已取得 macOS 直连设备的原始配置描述符，决策由方案 3 转为方案 1：对单一 NCM 功能设备加入 VID/PID/REV 精确匹配，不猜 MI、不开放通用类。细节见 [真机修复计划](../实施中/BeeOne真机USB匹配修复.md) 和 [测试证据](../../testing/BeeOne真机USB与匹配验证.md)。Windows 真实绑定和联网仍待验收，后续按实测结果继续处理。
