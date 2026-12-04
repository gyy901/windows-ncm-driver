# Windows 正常机 NCM 对照验证

日期：2026-12-03。用户通过已建立的 UU 远程会话授权检查一台已经正常识别 BeeOne 的 Windows 电脑；另一台故障电脑暂时不可访问。本轮仅查询，没有安装/卸载驱动、修改证书、启动安全配置或网络设置。

## 直接观测结果

通过 UU 的远程终端运行只读 PowerShell/CIM/PnP/注册表查询，并指定 BeeOne 源地址执行 ping。未保存机器名称、用户目录或设备完整序列号。

| 项目 | Windows 真机结果 |
| --- | --- |
| 系统 | Windows 10 Pro，ReleaseId=2004 |
| 系统版本 | 10.0.19041，UBR=1，即 19041.1 |
| 设备 | UsbNcm Host Device，Class=Net |
| 硬件 ID | `USB\VID_0525&PID_A4A1&REV_0601`、`USB\VID_0525&PID_A4A1` |
| 实例形式 | `USB\VID_0525&PID_A4A1\BEEONE-<序列号>`，无 MI 后缀 |
| 当前 CompatibleIds | `USB\Class_02&SubClass_0D&Prot_00`、`USB\Class_02&SubClass_0D`、`USB\Class_02` |
| 当前设备状态 | Status=OK，ProblemCode=0 |
| 当前 INF / 节 | `usbncm.inf` / `UsbNcm_Device.NT` |
| 设备/INF 版本、提供商、日期 | 10.0.19041.1 / Microsoft / 04/21/2009 |
| 服务 | UsbNcm，State=Running，Started=True |
| 实际 SYS | `C:\WINDOWS\system32\drivers\UsbNcm.sys` |
| SYS 签名 | Get-AuthenticodeSignature=Valid；Signer 为 Microsoft Windows / Microsoft Corporation |
| 网卡 | 以太网 17，InterfaceDescription=UsbNcm Host Device，ifIndex=73 |
| 网卡状态 / 报告链路速率 | Up / 426.0 Mbps；不是吞吐量实测 |
| IPv4 | 192.168.77.2，无默认网关；本轮未区分静态配置还是 DHCP |
| 设备通信 | `ping -S 192.168.77.2 -n 3 192.168.77.1`：3 发 3 收、0% 丢包、平均 1 ms |

文件 VersionInfo 的 FileVersion/ProductVersion/OriginalFilename 查询为空，因此表中的 10.0.19041.1 特指 PnP/INF 显示版本，不冒充 SYS 版本资源实测值。

## 正常机 INF 内容

只读检查 `%windir%\INF\usbncm.inf` 看到：

```ini
Provider=%Msft%
DriverVer=04/21/2009,10.0.19041.1
%UsbNcm.DeviceDesc%=UsbNcm_Device,USB\MS_COMP_WINNCM
; %UsbNcm.DeviceDesc%=UsbNcm_Device, USB\Class_02&SubClass_0d&Prot_00
AddService=UsbNcm,...
ServiceBinary=%12%\UsbNcm.sys
```

可确认当前使用微软签名的 UsbNcm，且已启动并能传输；尚未核对该 INF 最初是随系统预装、后续导入还是手动选择安装，不能承诺所有 Windows 电脑都有相同现成包。当前 PnP CompatibleIds 不含 MS_COMP_WINNCM；用户历史配置事件的 MatchingDeviceId 却是该项。仅凭这两者不能确定当时是否手动选装，需要对应 SetupAPI 安装历史进一步确认。

## 与项目产物的区别

本项目构建的是 `UsbNcmSample.inf`/`UsbNcmSample.sys` 的参考测试驱动，安装后第三方 INF 通常发布为 oem*.inf。正常机实际使用 `usbncm.inf`/`UsbNcm.sys`，SYS 签名为 Microsoft Windows。不能把本次 Windows 真机成功记作项目自编译测试驱动已通过硬件验收，也不能把 1.0.1 的精确 ID 补充认定为故障机问题已解决。

直接硬件 ID 已证实先前从 Mac 推导的 0525/A4A1/0601 与整设备实例形式。本次只验证这一台 2004 正常机；没有验证另一台、Windows 10 22H2、项目自编译 SYS 或插拔恢复。

## 用户历史事件的解释

用户另提供过“设备更新”记录：usbncm.inf、版本 10.0.19041.1、MS_COMP_WINNCM、DriverRank=0xFF2003、DeviceUpdated=true；以及较早的迁移失败记录，旧候选设备为 VID_0000/PID_3825，迁移状态 0xC0000719。迁移状态不是当前 Device Manager ProblemCode，迁移等级也不是驱动排名；这些历史事件不能代替当前 Status/ProblemCode/服务状态。事件没有提供完整时间线与计算机名，不能直接当作故障机当前证据。

Microsoft 将 0xC0000719 定义为 STATUS_CONTEXT_MISMATCH（上下文不匹配）；本轮不据此诊断签名拒绝、USB 硬件损坏或驱动无法启动。

## 后续对照

用户确认暂时只能访问正常机。本轮对照已经完成。故障机可访问后，优先比较当前 OS build、HardwareIds/CompatibleIds、ProblemCode、实际 INF/节/服务、SYS 路径与签名、服务启动状态和网卡/IP。若设备状态正常再排查地址与链路；若未启动则读取该实例对应的 SetupAPI/Kernel-PnP 最新失败记录。保持正常机现有配置。

参考：[当前问题代码](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/devpkey-device-problemcode)、[Get-PnpDeviceProperty](https://learn.microsoft.com/en-us/powershell/module/pnpdevice/get-pnpdeviceproperty)、[NTSTATUS](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-erref/596a1078-e883-4972-9bbc-49e60bebca55)。

## 2026-12-04 用户反馈补充

用户确认此前的安装关联问题通过设备管理器手动选取 Microsoft → UsbNcm Host Device 解决。成功路径与本记录的微软驱动身份一致，但本次没有提供故障机安装后的系统 build、ProblemCode、联网或插拔证据；上文已实测的通信结果仍仅属于正常机。完整操作与自动化分析见 [新指南](../BeeOne手动关联微软NCM驱动与EXE自动化分析.md)。
