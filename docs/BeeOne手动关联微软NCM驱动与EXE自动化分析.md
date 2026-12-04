# BeeOne 手动关联微软 NCM 驱动与 EXE 自动化分析

更新日期：2026-12-04。

## 结论与适用范围

用户已确认：在设备管理器中为带黄色感叹号的 BeeOne 手动选取 **Microsoft → UsbNcm Host Device** 后，可以完成驱动安装。

**可以将此流程做成 EXE。推荐使用 Windows 驱动安装接口，为特定 BeeOne 设备关联本机现有的微软 NCM 驱动。** 本文为操作总结和可行性分析；该自动关联 EXE 尚未实现，现有 1.0.1 是另一套自编译参考测试驱动安装包。

本项目实测 BeeOne 的身份为：

```text
USB\VID_0525&PID_A4A1&REV_0601
USB\VID_0525&PID_A4A1
```

已观察到的固件是单个 NCM 功能，控制/数据接口为 0/1，Windows 实例没有 MI 后缀。本指南针对该设备，不用于把任意未知 USB 设备强行安装为网卡。其他固件 REV 或带 MI 的设备应重新核对接口。

## 手动安装步骤

1. 将 BeeOne 通过 USB 连接到 Windows 电脑。
2. 右键“开始”，打开 **设备管理器**。
3. 找到带黄色感叹号的 **BeeOne** 设备，右键选择 **更新驱动程序**。
4. 选择 **浏览我的电脑以查找驱动程序**。
5. 选择 **让我从计算机上的可用驱动程序列表中选取**。
6. 在设备类型中选择 **网络适配器**，进入下一步。
7. 在厂商列表选择 **Microsoft**，在型号列表选择 **UsbNcm Host Device**（用户界面也可能显示为 `usbncm host device`）。
8. 点击 **下一步/确认安装**，等待完成；如出现管理员权限提示，按测试电脑的权限要求完成提升。
9. 返回设备管理器，检查 BeeOne 是否已出现在“网络适配器”分类、黄色感叹号是否消失，并查看属性“常规”页的设备状态。

不同 Windows 显示语言或设备当前分类可能略过设备类型页，按上述选择路径找到同一厂商/型号即可。若型号列表没有该项目，不要选名称相似的其他网卡；先确认这台系统是否具有完整、适用的微软 NCM 驱动包。若出现兼容性提示，先核对目标确为上述 BeeOne 和已验证 NCM 功能，不能将此步骤泛化为忽略所有驱动警告。

## 安装后如何验证

分三层确认，避免把安装提示当作联网成功：

| 层次 | 检查项 | 正常机已取得的结果 |
| --- | --- | --- |
| 设备关联 | 当前 INF、设备分类、服务 | `usbncm.inf`、Net、`UsbNcm` |
| 驱动启动 | 设备状态、ProblemCode、服务状态 | Status=OK、ProblemCode=0、Running |
| 网络通信 | 网卡存在且 Up、IP、与 BeeOne 通信 | `192.168.77.2`，到 `192.168.77.1` 三次 ping 成功 |

正常机为 Windows 10 Pro 2004/19041.1，使用微软签名验证有效的 `C:\Windows\System32\drivers\UsbNcm.sys`。这证明这套微软驱动能在该真机运行，但不表示所有 Windows 镜像都自带相同完整包，也不表示项目自编译驱动已通过硬件验收。详见 [正常机实测记录](testing/Windows正常机NCM对照验证.md)。

可选的只读检查命令（PowerShell）：

```powershell
$beeDevices = @(Get-PnpDevice -PresentOnly | Where-Object {
    $_.InstanceId -like 'USB\VID_0525&PID_A4A1*'
})
$beeDevices | Format-List Status,Class,FriendlyName,InstanceId
$beeDevices | ForEach-Object {
    Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName `
        DEVPKEY_Device_HardwareIds,DEVPKEY_Device_CompatibleIds,`
        DEVPKEY_Device_ProblemCode,DEVPKEY_Device_DriverInfPath,DEVPKEY_Device_Service |
        Format-List KeyName,Data
}
Get-NetAdapter | Where-Object InterfaceDescription -like '*UsbNcm*' |
    Format-List Name,InterfaceDescription,Status,ifIndex
```

