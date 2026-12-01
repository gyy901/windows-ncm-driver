# Windows NCM Driver

本项目用于在 Windows 10 上为通过 USB 连接的嵌入式设备 BeeOne 实现 NCM（Network Control Model）网卡驱动，使用户无需手动安装专用驱动即可使用设备网络能力。当前仓库包含 Microsoft NCM 驱动参考快照，以及一个不修改系统状态的 Windows PnP/USB 设备探测器。

## 当前能力

- `src/beeone-detector/`：使用 Windows SetupAPI 和 Config Manager 枚举设备、读取 PnP 属性，并沿父节点链确认 USB/USB Hub 连接。
- `docs/references/NCM-Driver-for-Windows/`：Microsoft NCM Driver for Windows 的离线参考代码，不参与本项目构建。
- `tests/`：不依赖 Windows SDK 的文本匹配单元测试。
- GitHub Actions Windows runner 构建和阿里云 OSS 上传：已加入 workflow，等待首次端到端运行验证。

当前 macOS 工作环境已通过平台无关的 CTest；Windows 原生目标需要在安装 Windows SDK 的 Windows 环境中构建，真实 BEEONE 插拔验证尚未执行。

## 构建与测试

Windows 环境需要 Visual Studio C++ 工具链和 Windows SDK：

```powershell
cmake -S . -B build -A x64
cmake --build build --config Release
ctest --test-dir build -C Release --output-on-failure
```

运行探测器：

```powershell
./build/src/beeone-detector/Release/beeone-detector.exe
./build/src/beeone-detector/Release/beeone-detector.exe --json
```

默认退出码为：`0` 找到并确认 USB，`1` 未找到或未确认 USB，`2` 参数或枚举错误。详细说明见 [src/beeone-detector/README.md](src/beeone-detector/README.md)。

## 文档

- [架构说明](docs/architecture.md)
- [顶层设计](docs/design.md)
- [测试规范](docs/testing/README.md)
- [BEEONE 探测器实施计划](docs/plan/待验收/BEEONE设备USB探测器.md)
- [参考代码说明](docs/references/README.md)
- [GitHub Actions 工作流说明](.github/workflows/README.md)
- [构建与发布脚本说明](scripts/README.md)

## 构建与发布方向

本机为 macOS，Windows 驱动工具链通过 GitHub Actions 的 Windows runner 执行。workflow 使用 WDK/SDK `10.0.26100.0` 编译，并将 Windows 10 version 2004 的最低目标固定为 `10.0.19041.0`，构建完成后上传到阿里云 OSS 杭州地域并验证公开下载；Secrets 配置和验收步骤见 [`docs/testing/README.md`](docs/testing/README.md)。
