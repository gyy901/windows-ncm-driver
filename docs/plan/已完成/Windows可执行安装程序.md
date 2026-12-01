# Windows 可执行安装程序

## 验收完成

2026-12-01，运行 46576287905 全部成功：EXE 构建、真实 Driver Store 安装/重复安装/卸载、归属拒绝、预存资源保留、OSS 发布与下载后重测，以及本机匿名校验通过。详见 [测试记录](../../testing/EXE安装程序端到端验证.md)。真实 BeeOne 绑定、加载、联网及正式签名仍另行验收。

## 需求拆解

在已有 Actions 驱动编译发布基础上生成单文件 Windows EXE 安装程序，上传现有 OSS，实际验证下载安装和卸载流程；保留 ZIP 分发和已有校验。

## 背景与边界

当前产物是 Windows 10 2004 x64 Host 测试签名参考驱动，硬件 ID 尚未针对 BeeOne 适配。安装程序应真实调用 Windows 驱动安装接口并检查 Driver Store，不能将文件解压当作驱动安装成功。云端无 BeeOne，只验收安装器、驱动入库和卸载，不宣称硬件已绑定或联网。

## 方案比较

1. IExpress/自解压 ZIP：依赖少，但安装向导、错误传递和卸载需要重复实现。
2. 自写 C++ 引导程序：控制力强，需维护资源解包、提升权限、向导与卸载逻辑。
3. Inno Setup + Windows 自带 PowerShell/PnPUtil：具备管理员提升、版本/架构门槛、日志、静默安装和卸载；需要固定编译器来源并核对下载。

## 最终决策

采用方案 3。安装包限定 x64、Windows build >=19041，含已有完整驱动包、诊断工具和许可证。通过 PowerShell 调用 PnPUtil 入库/尝试安装匹配设备，记录 published INF、实际结果和日志；失败返回安装器错误。卸载只删除本次确认属于该包的 OEM INF，不使用 /force、不自动重启。

编译器固定 Inno Setup 6.7.4，来自官方 GitHub release，SHA256 为 a549929319f9120716677c685535ca4671e4b937b5fdc87e2585f32d8eb30e8c。6.x 的安装引导为 x86，明确限定只允许 x64 系统并安装 x64 payload；不将引导 PE 架构误当驱动架构。

测试证书信任作为明确安装项，默认不选；当前测试包必须在向导中主动选择或静默显式 /TASKS=trusttestcert 才继续，未选择在复制文件前失败。只记录并清理本次新增证书，失败回滚；不自动修改 Secure Boot 或开启系统测试签名。提示当前驱动为测试版本、真实加载可能需要用户配置测试机。安装 EXE 本身无正式代码签名，不冒充微软认证产品。

安装器先在临时 runner 做完整安装/重复安装/卸载检查，验证 Driver Store 与证书清理，再上传 OSS。发布 manifest 新增 EXE 大小、SHA256、下载地址和来源提交，匿名验证 ZIP/EXE 的 latest/版本地址。云端再从 OSS 下载 EXE 进行安装/卸载复验，本机匿名下载核对哈希与 PE。保留可诊断日志并设置步骤超时。

升级时继承已记录的 owned package/certificate 清单，避免新版本覆盖状态后遗失旧包归属。卸载逐项核对原始 INF 名称与哈希后删除自有包，任何身份不符则停止；安装失败仅回滚本次新增包和信任，保留此前成功安装记录。

归属按具体 OEM INF 清单判断，不把“曾拥有某个旧版本”推广成“拥有当前全部相同名称包”；测试证书任务不继承旧安装的选择，每次运行都要求明确选择。

## 测试和交付

- 本地验证发布元数据与哈希检查，Windows runner 编译安装器并实际执行安装/卸载。
- 实际 workflow_dispatch 到成功终态，记录运行、链接、哈希、Driver Store 证据；失败写入 problems。
- 更新 README、架构、脚本和测试说明，补充实施报告并提交推送。

## 参考链接

- https://jrsoftware.org/ishelp/topic_scriptevents.htm
- https://jrsoftware.org/ishelp/topic_setupcmdline.htm
- https://learn.microsoft.com/windows-hardware/drivers/devtest/pnputil-command-syntax
- https://learn.microsoft.com/windows-hardware/drivers/install/test-signing
