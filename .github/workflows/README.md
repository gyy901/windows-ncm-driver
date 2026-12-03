# GitHub Actions 工作流

`windows-10-2004-ncm.yml` 保留文件路径，显示名为 `Build and publish Windows 10 NCM (2004 and 22H2)`；在 `windows-2022` runner 上以 `target: [2004, 22h2]` 矩阵独立执行。`fail-fast: false`，单目标失败不会取消另一个目标。每个目标执行：

1. 使用 SDK `10.0.19041.0` 构建并测试 BEEONE 探测器，运行 Python 发布完整性测试。
2. 安装 WDK 19041，检出固定的 Microsoft NCM release_2004 和 DMF。
3. 使用 KMDF 1.31、NetAdapterCx 2.0 构建 PC 所需的 Host 测试签名参考驱动；MSBuild 集成和校验工具来自预装 26100，头文件/库固定 19041。Function 示例暂不构建。
4. 打包 GitHub Actions artifact。
5. 使用 Secrets 上传 OSS 版本包与 latest，匿名下载两套 ZIP 校验哈希，并核对公开 manifest。Job Summary 输出链接，始终上传诊断 artifact。

新增 EXE 路径：完整驱动包 → 固定 Inno Setup 6.7.4 → EXE → runner 实际安装/重复安装/卸载 → 同时发布 ZIP 和 EXE → 匿名下载校验 → 从 OSS 下载 EXE 再执行安装/卸载。安装测试检查真实 Driver Store、OEM INF、证书归属和清理，不把无硬件入库表述为设备已经绑定。

EXE 路径已通过手动运行 46576287905；本地还验证预存资源保留和错误归属拒绝卸载，完整证据见 [EXE 测试记录](../../docs/testing/EXE安装程序端到端验证.md)。

手动 Run workflow 或代码推送 main 可触发；纯 Markdown 修改不触发。并发组串行执行，不取消正在进行的发布。

runner 宿主为 Windows Server 2022，目标为 Windows 10 2004 或 22H2。测试签名参考驱动仍需实际硬件适配、安装与加载验收。Secrets 及验收见 [测试规范](../../docs/testing/README.md)。

目标事实源为 `scripts/windows-targets.json`：2004 最低 build 19041，22H2 最低 build 19045；两者均以 19041 API 编译，22H2 INF 在签名前添加 OS Models 限制。artifact/诊断名包含 target，目标间不共享工作目录。2004 OSS 地址保持兼容，22H2 使用独立 `releases/windows10-22h2/`。两目标都执行完整 EXE 资源归属保护和下载重测；runner 不是 Windows 10 22H2 宿主，不冒充真实 22H2 硬件验收。

2026-12-03，矩阵运行 [47030315604](https://github.com/gyy901/windows-ncm-driver/actions/runs/47030315604) 两目标均成功，详见 [22H2 验收记录](../../docs/testing/Windows10-22H2构建端到端验证.md)。
