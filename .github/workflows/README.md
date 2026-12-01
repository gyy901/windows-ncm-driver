# GitHub Actions 工作流

`windows-10-2004-ncm.yml` 在 `windows-2022` runner 上执行：

1. 检查 WDK/SDK 编译工具链 `10.0.26100.0`、Windows 10 2004 最低目标 `10.0.19041.0`、MSBuild 和 WDK。
2. 构建并测试本项目 BEEONE 探测器。
3. 构建 Microsoft NCM 参考 solution 的 Host/Function 驱动。
4. 打包 GitHub Actions artifact。
5. 使用 GitHub Actions Secrets 中的阿里云凭证上传 OSS，并验证公开 HTTPS 下载。

runner 的宿主系统是 Windows Server 2022；WDK/SDK `10.0.26100.0` 是编译工具链，`10.0.19041.0` 是驱动最低目标版本，不代表 runner 宿主版本。