上面按 VID/PID 宽筛只是采集，不能直接用于自动安装的目标允许列表。网络地址确认后，可执行 `ping 192.168.77.1`；如果有多个同网段网卡，应像此前实测一样以正确 BeeOne 源地址测试，例如 `ping -S 192.168.77.2 -n 3 192.168.77.1`。地址以当前配置为准，不能假定所有机器固定为 .2；ping 不通时还应区分 IP、路由、对端与驱动问题。

本次用户反馈确认“手动选取后安装成功”，未额外提供该故障机安装后的 ProblemCode、系统 build、联网及插拔结果。不要将正常机已有的 ping 结果记到故障机上。

## 为什么手动选取可以奏效

这次操作的关键是 **为指定设备显式选择现有驱动**。它和“把第三方驱动包加入 Driver Store，再让 Windows 自动匹配”是不同动作。

我们在正常机观察到，当前兼容 ID 是 `USB\Class_02&SubClass_0D&Prot_00` 等 NCM 类标识，而该机 `usbncm.inf` 启用的 Models 项为 `USB\MS_COMP_WINNCM`，通用 NCM 类项仍被注释。这与“自动匹配未完成、手动按网络类别选中后成功”相符。**这是基于已有证据的解释，不能取代故障机的 SetupAPI 安装日志，也不能据此断言所有系统版本行为一致。**

旧事件里的“设备无法迁移”是历史设置迁移记录，不能直接认定当前驱动无法启动；应看安装后的当前状态。

## EXE 的实现方案比较

| 方案 | 能否复现 | 评价 |
| --- | --- | --- |
| 模拟鼠标操作设备管理器 | 可以尝试 | 易受语言、分辨率、窗口和确认对话框影响，不建议用于正式安装器 |
| 封装 `pnputil /add-driver ... /install` | 不保证 | 受匹配和排名约束，不等价于手动指定列表项 |
| 安装项目自编译 `UsbNcmSample` | 属于不同方案 | 现有测试包仍有测试签名与硬件验收边界，并非这次用户确认的成功路径 |
| 原生 EXE 调用 SetupAPI/NewDev，选择本机微软 NCM 节点 | 可行，推荐 | 能针对单个设备实例执行明确选择，仍须原型和真机验收 |

微软明确说明，PnPUtil 的 `/install` 不会把非最高排名驱动强制装到设备上。因此，仅再封装一次原有 PnPUtil 命令不能保证解决本问题。[PnPUtil 官方说明](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax)

### 推荐程序流程

```text
启动中文 EXE，取得管理员权限
  → 识别已验证 BeeOne 实例与 NCM 功能形态
  → 检查该实例是否已正常使用微软 NCM；正常则返回“已就绪”
  → 查找本机已有的微软 NCM 驱动节点并校验来源与完整性
  → 显示将关联的设备、驱动及操作结果
  → 为该设备显式安装选定的驱动节点
  → 检查当前 INF/服务、设备启动状态与网卡
  → 报告关联/启动/联网各自结果，保留日志及重启提示
```

