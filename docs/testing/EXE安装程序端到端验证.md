# EXE 安装程序端到端验证

## 需求与边界

2026-12-01，在已有 Host 驱动发布流程上增加单文件 Windows EXE 安装程序，上传 OSS 并执行真实安装、卸载和下载验收。Windows runner 没有 BeeOne，Driver Store 入库不等于实际设备绑定、加载或联网；当前驱动仍是测试签名参考版本，安装 EXE 无正式 Authenticode 签名。

## 固定输入与验收步骤

- 驱动沿用 19041 头文件/库、KMDF 1.31、NetAdapterCx 2.0 和固定 release_2004/DMF 提交。
- Inno Setup 6.7.4，官方 release 编译器下载 SHA256：`a549929319f9120716677c685535ca4671e4b937b5fdc87e2585f32d8eb30e8c`。
- Inno 引导是 x86 PE；只允许 x64 系统、Windows build >=19041，payload 为 x64。
- 没有明确选择测试证书任务时，在复制文件前拒绝。
- 显式 `/TASKS=trusttestcert` 安装，调用 PnPUtil；独立查询 OEM INF、原始 INF 哈希、来源提交及证书存储。
- 重复安装保留包和证书归属；改坏归属哈希应拒绝卸载并保留文件，恢复记录后正常卸载。
- 卸载后查询 Driver Store 与新增证书，确认清理；不使用 /force，不修改 Secure Boot/测试模式，不自动重启。
- 独立预置同一驱动和证书，安装器应记录为非自有，卸载后它们仍存在；由测试夹具自行清理，不能依赖安装器误删。
- 发布 ZIP、EXE 及 manifest，匿名核对 latest/版本 EXE/ZIP 哈希，再从 OSS 下载 EXE 重复安装/卸载验收。本机额外匿名下载复验。

## 执行记录

