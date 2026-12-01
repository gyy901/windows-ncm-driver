# Windows EXE 安装程序

- `windows-ncm-driver.iss`：Inno Setup 6.7.4 向导、管理员提升、x64/19041 系统门槛、明确测试证书选择、安装和卸载事件。
- `Manage-Driver.ps1`：用系统 PowerShell 5.1/PnPUtil 安装、查询 Driver Store、记录 OEM INF 和证书归属、重复安装及卸载清理。
- `INSTALLER-NOTICE.txt`：向导中的测试签名、设备匹配及系统配置说明。

由 [`build_installer.ps1`](../scripts/build_installer.ps1) 将已校验的 `dist/stage/` 完整 payload 编入单个 EXE。Inno 6 引导程序是 x86 PE，安装目标和驱动均为 x64。安装器本身无正式 Authenticode 签名。

交互安装必须选择测试证书信任项；静默测试参数为 `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /TASKS=trusttestcert`。不自动开启测试模式或修改 Secure Boot；不会声称无硬件时已经绑定设备。

安装位置默认 Program Files 下的 `BeeOne NCM Test Driver`；`logs/` 保存执行日志，`driver-install-state.json` 保存提交、OEM INF、证书归属和 Driver Store 验证结果。卸载前先验证包归属，不使用 `/force`；不删除预先存在的相同包及证书。真实硬件加载和联网仍须另行验证。

CI 使用 [`test_installer.ps1`](../scripts/test_installer.ps1) 实际执行无同意拒绝、安装、重复安装、归属哈希不匹配拒绝卸载、正常卸载与证书清理，并独立预置同一驱动和证书，检查安装后卸载会保留这些外部资源；再下载 OSS EXE 重测。证据保存在诊断 artifact。升级时继承自有 OEM INF 清单，证书信任任务每次都需要重新选择。
