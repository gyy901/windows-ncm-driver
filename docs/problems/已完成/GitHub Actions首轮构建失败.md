# GitHub Actions 首轮构建失败

## 关闭结论

2026-12-01，运行 46571157078 完成真实编译、打包、OSS 发布和匿名下载验收。下方为首轮诊断历史；最终代码使用 release_2004、19041 头文件/库和显式 1.31/2.0 框架，具体见 [测试记录](../../testing/编译部署端到端验证.md)。

## 问题描述

首次运行 `Build and publish Windows 10 2004 NCM` workflow 时，SDK/WDK 检查和 BEEONE 文本测试通过，但 Windows 原生构建失败，OSS 发布步骤因此被跳过。

## 失败证据

- BEEONE 探测器链接阶段缺少 `DEVPKEY_Device_*` 属性键定义，出现 6 个 `LNK2019`。
- Microsoft NCM solution 使用的 `LatestTargetPlatformVersion` 为空，DMF 工程出现 `MSB4086`。
- NCM/DMF 工程找不到 `ntddk.h`、`ntifs.h`，因为 workflow 把 WDK 工具链版本误当成了 Windows 10 2004 最低目标版本。

## 背景

GitHub `windows-2022` runner 预装 WDK/SDK `10.0.26100.0`，同时有 Windows SDK `10.0.19041.0`。Windows 10 version 2004 对应的是最低支持版本/目标版本 `10.0.19041.0`，不要求用已经不完整的 19041 WDK 头文件编译。

## 最终决策

1. 在 BEEONE 探测器的一个编译单元中包含 `initguid.h`，生成 `devpkey.h` 属性键定义。
2. 使用 runner 预装的 WDK/SDK `10.0.26100.0` 作为编译工具链，并显式设置 `LatestTargetPlatformVersion=10.0.26100.0`。
3. 通过 `WindowsTargetPlatformMinVersion=10.0.19041.0` 和 CMake `CMAKE_SYSTEM_VERSION=10.0.19041.0` 固定 Windows 10 2004 最低目标，避免把 runner 宿主版本或 WDK 版本误写成目标系统版本。

## 验收

修正后重新触发 workflow，必须同时通过 BEEONE Windows 构建、Microsoft NCM solution、打包、OSS 上传、公开 URL 完整下载和 SHA-256 校验。