| Run | 结果 | 证据与处理 |
| --- | --- | --- |
| [46575025727](https://github.com/gyy901/windows-ncm-driver/actions/runs/46575025727) | 失败，未上传 OSS | EXE 编译成功、未同意路径拒绝；WinPS 5.1 缺少 Get-FileHash，驱动步骤 exit 1 但 Inno 外层返回 0。通过状态文件独立检查发现，修正模块加载与自定义失败码。 |
| [46575635368](https://github.com/gyy901/windows-ncm-driver/actions/runs/46575635368) | 成功 | 本地及 OSS 下载 EXE 的安装/重复安装、错误归属拒绝卸载、正常卸载、证书清理均通过；两套公开 ZIP/EXE/manifest 校验成功。随后增加外部预存资源保护场景，另跑最终版本。 |
| [46576287905](https://github.com/gyy901/windows-ncm-driver/actions/runs/46576287905) | **最终成功** | 构建、安装/卸载、预存资源保留、发布、本机和 runner 匿名下载，以及 OSS 下载 EXE 安装/卸载全部通过。 |

## 最终结果

2026-12-01 12:39（北京时间），运行 **46576287905** 以 success 结束，事件为 workflow_dispatch，构建提交 `2414fdc4a6f79514012e974237ecf9bbe6aacf38`。

| 验收项 | 结果 |
| --- | --- |
| 驱动构建、CTest、Python 完整性测试 | 通过，Python 3/3；沿用 INF 与 SYS/CAT 签名检查 |
| 单 EXE 编译与输入校验 | 固定编译器 SHA256 匹配，Inno 编译成功 |
| 未选择测试证书任务 | 非零退出，在复制文件前拒绝 |
| 安装、重复安装 | 两次均检查真实 Driver Store、OEM INF、INF 哈希与提交 |
| 归属不匹配卸载 | 非零退出，驱动与安装文件保留；恢复记录后正常卸载 |
| 自有驱动/新增证书清理 | 正常卸载后查询均已清理 |
| 预先存在的包与证书 | 独立预置后安装再卸载，未被认领或删除，测试夹具自行清理 |
| OSS 下载 EXE 重测 | 两次安装验证 oem13.inf，随后拒绝错误归属、正常卸载及证书清理通过 |
| runner/本机公开下载 | 两套 ZIP/EXE/manifest 无凭证读取 HTTP 200，大小和哈希一致；ZIP 9 个文件核对通过 |
| OSS 对象 ACL | EXE 和 manifest 查询均为 public-read；未修改桶 ACL |

最终 EXE：**2454421 字节**，SHA256：`332dcbb0696592f23235b476d58ac1d386e6afae2664e6ebc0d77268ab787a69`。ZIP 为 647650 字节，完整哈希及源码信息见公开 manifest。

- [最新 EXE 安装程序](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/windows-ncm-driver-windows10-2004-x64-Setup.exe)
- [本轮固定版本 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/2414fdc4a6f79514012e974237ecf9bbe6aacf38/46576287905-1/windows-ncm-driver-windows10-2004-x64-Setup.exe)
- [最新 manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json)
- [固定版本 manifest](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/2414fdc4a6f79514012e974237ecf9bbe6aacf38/46576287905-1/manifest.json)

本机复验命令：

```sh
python3 scripts/verify_public_release.py --manifest-url 'https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json' --expected-commit '2414fdc4a6f79514012e974237ecf9bbe6aacf38'
```

该命令同时检查 latest 与版本地址；未来 latest 更新后，按新 manifest 的提交复验。历史固定版本内容保持不变。

## 证据位置

诊断 artifact 的 `installer-local/` 与 `installer-oss/` 保存 Inno 安装日志、拒绝路径日志、两次安装状态 JSON、驱动 transcript、卸载日志和结果 JSON。Job Summary 提供 ZIP/EXE 的最新及版本下载链接。

## 安装等待与中文回归（2026-12-01）

本轮追加：在英语 Windows runner 不传 `/LANG`，检查安装日志 `language=zhcn`；检查 Inno 实际接收到 Startup、ValidatePayload、FindExisting、TrustCertificate、InstallDriver、VerifyDriver、SaveState、Complete 全部阶段，检查后端 `BEEONE_TIMING`/`BEEONE_TOTAL_MS`。`action-timings.json` 记录安装/卸载实际耗时，`legacy-scan-timing.json` 记录同 runner 一次旧全驱动枚举开销。耗时比较不能代表用户硬件。继续覆盖无同意拒绝、重复安装、身份不匹配拒绝卸载、预存资源保留与 OSS 下载复测。


### 中文与等待修复验收结果

[本轮运行 46582341677](https://github.com/gyy901/windows-ncm-driver/actions/runs/46582341677) 于 2026-12-01 13:25（北京时间）success，事件 push，提交 `c2d310484c9c00403e2142ddcade4d003084f422`。首两轮 46581461481 / 46581943901 在发布前发现并拦截了 SetupAPI 参数问题，详见 [问题记录](../problems/已完成/安装进度满后等待.md)。

| 本轮验收项 | 结果 |
| --- | --- |
| Windows 编译、CTest、Python、签名、EXE 编译 | 全通过 |
| 默认中文、全部阶段回调、阶段/总耗时日志 | 全通过，language=zhcn，无 /LANG 参数 |
| 无同意拒绝、安装/重复安装、错误归属拒绝卸载 | 全通过 |
| 自有资源清理、外部预存驱动和证书保留 | 全通过 |
| OSS 下载 EXE 安装/重复安装/拒绝路径/卸载 | 全通过 |
| runner 与本机公开下载 EXE/ZIP/manifest | 两套地址均 HTTP 200，提交、大小及哈希一致 |
| 交互逐页截图、真实 BeeOne 加载联网 | 未执行 |

| 耗时证据 | 毫秒 |
| --- | ---: |
| 同机旧 DISM 单次全扫描（649 项） | 21657 |
| 新首次安装目标查询 / Driver Store 验证 | 21 / 67 |
| 新首次安装 PnPUtil | 626 |
| 新首次 / 重复安装 EXE 总耗时 | 7975 / 1626 |
| 新正常卸载 EXE 总耗时 | 1163 |
| OSS 下载首次 / 重复安装 EXE | 1954 / 1672 |
| OSS 下载正常卸载 EXE | 1130 |

旧成功运行的复制后后置等待为 36.287 s（本地）/26.492 s（OSS）；新流程对应 7.345 s /1.300 s。旧新为不同 runner 运行，不据此声称严格性能倍数。上述数据是无 BeeOne 的 CI 样本，现场连接设备后仍可能等待 Windows 更新设备。

[本轮固定中文 EXE](https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/c2d310484c9c00403e2142ddcade4d003084f422/46582341677-1/windows-ncm-driver-windows10-2004-x64-Setup.exe)：2455444 字节，SHA256 `fcf2ccadc414f189a28f8c3259c1bb5d0a4b9c61e9a48c9cd1f2c05a6aba90b9`。latest 已更新到本轮。manifest 语言为 zh-CN。诊断 artifact `ncm-build-diagnostics-46582341677` 保存 `installer-local/` 与 `installer-oss/` 下的全部日志、状态和耗时 JSON。

本机复验：`python3 scripts/verify_public_release.py --manifest-url 'https://tooljvip.oss-cn-shanghai.aliyuncs.com/windows-ncm-driver/releases/latest/manifest.json' --expected-commit 'c2d310484c9c00403e2142ddcade4d003084f422'`。
