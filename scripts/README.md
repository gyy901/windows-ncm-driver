# 构建与发布脚本

本目录包含 GitHub Actions 使用的可复用脚本：

- `package_windows_artifacts.ps1`：在 Windows runner 上收集 BEEONE 探测器、NCM `.sys/.inf/.cat` 和可选符号文件，生成压缩包及 SHA-256 manifest。
- `publish_oss.py`：使用阿里云 OSS Python SDK 上传版本化对象和 `latest` 对象，设置公开读 ACL，并完整下载校验公开链接。

脚本默认面向 Windows 10 version 2004，使用 WDK/SDK `10.0.26100.0` 编译，并以 `10.0.19041.0` 作为最低目标版本。OSS region 由环境变量提供，目前项目 workflow 固定使用杭州 `cn-hangzhou`。
