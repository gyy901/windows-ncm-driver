# BeeOne Windows NCM 驱动：编译、下载、安装与验证指南

适用读者：需要触发构建、下载并在 Windows 测试机安装驱动的开发和测试人员。

当前提供 **Windows 10 2004（build 19041）与 Windows 10 22H2（build 19045）两套 x64 目标**。2004 安装器要求 x64、build 19041 及以上，22H2 安装器要求 x64、build 19045 及以上；其他系统版本的实际驱动兼容性仍需分别验证。当前产物是 Microsoft NCM Host **测试签名参考驱动**，安装器 EXE 未做正式 Authenticode 签名。BeeOne 专用硬件 ID 适配、真实 Win10 2004 驱动加载和联网尚未完成验收。

已通过的验证包括：Windows 云端编译、EXE 安装/重复安装、Driver Store 入库、卸载、证书清理、预存资源保留，以及从 OSS 下载 EXE 后再次安装/卸载。**驱动包入库成功，不等于 BeeOne 已匹配并能联网。**

## 1. 编译触发方式

### 1.1 在 GitHub 页面手动触发（推荐）

1. 打开 [Windows NCM Driver 仓库](https://github.com/gyy901/windows-ncm-driver)。需要使用对仓库有写权限的 GitHub 账号。
2. 进入 [Actions 工作流页面](https://github.com/gyy901/windows-ncm-driver/actions/workflows/windows-10-2004-ncm.yml)。
3. 选择 **Build and publish Windows 10 NCM (2004 and 22H2)**，点击 **Run workflow**。
4. 分支选择 **main**，再点击 **Run workflow**。
5. 打开本次运行，等待整个工作流显示绿色 **Success**。
6. 在运行页的 **Summary → Public OSS download** 查看安装程序、ZIP 和 manifest 链接。

工作流会自动编译驱动和诊断工具，生成 EXE，执行安装/卸载检查，上传 OSS，再下载 EXE 重测。单个“编译”步骤成功还不足以证明发布完成，应以整次运行成功为准。

### 1.2 代码推送触发

代码变更推送到 `main` 会自动触发。只有 Markdown 文件变更时不会自动编译；文档更新后如需重新构建，使用手动触发。

### 1.3 使用 GitHub CLI（可选）

在已安装 GitHub CLI、已登录且有仓库写权限的电脑上执行：

```sh
gh workflow run windows-10-2004-ncm.yml --repo gyy901/windows-ncm-driver --ref main
gh run list --workflow windows-10-2004-ncm.yml --repo gyy901/windows-ncm-driver
```

从列表取得本次 Run ID 后，用下面的命令观察结果；将 `RUN_ID` 替换为实际数字：

```sh
gh run watch RUN_ID --repo gyy901/windows-ncm-driver --exit-status
```

## 2. 安装程序下载方式

### 2.1 直接下载

| 文件 | 用途与下载地址 |
| --- | --- |
| EXE 安装程序 | [下载最新 Windows x64 安装程序](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/windows-ncm-driver-windows10-2004-x64-Setup.exe)，通常选这个 |
| ZIP 完整驱动包 | [下载最新 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/windows-ncm-driver-windows10-2004-x64-Release.zip)，用于检查文件或手动部署 |
| 发布清单 | [查看最新 manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json)，包含提交、运行编号、大小、SHA-256 和版本地址 |

链接为 OSS 公开 HTTPS 地址，下载不需要 AccessKey 或飞书/GitHub 登录。`latest` 会随后续发布更新；需要复现某次构建时，使用该次 Actions Summary 或 manifest 中的版本链接。

### 2.2 下载并校验 SHA-256（推荐）

在 Windows PowerShell 执行以下命令。它先读取发布清单，再从清单指向的固定版本地址下载安装器，避免下载期间 latest 更新导致包和哈希不一致：

```powershell
$ManifestUrl = 'https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json'
$Manifest = Invoke-RestMethod -Uri $ManifestUrl
$DownloadDir = Join-Path $env:USERPROFILE 'Downloads'
New-Item -ItemType Directory -Force -Path $DownloadDir | Out-Null
$InstallerPath = Join-Path $DownloadDir $Manifest.installer.filename
Invoke-WebRequest -Uri $Manifest.installer.versioned_download_url -OutFile $InstallerPath
$ActualHash = (Get-FileHash -LiteralPath $InstallerPath -Algorithm SHA256).Hash.ToLowerInvariant()
if ($ActualHash -ne $Manifest.installer.sha256) { throw '安装程序 SHA-256 不一致，请停止安装并重新下载' }
Get-Item -LiteralPath $InstallerPath | Select-Object FullName, Length
$ActualHash
```

作为已验收版本参考，2026-12-01 的 [运行 46582341677](https://github.com/gyy901/windows-ncm-driver/actions/runs/46582341677) 对应：

- [固定版本 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/c2d310484c9c00403e2142ddcade4d003084f422/46582341677-1/windows-ncm-driver-windows10-2004-x64-Setup.exe)。
- 大小：2455444 字节。
- SHA-256：`fcf2ccadc414f189a28f8c3259c1bb5d0a4b9c61e9a48c9cd1f2c05a6aba90b9`。

这组数值只对应上述固定版本，不应用于之后更新的 latest。

## 3. 如何安装

### 3.1 安装前确认

使用专用 Windows 测试机和有管理员权限的账号。可运行 `winver` 查看系统版本，在“设置 → 系统 → 关于”确认是 x64 系统。

当前安装器没有正式代码签名，Windows 可能显示未知发布者或拦截提示。应先确认下载来源和哈希，并按公司测试机策略处理；不要为了运行安装器而关闭全局安全防护。

### 3.2 交互安装

1. 双击下载的 `windows-ncm-driver-windows10-2004-x64-Setup.exe`。
2. 在 UAC 管理员权限提示中确认提升权限。
3. 阅读测试版本说明，按向导选择安装目录。默认目录是：

```text
C:\Program Files\BeeOne NCM Test Driver
```

4. 在任务选择页明确勾选 **在此测试机上信任本次构建的测试证书（测试版安装必选）**，然后继续安装。未勾选会被拒绝；每次安装都需要重新选择。
5. 安装器会将本包的测试证书加入本机 Root/TrustedPublisher 存储，调用 PnPUtil 把驱动加入 Driver Store，并尝试更新匹配的设备。
6. 默认向导为简体中文。文件复制后会显示滚动进度和具体驱动安装/验证阶段，耗时写入安装目录 `logs/Install.log`。等待向导完成，再按下一节检查结果。没有匹配设备时，也可能完成驱动入库；这不代表设备已经绑定。

安装器不自动开启 Windows 测试签名模式、不修改 Secure Boot。加载测试驱动仍可能需要测试机的额外配置和重启，应由测试负责人根据实际设备错误及公司策略确认；不要把“已信任证书”等同于“内核一定允许加载”。

### 3.3 静默安装（测试人员可选）

在管理员 Windows PowerShell 中执行；按实际下载位置修改路径：

```powershell
$InstallerPath = Join-Path $env:USERPROFILE 'Downloads\windows-ncm-driver-windows10-2004-x64-Setup.exe'
$Process = Start-Process -FilePath $InstallerPath -Wait -PassThru -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /TASKS=trusttestcert'
$Process.ExitCode
```

非零错误码应结合安装日志排查；若返回 `3010`，表示需要重启。即使返回 `0`，也应继续核验 Driver Store 和设备状态。

### 3.4 日志与卸载

默认目录下：

- `driver-install-state.json`：记录来源提交、实际 OEM INF 名称、驱动入库检查和新增证书归属。
- `logs\Install.log`：驱动安装日志。
- `payload\`：驱动、公开证书、许可证和诊断工具。

如修改了安装目录，下文命令中的路径也要同步修改。安装失败时先保留上述日志和状态文件。

需要卸载时，在“设置 → 应用”中选择 **BeeOne NCM Host Driver (Test Build)** 卸载，或运行安装目录中的 `unins000.exe`。卸载会检查归属，只清理自有驱动包及本次新增证书；预先存在的相同驱动和证书会保留。不要手工删除或修改归属记录来强制卸载。

## 4. 如何验证驱动已安装

### 4.1 第一层：确认驱动包已加入 Driver Store

以管理员身份打开系统自带的 **Windows PowerShell**，执行：

```powershell
$InstallDir = Join-Path $env:ProgramFiles 'BeeOne NCM Test Driver'
$StatePath = Join-Path $InstallDir 'driver-install-state.json'
$State = Get-Content -LiteralPath $StatePath -Raw | ConvertFrom-Json
$State | Select-Object commit, published_inf, driver_store_verified, hardware_binding_verified, reboot_required

$Packages = @(Get-WindowsDriver -Online -All | Where-Object { $_.Driver -eq $State.published_inf })
if ($Packages.Count -ne 1) { throw '未找到状态记录对应的 Driver Store 驱动包' }
$Packages | Select-Object Driver, OriginalFileName, ProviderName, ClassName, Version

$StoredHash = (Get-FileHash -LiteralPath $Packages[0].OriginalFileName -Algorithm SHA256).Hash.ToLowerInvariant()
if ($StoredHash -ne $State.inf_sha256) { throw 'Driver Store 中的 INF 与安装记录不一致' }
'Driver Store 驱动包存在，INF 哈希一致'
```

判断标准：状态记录存在、`driver_store_verified` 为 `true`，系统能查到 `published_inf` 对应的包，并且 INF 哈希一致。**只看到安装目录或状态文件存在还不够。**

`hardware_binding_verified` 由安装器记录为 `false`，表示它没有执行硬件绑定验收；该字段不会在接入设备后自动更新，也不能单独用来判断设备是否故障。实际设备结果按下面两层检查记录。

也可运行：

```powershell
pnputil /enum-drivers
```

在输出中查找状态记录对应的 `oem数字.inf` 和原始名称 `UsbNcmSample.inf`。OEM 编号由各台电脑分配，不要照抄 CI 中的 `oem13.inf`。本指南不使用仅较新 Windows 支持的 `/enum-drivers /files` 参数。

### 4.2 第二层：确认 BeeOne 实际绑定了此驱动

1. 将 BeeOne 接入目标 Windows 电脑，打开设备管理器。
2. 根据插拔前后的变化和硬件 ID 定位设备；它可能出现在“网络适配器”或“其他设备”中，名称不一定含 BEEONE。
3. 在设备属性中检查“常规”状态，确认是否有黄色感叹号或错误代码。
4. 在“详细信息 → INF 名称”中核对是否等于安装记录的 `published_inf`；在“驱动程序详细信息”中检查是否使用 `UsbNcmSample.sys`。

设备存在、无错误且绑定的 INF/SYS 正确，才能继续评估实际加载状态。若仍使用其他驱动，说明不能仅凭 Driver Store 已入库判断绑定成功。当前包保留上游示例硬件 ID，尚未完成 BeeOne 专用匹配；应采集证据后反馈开发，不要盲目强制替换设备驱动。

辅助采集 USB 证据：

```powershell
$Detector = Join-Path $InstallDir 'payload\beeone-detector\beeone-detector.exe'
& $Detector --json
& $Detector --all
```

探测器只识别 PnP 属性和 USB 连接，不验证网卡驱动是否已经绑定。它的退出码 `0` 也不能作为驱动安装成功的结论。

### 4.3 第三层：验证网卡及通信

在确认设备绑定后，再查看网卡和地址：

```powershell
Get-NetAdapter | Format-Table Name, InterfaceDescription, Status, ifIndex
Get-NetIPAddress -AddressFamily IPv4 | Format-Table InterfaceAlias, InterfaceIndex, IPAddress
```

按实际设备信息定位对应网卡，检查状态和地址配置；需要连接设备时，使用 BeeOne 的实际地址及业务协议验证。若设备支持 ICMP，可辅助执行：

```powershell
$BeeOneIp = Read-Host '输入 BeeOne 的实际 IP 地址'
Test-Connection -ComputerName $BeeOneIp -Count 2
```

Ping 不通还可能与地址、路由、设备端服务或 ICMP 策略有关，应结合日志排查。当前项目尚未完成真实 BeeOne 联网验收，不提供猜测的默认 IP。

### 4.4 结果应怎样记录

| 已取得的证据 | 可以确认的结论 |
| --- | --- |
| 安装器完成、文件落盘 | 安装流程已执行，仍需查 Driver Store |
| Driver Store 查询和 INF 哈希通过 | 驱动包已入库 |
| 实际设备绑定对应 INF/SYS、设备状态正常 | 设备绑定/加载检查通过 |
| 对应网卡和实际业务通信通过 | 本轮硬件与网络验收通过 |

反馈问题时保留 Windows 版本、Actions Run ID/构建提交、安装日志、状态 JSON、设备硬件 ID、设备管理器错误代码及 USB 探测输出。

## 5. 参考链接

- [项目仓库与 README](https://github.com/gyy901/windows-ncm-driver)。
- [Actions 编译与发布入口](https://github.com/gyy901/windows-ncm-driver/actions/workflows/windows-10-2004-ncm.yml)。
- [已通过的 EXE 端到端运行 46582341677](https://github.com/gyy901/windows-ncm-driver/actions/runs/46582341677)。
- [项目安装器说明](https://github.com/gyy901/windows-ncm-driver/tree/main/installer)。
- [项目 EXE 端到端测试记录](https://github.com/gyy901/windows-ncm-driver/blob/main/docs/testing/EXE%E5%AE%89%E8%A3%85%E7%A8%8B%E5%BA%8F%E7%AB%AF%E5%88%B0%E7%AB%AF%E9%AA%8C%E8%AF%81.md)。
- [GitHub：手动运行工作流](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)。
- [Microsoft：PnPUtil 命令与版本要求](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax)。
- [Microsoft：Get-WindowsDriver](https://learn.microsoft.com/en-us/powershell/module/dism/get-windowsdriver)。
- [Microsoft：测试签名驱动](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/test-signing)。
- [Microsoft NCM 上游 release_2004](https://github.com/microsoft/NCM-Driver-for-Windows/tree/release_2004)。

维护说明：本文依据项目安装器、发布脚本和实际运行记录编写，更新于 2026-12-01。后续版本的提交、大小和哈希以对应发布 manifest 为准。


## Windows 10 22H2 构建目标

Actions 一次运行分别生成 2004 与 22h2 两套 x64 ZIP/中文 EXE，Job Summary 按目标提供地址。22H2 最低 build 19045，独立默认目录 `BeeOne NCM Test Driver 22H2`；2004 的原下载地址和目录保留。两目标均使用 19041 API 基线；不将 22H2 构建成功视为 BeeOne 设备已匹配或已联网。

22H2 发布位置为 `https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/`；最终下载地址与是否验收成功以 [22H2 测试记录](testing/Windows10-22H2构建端到端验证.md) 为准。公开复验时增加 `--expected-target 22h2` 并使用该目录的 manifest。历史 2004 固定版本链接保持有效。


22H2 双目标运行 [47030315604](https://github.com/gyy901/windows-ncm-driver/actions/runs/47030315604) 已成功验收：[22H2 中文 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/windows-ncm-driver-windows10-22h2-x64-Setup.exe)、[22H2 完整 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/windows-ncm-driver-windows10-22h2-x64-Release.zip)、[22H2 manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/manifest.json)。此前固定链接是历史 2004 版本；该轮构建提交为 425c56bb077226a8414106b5038f6888bd2cb20f；当前两套 latest 已更新为真机匹配版 1.0.1，提交 586f407b6cad38f799e7f3e0d1af796d82fd15fc，文件哈希以对应 manifest 为准。


## BeeOne 1.0.1 适配与 Windows ID 采集

当前适配仅覆盖实测 `USB\VID_0525&PID_A4A1&REV_0601`（设备级单 NCM 功能），不开放通用 NCM 匹配、不猜测 MI 后缀。Windows 设备管理器 → 问题设备属性 → 详细信息，依次复制硬件 ID、兼容 ID、设备实例路径；常规页记录完整设备状态/错误代码；`winver` 记录系统版本/build。如实际存在 MI 后缀或不同 REV，保留原始值以便重新对照，不直接强制选驱动。详细只读 PowerShell 采集和关闭标准见 [真机验证](testing/BeeOne真机USB与匹配验证.md)。

1.0.1 真机匹配版运行 [47032365495](https://github.com/gyy901/windows-ncm-driver/actions/runs/47032365495) 已通过双目标自动验收与公开下载复验，固定版本下载见 [真机记录](testing/BeeOne真机USB与匹配验证.md)。Windows ID/错误码仍按上述方法采集，确认选中驱动且状态正常后再进行联网验收。
