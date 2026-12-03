# BeeOne 真机 USB 与匹配验证

日期：2026-12-03。本机为 macOS，BeeOne 通过 USB 直接连接。

## 实测身份与配置

| 项目 | 实测 |
| --- | --- |
| 产品 / 厂商字符串 | BeeOne AI Device / BeeOne |
| VID / PID / bcdDevice | 0525 / A4A1 / 0601 |
| 设备 Class/SubClass/Protocol | 02 / 00 / 00 |
| 配置数 / 当前配置 | 1 / 1 |
| 配置长度 / 接口数 | 94 字节 / 2 |
| IAD | first=0、count=2、功能 02/0D/00 |
| CDC Union | master=0、slave=1 |
| 控制接口 | 0 / alt0，02/0D/00，1 个中断 IN 端点 82 |
| 数据接口 | 1 / alt0 零端点；alt1 为 0A/00/01，bulk IN 81 / OUT 01，各 512 字节 |
| NCM / Ethernet 描述符 | NCM 1.0；最大以太网段 1514 字节 |
| macOS 已加载驱动 | AppleUSBNCMControl / AppleUSBNCMData |
| macOS 网卡与链路 | en3，active，100baseTX full-duplex |
| DHCP / 对端 | 192.168.77.2/24 / 192.168.77.1 |
| ping | 3 发 3 收、0% 丢包，平均 1.274 ms |

脱敏原始描述符位于 `tests/fixtures/beeone-usb-0601.json`，不保存设备序列号。采集只使用 IOUSBLib 缓存接口，没有 USBDeviceOpen、复位、夺占或设备写请求。`system_profiler` 初始出现瞬态 0xe00002be 日志，改用 IORegistry 与缓存描述符后成功取得一致身份/接口，未因此更改设备状态。

复验命令：

```sh
xcrun clang scripts/capture_beeone_usb_macos.c -framework IOKit -framework CoreFoundation -o /tmp/beeone-usb-read
/tmp/beeone-usb-read
ioreg -p IOService -r -n 'BeeOne AI Device' -l
ifconfig en3
ipconfig getpacket en3
ping -c 3 -b en3 192.168.77.1
```

## 匹配决策与边界

本设备两个接口属于同一个 NCM 功能，无额外 USB 功能。设备级 02/00/00 不满足 Windows 自动生成 USB COMPOSITE 的 00 或 EF/02/01 条件。因此以精确 `USB\VID_0525&PID_A4A1&REV_0601` 绑定单 NCM 设备，Host 联合管理两个接口；不猜测 MI_00，不启用通用 NCM 类匹配。该 Windows 硬件 ID 按微软规则由实测描述符推导，尚未从 Windows PnP 列表直接采集。VID/PID 并非 BeeOne 独占，故保留 REV 限制；固件变化须重新取证。

此前 INF 只有样例 `USB\MS_COMP_WINNCM`，缺少上述精确匹配。新增匹配针对已证实的缺口；具体 Windows 之前的兼容 ID、驱动排名、签名加载结果仍未直接观察，不把所有加载失败都归为 INF。

## 构建与自动化验收

本机 Python 14/14、CMake/CTest 结果及 2004/22H2 Windows 编译、签名、实际 EXE 安装/卸载、OSS 下载复测结果将在本轮执行后补充。安装器版本 1.0.1。每套 INF 都须包含同一精确 BeeOne 项及原样例项，22H2 OS decoration 保留。manifest/state 记录匹配策略 `beeone-ncm-0601-v1`。未经过真实 Windows + BeeOne 的绑定/联网，不关闭待处理问题。

## Windows 真机验收

安装对应系统的新 1.0.1 EXE，连接设备后，应在网卡类看到 `BeeOne USB NCM Network Adapter (Test)`。管理员 PowerShell 可收集：

```powershell
$devices = Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -like 'USB\VID_0525&PID_A4A1*' }
$devices | Format-List Status,Class,FriendlyName,InstanceId,Problem
$devices | ForEach-Object {
    Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName DEVPKEY_Device_HardwareIds,DEVPKEY_Device_CompatibleIds,DEVPKEY_Device_ProblemCode,DEVPKEY_Device_DriverInfPath,DEVPKEY_Device_Service
}
Get-NetAdapter | Where-Object InterfaceDescription -like '*BeeOne*' | Format-List *
ping 192.168.77.1
```

关闭标准：目标 INF/SYS 被选中、ProblemCode=0、网卡有效、获取地址并与设备通信、插拔恢复通过；若未通过，结合安装目录 logs 与 `%windir%\INF\setupapi.dev.log` 的该实例段继续定位。CI 没有 BeeOne，不能完成这些硬件项。
