# Windows 安装器与 OSS 发布

## 用户需求

在 GitHub Actions 把已编译的 Windows NCM Host 驱动打包成 Windows EXE 安装程序，更新自动发布 OSS 脚本并执行端到端测试。

## 实施思路

先落计划，选择固定 Inno Setup 6.7.4，复用已验收驱动包。通过向导显式选择测试证书、管理员权限和系统自带 WinPS/PnPUtil 做真实驱动入库，查询 Driver Store 确认。记录包与证书归属供重复安装、升级和卸载，不自动修改系统启动安全配置。

## 改动

- 新增 `installer/` 的 Inno 向导、系统 PowerShell 安装/卸载后端和测试版本说明。
- 新增 `scripts/build_installer.ps1`，固定编译器 SHA256，生成单 EXE 并写入发布 manifest。
- 新增 `scripts/test_installer.ps1`，验证未同意拒绝、实际安装/重复安装、错误归属拒绝卸载、正常卸载和新增证书清理。
- 扩展 OSS 发布与独立下载校验，保留 ZIP，新增 EXE 的 latest/版本链接、大小和 SHA256。
- 工作流先做本地产物安装验收，发布后下载 OSS EXE 再测；失败诊断始终保留。

## 检验与问题

本机发布完整性测试 3/3 通过。首次 Windows 运行成功生成 EXE，真实安装检查发现 WinPS 模块自动加载和 Inno 事件错误码传递问题，已记录并修正。最终验证结果见 [EXE 安装程序端到端验证](../testing/EXE安装程序端到端验证.md)。

最终 [手动运行 46576287905](https://github.com/gyy901/windows-ncm-driver/actions/runs/46576287905) 全部成功，构建提交 `2414fdc4a6f79514012e974237ecf9bbe6aacf38`。Windows 上实际安装/重复安装、错误归属拒绝卸载、正常卸载与新增证书清理通过；预先存在的驱动与证书保留。OSS 下载的 EXE 再次通过同样安装/卸载验收；runner 与本机匿名下载和对象公开读查询通过。

EXE 2454421 字节，SHA256 `332dcbb0696592f23235b476d58ac1d386e6afae2664e6ebc0d77268ab787a69`。ZIP 分发继续保留，公开 manifest 同时记录 ZIP/EXE 的地址、大小和哈希。计划与已解决问题已归档；本轮没有将 Driver Store 入库误报为 BeeOne 已绑定或联网。

## 下一步

真实 Win10 2004 + BeeOne 的设备匹配、驱动加载和联网继续按硬件测试规范验收，正式驱动和安装器代码签名仍是后续事项。