1. **定位设备。** 复用现有 C++17/SetupAPI 设备探测基础，初版仅自动处理已实测 `USB\VID_0525&PID_A4A1&REV_0601` 和单 NCM 功能形态。不能只看“BeeOne”字符串或 VID/PID；遇到其他 REV、额外 USB 功能或 MI 子节点时应停止并给出诊断，多个设备需明确逐实例处理。
2. **查找候选驱动。** 使用网络适配器类候选列表和 `SetupDiEnumDriverInfo` 枚举节点，由 `SetupDiGetDriverInfoDetail` 取得 INF 路径与安装节，再核对提供商、适用架构/系统和包签名。显示名仅作为辅助，不能单凭 `UsbNcm Host Device` 名字认定安全或正确。未知设备可能尚未属于 Net 类，原型必须验证这一初始状态下的类别列表选择和节点关联。
3. **指定节点安装。** `DiInstallDevice` 接受目标设备信息和显式 `SP_DRVINFO_DATA`，适合“指定设备使用指定现有驱动”的需求；传空驱动参数又会回到自动最佳匹配，不能代替本次需求。[DiInstallDevice 官方接口](https://learn.microsoft.com/en-us/windows/win32/api/newdev/nf-newdev-diinstalldevice)
4. **独立核验结果。** API 返回成功后仍要检查设备 ProblemCode、实际 INF/服务和网卡，正确处理 NeedReboot；重启需求显示给用户，不自动重启。联网检查作为独立结果，不能因为暂时没有 DHCP 地址就报整个驱动关联失败。

`SetupDiBuildDriverInfoList` 支持类别驱动列表 `SPDIT_CLASSDRIVER`；还可通过 `DI_ENUMSINGLEINF` 与 DriverPath 限定单个 INF。只枚举 `SPDIT_COMPATDRIVER` 可能仍看不到需要手动选的节点。设备列表、类别集合与候选节点必须按 API 要求关联，不能把另一集合的结构体直接拿来安装。[驱动列表接口](https://learn.microsoft.com/en-us/windows/win32/api/setupapi/nf-setupapi-setupdibuilddriverinfolist)、[安装参数](https://learn.microsoft.com/en-us/windows/win32/api/setupapi/ns-setupapi-sp_devinstall_params_w)、[驱动详情](https://learn.microsoft.com/en-us/windows/win32/api/setupapi/nf-setupapi-setupdigetdriverinfodetailw)

### 前提与失败处理

- **管理员和架构：** Windows 10 x64 使用原生 x64 安装后端；微软文档指出 32 位进程在 64 位系统调用该安装函数会遇到 `ERROR_IN_WOW64`。可以用 Inno 做外壳，但实际后端必须符合架构要求。
- **系统已有驱动：** 本机须存在可用且适用的微软 NCM 包。若缺少，只显示缺少原因和正规恢复/获取途径；初版不静默下载不明 SYS、不从另一台电脑随意复制，也不自动改装测试驱动。
- **签名边界：** 使用本机有效的微软驱动，无需为这个方案新增测试证书或开启测试签名模式。EXE 自身的发布签名是另一件事，正式分发仍应有代码签名；不能声称“所有 Windows 都零提示”。
- **恢复与卸载：** 先保存同一实例原驱动、状态和安装日志信息。失败后尽力恢复原关联；原本无驱动或恢复失败时给出明确结果，不承诺原子回滚。工具卸载只清理自己的程序，不删除系统微软驱动包；恢复原关联应是独立功能。
- **可诊断性：** 保存阶段、耗时、Win32 错误码、所选 INF/节、前后状态、重启要求及 `setupapi.dev.log` 位置。对外反馈日志时可去掉设备序列号。

以上是推荐设计，尚未实测这些 API 组合能在项目目标系统上完全复现本次手工流程。尤其是从未知类设备切换到 Net 类候选的处理，必须先做原型。

## 建议开发与验收范围

建议新增独立的“BeeOne 微软 NCM 关联工具”，与现有参考驱动测试包区分。第一版只做本机既有微软驱动关联；保留中文界面、单文件 EXE、管理员提升、幂等检查、安装日志和明确退出状态。

2004 与 22H2 各安排真机验证：从黄色感叹号到关联/启动/通信、已经正常时重复运行、未连接设备、多个设备、错误 REV/接口、缺包、损坏或无效签名、无管理员权限、失败恢复及重启需求。CI 编译和无硬件测试不能代替这些真机项。

未来如要实现，按 [待实施方案](plan/待实施/微软NCM自动关联工具.md) 先做原型，再决定接入现有安装向导。本轮没有新增 EXE、改动驱动代码或重新发布 OSS。
