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

本机 Python 14/14、CMake/CTest 1/1 通过。2026-12-03 12:07（北京时间），[运行 47032365495](https://github.com/gyy901/windows-ncm-driver/actions/runs/47032365495) 以 success 结束，构建提交 `586f407b6cad38f799e7f3e0d1af796d82fd15fc`。2004/22H2 两目标均通过 Windows 编译、INF/签名与 catalog 成员校验、中文 EXE 编译、实际安装/重复安装/错误归属拒绝/正常卸载、证书清理和发布前预存资源保护；OSS 下载 EXE 的安装/重复安装/拒绝/卸载重测也通过。安装器版本 1.0.1。每套 INF 都须包含同一精确 BeeOne 项及原样例项，22H2 OS decoration 保留。manifest/state 记录匹配策略 `beeone-ncm-0601-v1`。未经过真实 Windows + BeeOne 的绑定/联网，不关闭待处理问题。

## Windows 真机验收

安装对应系统的新 1.0.1 EXE，连接设备后，应在网卡类看到 `BeeOne USB NCM Network Adapter (Test)`。图形界面采集：

1. Windows 插入 BeeOne，右键开始 → 设备管理器，找到 BeeOne 或相关未知设备。
2. 属性 → 详细信息，分别复制“硬件 ID”“兼容 ID”“设备实例路径”的全部内容；保留任何 MI 后缀或不同 REV。
3. 属性 → 常规，记录完整设备状态及错误代码；Win+R → winver，记录版本与内部版本号。
4. 如果有多个相关节点，分别记录，不只抄产品名称或手工删掉 ID 后缀。

管理员 PowerShell 也可收集：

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


## 发布复验与待验收状态

两目标公开清单均记录 `beeone-ncm-0601-v1` 与 `USB\VID_0525&PID_A4A1&REV_0601`。本机匿名下载 latest/版本 ZIP、EXE、manifest 全通过，ZIP 每套 9 文件哈希核对通过，实际 INF 允许列表与目标 OS decoration 一致。诊断 artifact 中安装状态同样记录策略、Driver Store verified=true，hardware_binding_verified=false。

- Windows 10 version 2004： [1.0.1 固定 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/586f407b6cad38f799e7f3e0d1af796d82fd15fc/47032365495-1/windows-ncm-driver-windows10-2004-x64-Setup.exe) / [固定 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/586f407b6cad38f799e7f3e0d1af796d82fd15fc/47032365495-1/windows-ncm-driver-windows10-2004-x64-Release.zip)。EXE 2456847 字节，SHA256 `ef6fc5f4b695aee99d1f72faf8720e3050a6be85a5eb051dca9eecefe75d5a05`；ZIP 653014 字节，SHA256 `a00884f4ed253ff1a374a6af706ee72f043635c12b79ca0ba4fc8d80ad0274e4`。
- Windows 10 version 22H2： [1.0.1 固定 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/586f407b6cad38f799e7f3e0d1af796d82fd15fc/47032365495-1/windows-ncm-driver-windows10-22h2-x64-Setup.exe) / [固定 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/586f407b6cad38f799e7f3e0d1af796d82fd15fc/47032365495-1/windows-ncm-driver-windows10-22h2-x64-Release.zip)。EXE 2456645 字节，SHA256 `aa30df6eac8234c3b0a529457b420858f6487c8aa2269bf031b4baf6f3240b99`；ZIP 655895 字节，SHA256 `4d617b2f8b683833206065571582fffc3211e5f8dde4c1fa66abba795ffd0366`。

诊断 artifact：`ncm-build-diagnostics-2004-47032365495`、`ncm-build-diagnostics-22h2-47032365495`。已在本机取回，检查两目标 installer-local/installer-oss 的状态、结果和完整日志。Windows 注册检查、精确硬件 ID 检查、资源保护均通过；本轮 CI 无失败。

本机复验命令：

```sh
python3 scripts/verify_public_release.py --expected-target 2004 --manifest-url 'https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json' --expected-commit '586f407b6cad38f799e7f3e0d1af796d82fd15fc'
python3 scripts/verify_public_release.py --expected-target 22h2 --manifest-url 'https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/manifest.json' --expected-commit '586f407b6cad38f799e7f3e0d1af796d82fd15fc'
```

本轮完成了精确匹配代码、双目标包与分发验证。真实 Windows PnP ID、驱动排名、问题代码、内核加载、DHCP/通信与插拔未直接验证，因此相关计划仍待验收、原问题保持待处理。Mac 实测数据和推导 ID 不替代 Windows 直接输出。


## 后续正常 Windows 直接验证

已通过 UU 核实一台 Windows 10 Pro 2004/19041.1 的直接 PnP 硬件 ID 与本记录一致，实例无 MI，微软签名 UsbNcm.sys 运行且 ping BeeOne 成功，详见 [正常机对照](Windows正常机NCM对照验证.md)。这补充了真实 Windows 基准，但没有验证项目自编译 UsbNcmSample，也没有访问故障机；不得把前述匹配缺口当作故障根因定论。
