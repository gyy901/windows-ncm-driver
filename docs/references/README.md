# 外部参考资料

本目录保存项目使用的外部代码和资料快照。内容用于阅读和设计参考，不默认参与项目构建；每个快照目录应说明来源、用途和许可证。

## Microsoft NCM Driver for Windows

- 来源：[Microsoft/NCM-Driver-for-Windows](https://github.com/microsoft/NCM-Driver-for-Windows)
- 快照日期：2026-12-01
- 上游分支：`release_21H2`
- 上游提交：`48d93213022dce92d518adc60c91fbbb0beab498`
- DMF 子模块提交：`882548892785584891aac15963de036ebd37f0f4`
- 获取方式：`git clone --depth 1 --recurse-submodules --shallow-submodules`
- 本地位置：[`NCM-Driver-for-Windows/`](NCM-Driver-for-Windows/)

快照包含 USB Host/Function 两侧示例驱动、NetAdapterCx 适配层、NTB 数据处理、INF/Visual Studio 工程和 DMF 子模块。嵌套 Git 元数据已移除，参考代码作为普通文件随本项目版本管理。

### 使用边界

- 参考代码不等同于本项目实现，不直接参与本项目构建或发布。
- 参考代码保留上游 `LICENSE`、`SECURITY.md` 和 `.gitmodules`，使用时遵守上游许可证和贡献要求。
- 若复用上游实现，应先在 `docs/plan/` 记录许可证、代码边界、适配点和测试策略。

### 更新方式

更新时重新执行带 `--depth 1 --recurse-submodules --shallow-submodules` 的浅克隆流程，记录新的主仓库提交和 DMF 提交，并同步更新本 README、`docs/architecture.md` 和实施报告。

## Windows 10 2004 构建参考

CI 单独检出 [release_2004](https://github.com/microsoft/NCM-Driver-for-Windows/tree/release_2004) 提交 `40118f55a0843221f04c8036df8b97fa3512a007` 与 DMF `38829d0d112d390835f556997d1cc526e0294364` 至 build，不覆盖上面的离线快照。

以下官方文档原始 Markdown 于 2026-12-01 下载保存，供工具链和框架目标核对：

- [wdk-known-issues.md](wdk-known-issues.md)：[Microsoft 原文](https://learn.microsoft.com/windows-hardware/drivers/wdk-known-issues)。
- [netadaptercx-version-overview.md](netadaptercx-version-overview.md)：[Microsoft 原文](https://learn.microsoft.com/windows-hardware/drivers/netcx/netadaptercx-version-overview)。
- [legacy-wdk-downloads.md](legacy-wdk-downloads.md)：[Microsoft 原文](https://learn.microsoft.com/windows-hardware/drivers/legacy-wdk-downloads)。19041 属旧版工具链，本项目用于参考驱动测试构建。

上述文件来源为 MicrosoftDocs/windows-driver-docs 的 staging 分支；在线文档可能更新，运行版本以 CI 日志和发布 manifest 为准。

## Windows 驱动包匹配规则

- [HTML 页面快照](overview-of-the-driver-selection-process.html)：2026-12-02 从 [Microsoft Learn 原文](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/overview-of-the-driver-selection-process) 下载的页面响应。
- [Markdown 原文快照](overview-of-the-driver-selection-process.md)：2026-12-02 从 [MicrosoftDocs/windows-driver-docs staging](https://raw.githubusercontent.com/MicrosoftDocs/windows-driver-docs/staging/windows-driver-docs-pr/install/overview-of-the-driver-selection-process.md) 下载的源文档，页面标注更新时间为 2023-03-23。

该文档说明 Windows 如何依据总线报告的硬件 ID/兼容 ID、INF Models 区段的 TargetOSVersion 装饰、数字签名、匹配排名以及 INF DriverVer 的日期和版本选择驱动包。HTML 快照 SHA-256 为 `82bebffac1fc22beb4e974512e703dbc062adceaece88b66bcf9b72dac004bc5`；Markdown 快照 SHA-256 为 `c370472c4a47c4f0058c5a0298d7178c21a681543450fc08d06ab504ce7f36c5`。

## Windows 安装器参考

- [PnPUtil 命令快照](pnputil-command-syntax.md)：2026-12-01 下载自 MicrosoftDocs/windows-driver-docs staging，[官方页面](https://learn.microsoft.com/windows-hardware/drivers/devtest/pnputil-command-syntax)。安装使用 add-driver/install，卸载使用 delete-driver/uninstall，不使用 force/reboot。
- [Inno Setup 6.7.4 官方发布](https://github.com/jrsoftware/issrc/releases/tag/is-6_7_4)：编译器 EXE SHA256 固定为 a549929319f9120716677c685535ca4671e4b937b5fdc87e2585f32d8eb30e8c。
- [Inno 事件和返回码](https://jrsoftware.org/ishelp/topic_scriptevents.htm)、[静默参数](https://jrsoftware.org/ishelp/topic_setupcmdline.htm)、[Windows 系统门槛](https://jrsoftware.org/ishelp/topic_setup_minversion.htm)。具体实现和验收以本仓库安装器及测试记录为准。

- [SetupGetInfDriverStoreLocationW 原始文档快照](setupgetinfdriverstorelocationw.md)：2026-12-01 下载自 MicrosoftDocs/sdk-api docs 分支，[官方页面](https://learn.microsoft.com/en-us/windows/win32/api/setupapi/nf-setupapi-setupgetinfdriverstorelocationw)。用于按 OEM INF 定位原始 Driver Store 包，注意 MAX_PATH 与两个保留参数必须为空指针。
- [ExecAndLogOutput](https://jrsoftware.org/ishelp/topic_isxfunc_execandlogoutput.htm)、[语言配置](https://jrsoftware.org/inno-setup/documentation/topic_languagessection.htm)：Inno 后端阶段输出回调与默认中文配置；锁定简体中文翻译保存于 `installer/ChineseSimplified.isl`。
- [PowerShell 类型转换规范](https://learn.microsoft.com/en-us/powershell/scripting/lang-spec/chapter-06)：字符串形参可能将 null 转为空字符串，P/Invoke 保留指针使用 IntPtr.Zero。

- [INF Manufacturer section 快照](inf-manufacturer-section.md)：2026-12-03 下载自 MicrosoftDocs/windows-driver-docs staging，[官方页面](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/inf-manufacturer-section)。用于 22H2 Models OS build 限制，Windows 10 22H2 对应 19045。共享内核依据为 [KB5015684](https://support.microsoft.com/en-us/servicing/os/windows-10/2022/06/kb5015684-featured-update-to-windows-10-version-22h2-by-using-an-enablement-package)。

- [Inf2Cat 文档快照](inf2cat.md)：2026-12-03 下载自 MicrosoftDocs/windows-driver-docs staging，[官方页面](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/inf2cat)。微软将 Windows 10 2004/20H2/21H1/21H2/22H2 x64 统一列为 `10_VB_X64`；Windows 11 22H2 为不同的 `10_NI_X64`。

- [标准 USB 标识快照](standard-usb-identifiers.md)、[复合父设备枚举快照](enumeration-of-the-composite-parent-device.md)：2026-12-03 下载自 MicrosoftDocs/windows-driver-docs staging，分别对应 [官方 USB 标识](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/standard-usb-identifiers)、[官方复合枚举规则](https://learn.microsoft.com/en-us/windows-hardware/drivers/usbcon/enumeration-of-the-composite-parent-device)。用于由实测 02/00/00 设备、唯一 NCM 功能判断整设备绑定，并推导 VID/PID/REV 标识；不冒充 Windows 直接观测。

## 微软 NCM 显式关联接口

2026-12-04 为自动关联 EXE 可行性分析保存 MicrosoftDocs/sdk-api `docs` 分支原始快照：

- [DiInstallDevice](diinstalldevice.md)：[官方页面](https://learn.microsoft.com/en-us/windows/win32/api/newdev/nf-newdev-diinstalldevice)，对指定在场设备安装指定的既有驱动，包含管理员、WOW64 与重启约束。
- [SetupDiBuildDriverInfoList](setupdibuilddriverinfolist.md)：[官方页面](https://learn.microsoft.com/en-us/windows/win32/api/setupapi/nf-setupapi-setupdibuilddriverinfolist)，区分类别与兼容驱动列表，可限定 INF。

仅为设计依据，尚未实现或验证自动关联工具。选择节点、设备信息集合与安装调用须按接口约束保持一致。
