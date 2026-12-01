# 测试规范

## 自动化测试

从仓库根目录执行：

```powershell
cmake -S . -B build -A x64
cmake --build build --config Release
ctest --test-dir build -C Release --output-on-failure
```

自动化测试覆盖名称匹配和属性拼接等与平台无关的逻辑。Windows 构建还会编译 `beeone-detector.exe`。

## Windows 端到端测试

1. 在 Windows 设备管理器中确认目标硬件已插入，记录其显示名称和硬件 ID。
2. 运行默认探测：`beeone-detector.exe`，确认文本输出包含设备身份、`Connection: USB` 和父节点链。
3. 运行 JSON 探测：`beeone-detector.exe --json`，确认输出可被 JSON 解析，且 `usb_connected` 为 `true`。
4. 拔出设备后重复执行，确认没有残留匹配结果，退出码为 `1`。
5. 如系统展示名称不含 `BEEONE`，使用 `--all` 记录实际 PnP 属性，再使用 `--name` 传入稳定的名称或 VID/PID 片段重测。

当前工作环境不是 Windows，无法代替真实 BEEONE 硬件完成插拔验证；该项应在有目标硬件的 Windows 机器上执行并补充测试记录。

