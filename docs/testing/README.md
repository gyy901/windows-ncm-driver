# 测试规范

最近一次 EXE 安装发布验收已通过，详见 [EXE 安装程序端到端验证](EXE安装程序端到端验证.md)（2026-12-01，中文回归运行 46582341677）；初版 ZIP 验收见 [编译部署端到端验证](编译部署端到端验证.md)。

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

### Windows EXE 安装程序验收

新增安装器必须在临时 runner 执行系统级验收：不选择测试证书信任时应在复制文件前失败；显式选择后实际调用 PnPUtil，核对 Driver Store 中 OEM INF 的原始文件哈希和来源提交；重复安装保持归属；卸载后删除自有包及本次新增证书，保留预先存在项目。保留 Inno 安装/卸载日志、安装状态和脚本 transcript。

发布前执行 `scripts/test_installer.ps1`，通过后上传 EXE；发布后从 OSS 版本 URL 下载，校验 EXE SHA256，再运行相同安装/卸载验收。公开下载复验还要检查 EXE 的 latest/版本链接、大小、哈希和 Windows PE。当前安装器引导为 x86，受安装架构约束的 payload 是 x64。

系统级测试仅允许临时 GitHub Actions runner，安装器本身供用户测试机使用。云端无 BeeOne，验收只证明安装器可运行和 Driver Store 入库/清理，不证明硬件加载或联网。

工作流文件为 `.github/workflows/windows-10-2004-ncm.yml`，支持代码 `push` 到 `main` 和手动 `workflow_dispatch`，纯 Markdown 变更不触发。使用 `windows-2022` runner、SDK/WDK `10.0.19041.0` 头文件与库，VS2022 预装的 26100 MSBuild 集成规则；显式限定 KMDF 1.31、NetAdapterCx 2.0。源码为 release_2004 固定提交及其 DMF，下载至 `build/ncm-source/`，原有 21H2 离线参考不参与。

发布前需要在 GitHub 仓库 Secrets 配置：

- `ALIBABA_CLOUD_ACCESS_KEY_ID`
- `ALIBABA_CLOUD_ACCESS_KEY_SECRET`
- `ALIBABA_CLOUD_OSS_BUCKET`
- `ALIBABA_CLOUD_OSS_REGION`，值为 `cn-shanghai`

成功后，workflow 上传版本和 `latest` ZIP，设置对象公开读；完整匿名下载两套 ZIP 校验 SHA-256，核对两套 manifest。版本路径包含提交、run ID 和 attempt，不覆盖同一提交的历史构建。Job Summary 输出链接，GitHub artifact 保存构建包和诊断日志。

### 验收步骤

1. 在 Actions 选择 **Build and publish Windows 10 NCM (2004 and 22H2) → Run workflow → main**，记录 run ID、事件、提交与最终结论。
2. 检查 Windows 探测器编译、CTest、Python 完整性测试均成功，NCM 日志包含 19041 内核头文件、KMDF 1.31、NetAdapterCx 2.0。
3. 解压检查 `ncm-reference/UsbNcmSample/` 含同名 SYS、INF、CAT；INF 的 ARCH/KMDF 占位符已替换，DriverVer 非空，CatalogFile 正确，KMDF 为 1.31。Function 示例不在本轮发布范围。
4. 验证 Host SYS/CAT 的测试签名和公开证书一致；检查 ZIP 无私钥或凭证，包含 NCM/DMF 许可证、探测器、README、来源 manifest。
5. 使用不携带 Authorization、签名查询参数或 Cookie 的 HTTPS 请求读取 latest/版本 ZIP 和 manifest，要求 HTTP 200、大小和哈希一致；逐项验证内部 manifest 的文件大小与 SHA-256，无缺项或额外文件。
6. 将结果写入本目录的本轮测试记录，失败写入 `docs/problems/`，修正后重新运行直至成功。

### 自动化发布完整性测试

```sh
python3 -m unittest discover -s tests -p 'test_*.py' -v
```

使用本地 HTTP 服务测试正确下载与哈希不匹配，逐字段验证 manifest 篡改在任何上传前失败。

### 验收边界

本轮编译部署测试不包含真实 Win10 2004 安装/加载、BeeOne 硬件匹配及网络通信。产物使用上游示例硬件 ID、测试签名；正式签名、免驱体验与硬件适配仍待后续任务。随包 README 必须同步说明这些状态。



## Windows 10 22H2 目标回归

工作流矩阵的 `2004` 与 `22h2` 各自执行以上全流程；22H2 额外检查最低 build 19045、INF Models OS decoration、独立安装注册信息/状态和独立发布命名空间。目标配置源为 `scripts/windows-targets.json`，工具链 API 基线仍为 19041。本轮记录：[Windows 10 22H2 构建端到端验证](Windows10-22H2构建端到端验证.md)。Python 测试另覆盖跨目标串包和发布 manifest 隔离。

2026-12-03 最新双目标回归已通过运行 [47030315604](https://github.com/gyy901/windows-ncm-driver/actions/runs/47030315604)，两目标的编译/安装卸载/OSS 下载均通过，详情见上述 22H2 记录。

2026-12-03 真机适配新增 [BeeOne USB 与匹配验证](BeeOne真机USB与匹配验证.md)：Mac 实测描述符/DHCP/ping、精确 REV 绑定策略和 Windows PnP/错误码采集方法。Windows 真机绑定成功前保持待验收。

真实 Windows 基准：[Windows 正常机 NCM 对照验证](Windows正常机NCM对照验证.md)，2004/19041.1 的微软 UsbNcm 已实际启动并通信；不等同自编译包或故障机验收。

2026-12-04 用户确认设备管理器手动选取微软 UsbNcm Host Device 后安装成功；[操作说明及分层验证](../BeeOne手动关联微软NCM驱动与EXE自动化分析.md)。该用户反馈不等同故障机联网/插拔、22H2 或自编译 SYS 全项验收。
