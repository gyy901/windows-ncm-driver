# BEEONE USB 探测器

本目录包含 Windows 原生命令行工具 `beeone-detector`。工具只读取当前 PnP 设备树，不安装驱动、不修改设备状态。

程序会在设备描述、友好名称、总线报告名称、制造商、硬件 ID 和兼容 ID 中不区分大小写查找目标名称，随后通过 Config Manager 沿父节点向上检查 USB 总线。输出的父节点链用于说明设备是直接挂在 USB 控制器下，还是经过 USB Hub 接入。

## 构建

在安装 Visual Studio C++ 工具链和 Windows SDK 的 Windows 环境中，从仓库根目录执行：

```powershell
cmake -S . -B build -A x64
cmake --build build --config Release
```

生成文件为 `build/src/beeone-detector/Release/beeone-detector.exe`。

## 使用

```powershell
# 默认查找 BEEONE
./build/src/beeone-detector/Release/beeone-detector.exe

# 指定其他名称或 VID/PID 片段
./build/src/beeone-detector/Release/beeone-detector.exe --name "BEEONE"

# 输出机器可解析的 JSON
./build/src/beeone-detector/Release/beeone-detector.exe --json

# 将枚举诊断信息写到 stderr，不污染 JSON 标准输出
./build/src/beeone-detector/Release/beeone-detector.exe --json --verbose

# 列出当前所有已存在的 PnP 设备，便于确认系统实际暴露的名称
./build/src/beeone-detector/Release/beeone-detector.exe --all
```

退出码：`0` 表示找到并确认 USB 连接，`1` 表示未找到或未确认 USB，`2` 表示参数或系统枚举错误。`--verbose` 用于开发调试，诊断信息写到标准错误流。

