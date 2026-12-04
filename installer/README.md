# Windows EXE 安装程序

- `windows-ncm-driver.iss`：Inno Setup 6.7.4 向导、管理员提升、x64/19041 系统门槛、明确测试证书选择、安装和卸载事件。
- `Manage-Driver.ps1`：用系统 PowerShell 5.1/PnPUtil 安装、查询 Driver Store、记录 OEM INF 和证书归属、重复安装及卸载清理。
- `INSTALLER-NOTICE.txt`：向导中的测试签名、设备匹配及系统配置说明。

由 [`build_installer.ps1`](../scripts/build_installer.ps1) 将已校验的 `dist/stage/` 完整 payload 编入单个 EXE。Inno 6 引导程序是 x86 PE，安装目标和驱动均为 x64。安装器本身无正式 Authenticode 签名。

交互安装必须选择测试证书信任项；静默测试参数为 `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /TASKS=trusttestcert`。不自动开启测试模式或修改 Secure Boot；不会声称无硬件时已经绑定设备。

安装位置默认 Program Files 下的 `BeeOne NCM Test Driver`；`logs/` 保存执行日志，`driver-install-state.json` 保存提交、OEM INF、证书归属和 Driver Store 验证结果。卸载前先验证包归属，不使用 `/force`；不删除预先存在的相同包及证书。真实硬件加载和联网仍须另行验证。

CI 使用 [`test_installer.ps1`](../scripts/test_installer.ps1) 实际执行无同意拒绝、安装、重复安装、归属哈希不匹配拒绝卸载、正常卸载与证书清理，并独立预置同一驱动和证书，检查安装后卸载会保留这些外部资源；再下载 OSS EXE 重测。证据保存在诊断 artifact。升级时继承自有 OEM INF 清单，证书信任任务每次都需要重新选择。

向导固定默认简体中文（含测试声明、任务、错误、卸载与完成提示），不沿用旧版英语设置。`ChineseSimplified.isl` 来自 Inno 官方源码仓库锁定标签 [is-6_7_4](https://github.com/jrsoftware/issrc/blob/is-6_7_4/Files/Languages/Unofficial/ChineseSimplified.isl)，保留翻译署名；SHA256 为 `7d544b9bb1d142cfa11f2e5d3cc8abe2e55f8e066c5124e3772675aa236e1278`。

复制文件后以滚动进度显示实际驱动阶段，通过 `ExecAndLogOutput` 接收 PowerShell 的 `BEEONE_STAGE|阶段`，并把完整输出写入 Inno 日志。后端用 `%windir%/INF/oem*.inf` 大小/哈希筛选，再用 `SetupGetInfDriverStoreLocationW` 校验 Driver Store 原始 INF 名称和哈希，不再调用 DISM 全驱动枚举；卸载定点验证归属 OEM INF。`logs/Install.log`、`logs/Uninstall.log` 内的 `BEEONE_TIMING|阶段|毫秒` 和 `BEEONE_TOTAL_MS|毫秒` 用于定位慢步骤。PnPUtil 对匹配设备的真实安装仍可能需要等待，不伪造完成或强制中止。


安装器目标由 `scripts/windows-targets.json` 提供，统一模板经 `build_installer.ps1 -Target 2004|22h2` 编译。22H2 EXE 最低 build 19045，独立 AppId 与默认 `BeeOne NCM Test Driver 22H2` 目录；2004 保留原 AppId/目录。中文标题与测试说明包含具体目标，通知模板在 build 目录生成，不修改源码模板。状态文件记录 target/最低 build；后端安装前再次检查系统门槛并拒绝跨目标状态。二者已按实测单 NCM 功能加入 0525/A4A1/0601 的精确 REV 匹配；Windows 真机加载和联网仍待验证。

当前适配安装器版本 1.0.1，manifest 与安装状态记录 `beeone_match_policy`。匹配仅覆盖实测固件，不因安装程序完成就把 `hardware_binding_verified` 改为 true。

2026-12-04 用户确认手动选择本机 Microsoft/UsbNcm Host Device 可解决关联；未来系统驱动关联工具仅完成分析，尚未接入本目录安装器。现有 1.0.1 仍为自编译参考测试驱动路径，不应被描述为手工成功流程的自动化版本。
