# BEEONE 设备探测器实施报告

## 需求

检测名称为 BEEONE 的硬件是否出现在电脑 USB 设备树中，识别 Windows 实际暴露的设备信息，并说明它通过 USB、USB Hub 或其他方式连接。

## 实施思路

1. 先在 `docs/plan/` 记录不依赖 VID/PID 的方案，比较 WMI、SetupAPI/Config Manager 和底层 USB Hub IOCTL。
2. 采用 SetupAPI 枚举当前存在的 PnP 设备，读取设备描述、友好名称、总线报告名称、制造商、类别、服务、位置和硬件 ID。
3. 使用 Config Manager 的 `CM_Get_Parent` 沿设备树向上遍历，依据实例 ID和枚举器判断 USB 总线，并输出父节点链作为连接证据。
4. 提供文本、JSON、`--name`、`--all` 和 `--verbose` 选项；使用退出码支持脚本调用。
5. 为与平台无关的文本匹配辅助函数补充 CTest 单元测试，并同步更新架构、README、测试规范和 AGENTS 项目状态。

## 代码改动

- 新增根目录 `CMakeLists.txt` 和 `src/beeone-detector/CMakeLists.txt`。
- 新增 `src/beeone-detector/main.cpp`：实现设备枚举、属性读取、父节点遍历、USB 判定、文本/JSON 输出和退出码。
- 新增 `src/beeone-detector/text_match.h` 和 `tests/text_match_tests.cpp`。
- 新增源代码、测试、计划、问题、实施报告和外部参考目录说明 README。
- 更新 `README.md`、`AGENTS.md`、`docs/architecture.md`、`docs/design.md`，删除“main.cpp 尚未出现”的旧状态描述。

## 检验结果

- macOS 上执行 `cmake -S . -B build -DBUILD_TESTING=ON` 成功。
- macOS 上执行 `cmake --build build` 成功。
- `ctest --test-dir build --output-on-failure` 通过：1/1。
- `git diff --check` 通过。
- 已按 Microsoft 官方文档核对 `SetupDiGetDevicePropertyW`、`CM_Get_DevNode_PropertyW` 和 `DEVPKEY_Device_LocationPaths` 的接口用途。
- 当前环境没有 Windows SDK 和 BEEONE 实物，未能执行 Windows 原生编译、设备枚举和插拔测试；该限制已记录在 `docs/problems/待处理/`。

## 下一步规划

在有 Windows 10/11 和 BEEONE 硬件的机器上构建并运行：记录 `--all` 输出中的真实 PnP 名称、VID/PID、类别和父节点链，验证插入/拔出时的退出码和 JSON 输出；如设备名称不包含 BEEONE，再决定是否将 VID/PID 纳入默认匹配规则。

