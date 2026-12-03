# Windows 10 22H2 构建端到端验证

日期：2026-12-03。本轮需求：保留 2004，新增 Windows 10 22H2 x64 驱动 ZIP 与中文 EXE 构建目标。

## 输入与标准

- 共享固定 release_2004/DMF、SDK/WDK 19041、KMDF 1.31、NetAdapterCx 2.0。
- target=2004：最低 build 19041、原 AppId/目录和 OSS 路径。
- target=22h2：最低 build 19045、INF Models `NTamd64.10.0...19045`、独立 AppId/目录、`releases/windows10-22h2/`。
- 两目标均验证 Windows 原生编译、INF、SYS/CAT/catalog 成员关系、中文 EXE 编译、无同意拒绝、安装/重复安装、错误归属拒绝卸载、预存资源保护、正常卸载与证书清理；OSS 下载后重复验收。
- 本机无凭证下载两目标的 latest/版本 EXE/ZIP/manifest，验证目标标识与内部 manifest、INF OS 限制、完整性。
- 明确不包含真实 Windows 10 22H2 + BeeOne 的匹配、加载和联网。

## 本机检查

Python 目标隔离和负向测试 7/7 通过；CMake/CTest 1/1 通过，工作流 YAML 解析通过；Windows 原生结果在执行后补充。

## Windows 与公开分发结果

2026-12-03 11:51（北京时间），[运行 47030315604](https://github.com/gyy901/windows-ncm-driver/actions/runs/47030315604) 以 success 结束；触发方式 push，构建提交 `425c56bb077226a8414106b5038f6888bd2cb20f`。`Windows 10 2004 x64` 与 `Windows 10 22h2 x64` 两个 job 均 success。

| 验收项 | 2004 | 22H2 |
| --- | --- | --- |
| Windows 探测器编译、CTest、Python 7 项 | 通过 | 通过 |
| NCM Host 编译、InfVerif、SYS/CAT 签名与 catalog 成员 | 通过 | 通过 |
| 中文 EXE 编译、默认中文与阶段输出 | 通过 | 通过 |
| 真实安装/重复安装、Driver Store 和状态目标核对 | 通过 | 通过 |
| 独立 AppId 注册信息、目标名称与安装位置检查 | 通过 | 通过 |
| 无同意拒绝、错误归属拒绝卸载 | 通过 | 通过 |
| 自有资源清理、预存驱动与证书保留（发布前） | 通过 | 通过 |
| OSS 下载 EXE 安装/重复安装/错误归属拒绝/正常卸载 | 通过 | 通过 |
| runner 与本机两套公开 ZIP/EXE/manifest | HTTP 200，大小/哈希/提交一致 | HTTP 200，大小/哈希/提交一致 |
| 真实 Windows 10 + BeeOne 加载联网 | 未执行 | 未执行 |

实际提取包内 INF：2004 `[Standard.NTamd64]`；22H2 `[Standard.NTamd64.10.0...19045]`，Manufacturer 行使用同一 decoration。两个包都仍只启用 `USB\MS_COMP_WINNCM` 样例匹配。安装状态记录 target 分别为 `2004`/`22h2`，最低 build 分别为 19041/19045，Driver Store 结果 verified=true。两个 runner 各自 oem13.inf，属于独立系统，不能把相同 OEM 编号误认为同一包。

## 产物与完整性


### Windows 10 version 2004 x64

- [最新 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/windows-ncm-driver-windows10-2004-x64-Setup.exe) / [本轮固定 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/425c56bb077226a8414106b5038f6888bd2cb20f/47030315604-1/windows-ncm-driver-windows10-2004-x64-Setup.exe)；2456716 字节，SHA256 `db4d218d00898f5bb6d24e05f1595962e9e2dae04e7e11bd25c41630ddada4ef`。
- [最新 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/windows-ncm-driver-windows10-2004-x64-Release.zip) / [本轮固定 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/425c56bb077226a8414106b5038f6888bd2cb20f/47030315604-1/windows-ncm-driver-windows10-2004-x64-Release.zip)；658160 字节，SHA256 `83b67ac71127286161777b18fb39b04855b5613f884495ba9ad0994c5d4661f4`。
- [最新 manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json) / [固定 manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/425c56bb077226a8414106b5038f6888bd2cb20f/47030315604-1/manifest.json)。

### Windows 10 version 22H2 x64

- [最新 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/windows-ncm-driver-windows10-22h2-x64-Setup.exe) / [本轮固定 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/425c56bb077226a8414106b5038f6888bd2cb20f/47030315604-1/windows-ncm-driver-windows10-22h2-x64-Setup.exe)；2456651 字节，SHA256 `9c06fd30802aad2cff22de170b189014a73491422dcc62e4c1657bf2fce75212`。
- [最新 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/windows-ncm-driver-windows10-22h2-x64-Release.zip) / [本轮固定 ZIP](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/425c56bb077226a8414106b5038f6888bd2cb20f/47030315604-1/windows-ncm-driver-windows10-22h2-x64-Release.zip)；657731 字节，SHA256 `647c0eff039b9d06c04273a23f9016f086e46eb55378a0d930fec1568b534fa5`。
- [最新 manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/manifest.json) / [固定 manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/425c56bb077226a8414106b5038f6888bd2cb20f/47030315604-1/manifest.json)。

## 证据与复验

GitHub artifact：`windows-ncm-driver-windows10-2004-425c56bb077226a8414106b5038f6888bd2cb20f`、`windows-ncm-driver-windows10-22h2-425c56bb077226a8414106b5038f6888bd2cb20f`；诊断为 `ncm-build-diagnostics-2004-47030315604` 与 `ncm-build-diagnostics-22h2-47030315604`。每套保存 target-profile.json、框架求值、INF/构建日志和 installer-local/installer-oss 的状态/结果/耗时/安装日志。本机已取回四套 artifact，并从下载 ZIP 独立读取实际 INF。

```sh
python3 scripts/verify_public_release.py --expected-target 2004 --manifest-url 'https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json' --expected-commit '425c56bb077226a8414106b5038f6888bd2cb20f'
python3 scripts/verify_public_release.py --expected-target 22h2 --manifest-url 'https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/windows10-22h2/latest/manifest.json' --expected-commit '425c56bb077226a8414106b5038f6888bd2cb20f'
```

两条命令本机均通过，每套分别核对 latest/版本 ZIP 的 9 个文件哈希、EXE、清单目标与 INF OS decoration。latest 以后更新时应使用对应新提交或本轮固定 manifest。本轮 CI 无失败或发布阻塞。runner 为 Windows Server 2022，实际 Windows 10 22H2 硬件加载/联网仍需另行验收。
