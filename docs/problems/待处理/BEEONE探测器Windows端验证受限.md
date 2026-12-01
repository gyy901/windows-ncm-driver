# BEEONE 探测器 Windows 端验证受限

## 问题描述

当前开发环境为 macOS，没有 Windows SDK、Visual Studio/WDK 工具链，也没有 BEEONE 实物，因此无法在本地编译 Windows 原生目标或完成真实 USB 插拔测试。

## 背景

探测器使用 Windows SetupAPI 和 Config Manager。平台无关的文本匹配逻辑可以在 macOS 上验证，但设备枚举、父节点链和 USB 判定只能在 Windows PnP 环境中验证。BEEONE 的 VID/PID 和 Windows 实际设备名称目前也未知。

## 可选方案

1. 在本地安装或配置 Windows 虚拟机和 Windows SDK。
2. 使用 GitHub Actions Windows runner 做编译检查，但仍需要把真实 BEEONE 接入可访问的 Windows 机器完成端到端验证。
3. 先交付当前实现和跨平台测试，等待有硬件的 Windows 环境补测。

## 最终决策

已在 2026-12-01 通过 GitHub Actions Windows runner 完成原生 x64 Release 编译和 CTest，编译限制已解除。剩余问题仅为真实 Windows + BEEONE 硬件的插拔、PnP 枚举和 JSON 证据验证。当前实现保留 `--all`、`--name` 和 `--verbose`，不对未知 VID/PID 猜测性硬编码；后续根据真实 PnP 属性核验匹配及 USB 拓扑。

