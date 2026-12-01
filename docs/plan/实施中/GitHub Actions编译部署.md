# GitHub Actions 编译部署 Windows 10 2004 NCM 驱动

## 需求拆解

1. 添加 GitHub Actions workflow，在 Windows runner 上构建当前项目的 BEEONE 探测器和 Microsoft NCM 参考 solution。
2. 使用 runner 预装的 WDK/SDK `10.0.26100.0` 作为编译工具链，并把 `10.0.19041.0` 作为 Windows 10 2004 的最低目标版本。
3. 执行 CMake/CTest，并执行 WDK/MSBuild 构建，保存可下载的构建产物。
4. 将 NCM 驱动相关产物打包上传到阿里云 OSS 杭州地域（`cn-hangzhou`）。
5. 为 OSS 对象设置公开读取权限，并输出稳定的 HTTPS 下载链接。
6. 通过 GitHub Actions API 触发 workflow，等待完成，验证构建产物、OSS 对象和公开下载内容。
7. 更新架构、README、测试规范和实施报告，明确“runner 宿主版本”和“驱动目标版本”的区别。

## 方案分析

### 方案 A：使用 `windows-latest` 和当前默认 SDK

- 优点：配置最少。
- 缺点：`windows-latest` 会随镜像升级，无法稳定保证 Windows 10 2004 目标 SDK，容易产生不可复现的驱动兼容性结果。

### 方案 B：使用固定 `windows-2022` runner，显式指定 SDK/WDK 目标版本（采用）

- 优点：runner 镜像稳定，GitHub Windows 2022 镜像预装 WDK/SDK `10.0.26100.0` 和 SDK `10.0.19041.0`，workflow 可以用最新 WDK 编译并通过 `WindowsTargetPlatformMinVersion=10.0.19041.0` 固定 Windows 10 2004 最低目标。
- 缺点：runner 宿主是 Windows Server 2022，不是 Windows 10 2004；需要在日志中显式验证 SDK/WDK 路径和项目目标，避免误解。

### OSS 访问方案

- 使用阿里云 CLI 在 workflow 中上传。
- 对版本化对象设置 `public-read`，以 `https://<bucket>.oss-cn-hangzhou.aliyuncs.com/<object>` 作为公开链接。
- AccessKey 只通过 GitHub Actions Secrets 注入，不写入仓库文件、日志或 URL。

## 最终决策

采用方案 B。workflow 使用 `windows-2022`，固定 WDK 编译工具链 `10.0.26100.0`，并以 `WindowsTargetPlatformMinVersion=10.0.19041.0` 和 CMake `CMAKE_SYSTEM_VERSION=10.0.19041.0` 表示 Windows 10 2004 兼容目标。构建当前 Microsoft NCM 参考 solution（Host/Function 示例驱动）以及本项目 BEEONE 探测器；未来本项目独立 NCM 驱动工程接入后沿用同一发布链路。

OSS 使用杭州地域和公开对象 URL。workflow 通过 `workflow_dispatch` 支持手动触发，同时保留 `push` 触发；只有手动触发或主分支构建才执行 OSS 发布。

## 凭证与仓库配置

GitHub 仓库 Secrets：

- `ALIBABA_CLOUD_ACCESS_KEY_ID`
- `ALIBABA_CLOUD_ACCESS_KEY_SECRET`
- `ALIBABA_CLOUD_OSS_BUCKET`
- `ALIBABA_CLOUD_OSS_REGION`，值为 `cn-hangzhou`

GitHub Actions 权限使用 `contents: read` 和 `actions: read`；不在 workflow 中使用 PAT。OSS AccessKey 只用于上传、设置对象 ACL 和验证对象元数据。

## 参考链接

- [GitHub Actions Windows 2022 runner 软件清单](https://github.com/actions/runner-images/blob/main/images/windows/Windows2022-Readme.md)
- [Microsoft Windows Driver Kit](https://learn.microsoft.com/windows-hardware/drivers/download-the-wdk)
- [Windows 10 version 2004 WDK known issues](https://learn.microsoft.com/en-us/windows-hardware/drivers/wdk-known-issues)
- [阿里云 OSS CLI 文档](https://help.aliyun.com/zh/oss/developer-reference/ossutil)

## 验收标准

- workflow 能在 GitHub Actions 中成功运行。
- 日志明确显示 WDK/SDK 工具链 `10.0.26100.0`、最低目标 `10.0.19041.0`、MSBuild 和 WDK 检查结果。
- CMake/CTest 通过；NCM solution 生成 Host/Function 驱动产物。
- OSS 对象上传成功，权限为公开读，HTTPS 链接返回 200。
- 下载后的压缩包 SHA-256 与 workflow 生成值一致。
- 失败时不泄露 AccessKey，且不把私有路径或凭证写入 artifact 日志。
