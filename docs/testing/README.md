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

## GitHub Actions 编译与 OSS 端到端验证

工作流文件为 `.github/workflows/windows-10-2004-ncm.yml`，支持 `push` 到 `main` 和手动 `workflow_dispatch`。它使用 `windows-2022` runner，使用 WDK/SDK `10.0.26100.0` 编译，并将 `WindowsTargetPlatformMinVersion` 和 CMake `CMAKE_SYSTEM_VERSION` 固定为 `10.0.19041.0`，同时检查 WDK、构建 Microsoft NCM 参考 solution，再打包 BEEONE 探测器和 NCM 驱动产物。

发布前需要在 GitHub 仓库 Secrets 配置：

- `ALIBABA_CLOUD_ACCESS_KEY_ID`
- `ALIBABA_CLOUD_ACCESS_KEY_SECRET`
- `ALIBABA_CLOUD_OSS_BUCKET`
- `ALIBABA_CLOUD_OSS_REGION`，值为 `cn-hangzhou`

成功后，workflow 会把版本化压缩包和 `latest` 压缩包上传到杭州 OSS，设置公开读 ACL，并完整下载 `latest` URL 校验 HTTP 200 和 SHA-256。Job Summary 会输出公开下载链接和 manifest 链接。

