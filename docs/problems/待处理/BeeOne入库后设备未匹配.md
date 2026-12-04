# BeeOne 入库后设备未匹配

## 用户反馈

2026-12-02，用户在真实 Windows 电脑运行最新 EXE，安装程序完成，Driver Store 看起来已有驱动；设备管理器中的 BeeOne 仍显示“这个设备的驱动程序未安装”。尚未取得设备管理器错误代码、硬件 ID、兼容 ID 和 Windows 具体版本。

## 首次发布证据（修复前）

从 OSS latest manifest 取得固定版本 ZIP，验证 ZIP SHA256 后读取实际生成的 `ncm-reference/UsbNcmSample/UsbNcmSample.inf`：

- 构建提交：`c2d310484c9c00403e2142ddcade4d003084f422`。
- Actions：`46582341677`。
- EXE SHA256：`fcf2ccadc414f189a28f8c3259c1bb5d0a4b9c61e9a48c9cd1f2c05a6aba90b9`。
- 唯一启用的设备匹配项：`USB\MS_COMP_WINNCM`。
- `USB\Class_02&SubClass_0d&Prot_00` 的上游示例匹配项仍为注释，未参与匹配。
- 当前构建脚本修正 catalog 名和签名元数据，但没有加入 BeeOne 专用硬件匹配项。

## 分析与未确认事项

如果 BeeOne 的硬件 ID/兼容 ID 均不含 `USB\MS_COMP_WINNCM`，当前 INF 不会匹配该设备，即使包已成功入库。此路径符合反馈，但不能在缺少真实 ID 和错误代码时断言已经确认根因。

安装/卸载和 Driver Store 验证不能替代真实设备的驱动选择、加载及通信。设备管理器中的“未安装”描述也必须与具体错误代码和 SetupAPI 安装记录一起判断，不直接归因于测试签名。

## 下一步与关闭标准

1. 获取失败设备的全部硬件 ID、兼容 ID、常规页错误代码、Windows 版本/build；复合设备应区分父设备与具体 USB 接口。
2. 将其与已发布 INF 的 Models 匹配项逐项对照，必要时读取 `%windir%\INF\setupapi.dev.log` 中对应实例的记录。
3. 确认设备实际暴露 NCM 功能后，按专项计划选择精确接口匹配或经验证的 NCM 类匹配；修改后重新生成 CAT、签名、打包和发布，不能让用户直接修改已签名包内 INF。
4. 在同一台真实 Windows + BeeOne 上验证绑定的 OEM INF/SYS、设备错误代码、网卡与通信，才能关闭此问题。

## 参考

- [Microsoft：Code 28 与 INF 匹配排查](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/cm-prob-failed-install)
- [Microsoft：驱动包选择过程](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/overview-of-the-driver-selection-process)
- [Microsoft：USB 硬件与兼容 ID](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/standard-usb-identifiers)


## 2026-12-03 真机证据与修复进展

本机 macOS 已连接真实 BeeOne：实测 VID/PID/REV=0525/A4A1/0601，设备类 02/00/00，唯一 NCM IAD 管理接口 0/1；NCM 驱动已加载，DHCP 与 ping 成功。此前 INF 缺少此精确硬件 ID，按方案加入 `USB\VID_0525&PID_A4A1&REV_0601`，不猜 MI 子节点、不开放通用 NCM 类。完整证据和本轮状态见 [真机 USB 与匹配验证](../../testing/BeeOne真机USB与匹配验证.md)。

USB 身份已经取得；Windows 真实 PnP 兼容 ID、错误码、签名加载和联网仍待 Windows 测试机验证。代码匹配缺口修复后仍保持本问题待处理，按既定关闭标准完成实机验证后归档。

匹配修复已通过运行 [47032365495](https://github.com/gyy901/windows-ncm-driver/actions/runs/47032365495) 双目标编译、真实 Driver Store 精确 ID 检查、安装卸载和 OSS 下载回归，1.0.1 已发布。用户正按说明采集 Windows 实际 ID/错误码；尚无 Windows 绑定/加载实测，不满足关闭标准。


## 2026-12-03 正常 Windows 对照与判断校正

用户开放正常机 UU 会话，已直接核实 Windows 10 Pro 2004/19041.1 上 BeeOne 硬件 ID=0525/A4A1/0601，整设备实例无 MI，Status=OK、ProblemCode=0，微软签名有效的 UsbNcm.sys 服务正在运行；网卡 Up、192.168.77.2，与设备 ping 三次全通。其驱动为 usbncm.inf/UsbNcm，不是项目 UsbNcmSample。详见 [正常机对照](../../testing/Windows正常机NCM对照验证.md)。

因此精确 VID/PID 缺项不能再作为故障机根因的既定结论，1.0.1 是候选匹配改进。历史“设备无法迁移”及 DeviceUpdated=true 事件也不能代替当前状态。故障机暂不能访问，根因仍待其当前 ProblemCode、实际驱动/签名/服务和 IP 状态。问题保持待处理，不在正常机上替换驱动或修改系统安全设置。

## 2026-12-04 手动安装关联已解决（用户反馈）

用户明确给出成功方法：设备管理器黄色 BeeOne → 更新驱动 → 浏览我的电脑 → 从可用列表选取 → 网络适配器 → Microsoft → UsbNcm Host Device → 确认安装。原“无法关联/未安装”已有经用户确认的解决路径，不再笼统称为完全无解或只等待根因。

该结果支持使用本机微软驱动的关联工具方案，不能证明 1.0.1 自编译包起效，也没有证明精确 ID 缺项是根因。故障机安装后的 build、ProblemCode、联网和插拔尚未补充，按原关闭标准保留待处理，仅跟踪这些剩余验收。操作指南与 EXE 分析见 [新文档](../../BeeOne手动关联微软NCM驱动与EXE自动化分析.md)；新工具尚未实现。
