# 构建与发布脚本

本目录包含 GitHub Actions 使用的可复用脚本：

- `build_ncm.ps1`：安装 19041 WDK，检出固定的 Microsoft NCM release_2004 与 DMF，以 KMDF 1.31、NetAdapterCx 2.0 构建 x64 Release Host，保存实际求值的框架属性和日志；只修正临时源码的 Host catalog 名。MSBuild 集成和校验工具使用预装 26100，头文件与库使用 19041。
- `package_windows_artifacts.ps1`：收集完整 SYS/StampInf 后 INF/CAT 驱动包、公开测试证书、许可证、PDB 和探测器，生成 ZIP 与 SHA-256 manifest；缺少任一驱动或有效 INF、CAT、证书则失败。
- `DRIVER-PACKAGE-README.txt`：随 ZIP 分发的说明，标明测试签名、示例设备 ID 和硬件验收边界。
- `publish_oss.py`：用固定 `oss2==2.19.1` 上传 OSS，以 `<commit>/<run>-<attempt>/` 保留版本；匿名下载校验版本与 latest ZIP，并核对两套公开 manifest。
- `verify_public_release.py`：完全不使用云凭证，从公开 manifest 重新下载两套包，逐文件核对哈希/大小，检查完整 Host 包、已处理 INF、x64 PE、驱动签名表、许可证及公开证书。支持 `--manifest-url` 和 `--expected-commit`，在 CI 与本机均可复验。
- `build_installer.ps1`：按固定 SHA256 下载 Inno Setup 6.7.4，生成单文件 EXE，并把 EXE 大小、哈希、目标系统和架构写入发布 manifest。
- `test_installer.ps1`：仅在临时 runner 上实际安装/重复安装/卸载，验证 Driver Store 和新增证书清理，保留独立日志。OSS 发布后下载 EXE 再执行同一验收。

安装器源码和行为见 [`installer/README.md`](../installer/README.md)。发布脚本通过 `--installer` 同时上传 EXE 和 ZIP，独立下载检查会核对两套 EXE 的哈希和 PE；运行行为由 Windows 安装验收验证。

目标 Windows 10 version 2004 x64，固定 WDK/SDK `10.0.19041.0`。OSS 环境变量为 `ALIBABA_CLOUD_ACCESS_KEY_ID`、`ALIBABA_CLOUD_ACCESS_KEY_SECRET`、`ALIBABA_CLOUD_OSS_BUCKET`、`ALIBABA_CLOUD_OSS_REGION=cn-shanghai`，由 Secrets 注入。只设置发布对象的公开读，不修改桶 ACL。

发布完整性测试：`python -m unittest discover -s tests -p 'test_*.py' -v`。运行顺序、端到端验证及硬件测试见 [测试规范](../docs/testing/README.md)。

打包脚本的签名验收仅在临时 GitHub Actions runner 执行：暂时将本轮公开测试证书加入 LocalMachine Root，用 SignTool 验证 SYS/CAT 签名和 catalog 成员关系，finally 删除本次新增证书。独立公开下载复验脚本可以直接在本机运行，不导入证书、不读取云凭证。

安装验收还检查默认 `zhcn` 语言、Inno 日志实际收到的全部阶段和后端耗时。`action-timings.json` 保存每次 EXE 运行时间；`legacy-scan-timing.json` 保存同机一次旧 DISM 全扫描基线。耗时用于诊断，不设依赖 runner 性能的固定门槛。

## Windows 10 双目标

- `windows-targets.json`：`2004` / `22h2` 目标名称、最低系统 build、INF Models decoration、文件名、AppId/安装目录、源码锁定和 OSS 前缀的事实源。工具链均为 19041，目标最低 build 分别为 19041/19045。
- `Get-DriverTarget.ps1` / `driver_targets.py`：PowerShell/Python 共享读取和验证目标；发布前拒绝目标、来源、文件名及安装门槛不一致。
- `build_ncm.ps1`、`package_windows_artifacts.ps1`、`build_installer.ps1`、`test_installer.ps1` 均支持 `-Target 2004|22h2`，默认 2004。22H2 INF 在编译签名前设置 `NTamd64.10.0...19045`。
- `publish_oss.py --target 22h2` 发布至 `windows-ncm-driver/releases/windows10-22h2/`，2004 继续使用原 `releases/`，两套 latest/版本 manifest 独立。
- `verify_public_release.py --expected-target 22h2` 核对目标、内部 manifest、INF OS 限制及 EXE 门槛；默认 2004，并兼容旧版 2004 manifest。

`DRIVER-PACKAGE-README.txt` 是模板，打包时替换目标系统及最低 build。`build/logs/target-profile.json` 记录实际目标；本轮验证见 [22H2 端到端记录](../docs/testing/Windows10-22H2构建端到端验证.md)。


## BeeOne 实测硬件匹配

`beeone-device.json` 为当前 0525/A4A1/0601 设备匹配策略；`prepare_ncm_inf.py` 在签名前注入精确 REV 硬件 ID、网卡名称、catalog 修正和目标 OS decoration，并在编译后核验允许列表，拒绝无 REV、猜 MI 或泛类扩展。`tests/fixtures/beeone-usb-0601.json` 是单 NCM 功能证据。manifest/state 记录策略版本；旧公开版本无该字段时仍可按历史逻辑复验。

`capture_beeone_usb_macos.c` 是可选只读采集器，`xcrun clang scripts/capture_beeone_usb_macos.c -framework IOKit -framework CoreFoundation -o /tmp/beeone-usb-read` 后运行；只读缓存描述符，不打开/夺占/复位设备，不收集序列号。Mac 上采集不能替代 Windows 加载验收。
