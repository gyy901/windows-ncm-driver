# GitHub Actions 工作流

`windows-10-2004-ncm.yml` 在 `windows-2022` runner 上执行：

1. 使用 SDK `10.0.19041.0` 构建并测试 BEEONE 探测器，运行 Python 发布完整性测试。
2. 安装 WDK 19041，检出固定的 Microsoft NCM release_2004 和 DMF。
3. 使用 KMDF 1.31、NetAdapterCx 2.0 构建 PC 所需的 Host 测试签名参考驱动；MSBuild 集成和校验工具来自预装 26100，头文件/库固定 19041。Function 示例暂不构建。
4. 打包 GitHub Actions artifact。
5. 使用 Secrets 上传 OSS 版本包与 latest，匿名下载两套 ZIP 校验哈希，并核对公开 manifest。Job Summary 输出链接，始终上传诊断 artifact。

新增 EXE 路径：完整驱动包 → 固定 Inno Setup 6.7.4 → EXE → runner 实际安装/重复安装/卸载 → 同时发布 ZIP 和 EXE → 匿名下载校验 → 从 OSS 下载 EXE 再执行安装/卸载。安装测试检查真实 Driver Store、OEM INF、证书归属和清理，不把无硬件入库表述为设备已经绑定。

EXE 路径已通过手动运行 46576287905；本地还验证预存资源保留和错误归属拒绝卸载，完整证据见 [EXE 测试记录](../../docs/testing/EXE安装程序端到端验证.md)。

手动 Run workflow 或代码推送 main 可触发；纯 Markdown 修改不触发。并发组串行执行，不取消正在进行的发布。

runner 宿主为 Windows Server 2022，目标为 Windows 10 2004。测试签名参考驱动仍需实际硬件适配、安装与加载验收。Secrets 及验收见 [测试规范](../../docs/testing/README.md)。
