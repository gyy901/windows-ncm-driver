# 项目架构

## 一、项目简述

本项目用于在 Windows 10 上为通过 USB 连接的嵌入式设备 BeeOne 实现 NCM（Network Control Model）网卡驱动，使用户无需手动安装专用驱动即可使用设备网络能力。

当前仓库还包含一个不修改系统状态的 BEEONE PnP/USB 探测器，用于在驱动开发前确认设备身份、PnP 属性和 USB 父节点链。Microsoft `NCM-Driver-for-Windows` 是离线参考快照，用于理解 Windows NCM 驱动和 NetAdapterCx 的模块划分，不属于本项目实现，也不自动参与本项目构建。

## 二、当前进度

- 2026-12-02 用户首次反馈真实 Windows 安装后 BeeOne 仍提示驱动未安装；当前发布 INF 只有 `USB\MS_COMP_WINNCM` 样例匹配，真实 ID 和错误代码尚待采集。驱动入库验收没有覆盖设备匹配/加载，见 [问题记录](problems/待处理/BeeOne入库后设备未匹配.md)。

- 产品目标已明确：Windows 10、USB 连接的 BeeOne 和免驱使用体验。
- 已完成 `src/beeone-detector/` 第一版，实现 CMake 配置、设备属性探测、USB 父节点遍历、目录说明和文本匹配测试。
- macOS 和 GitHub Windows runner 已通过平台无关 CTest；Windows runner 已编译 BEEONE 探测器，真实 BEEONE 插拔仍待硬件验证。
- Microsoft NCM 参考代码及其 DMF 子模块已以浅层快照纳入 `docs/references/`。
- 已通过手动 Actions 运行 46571157078 完成 release_2004 Host 编译、测试签名、打包、OSS 发布，以及 runner/本机匿名下载验收。BeeOne 独立驱动、正式签名与真实系统加载仍待实现；Function 示例暂不构建。

## 三、技术栈与运行环境

- C/C++17、CMake。
- Windows 10 目标环境。
- Windows Driver Kit（WDK）、Visual Studio 和 Windows SDK，用于 NCM 驱动构建。
- NetAdapterCx，用于连接网卡适配器对象和 Windows 网络栈。
- USB NCM 规范及 Host/Function 两侧数据传输逻辑。
- NTB（NCM Transfer Block）数据报文打包与解包。
- SetupAPI 和 Config Manager，用于 BEEONE PnP/USB 探测器。
- GitHub Actions Windows runner，用于远程编译、测试和后续签名流程。
- 阿里云 OSS，用于保存构建产物和测试分发文件。

workflow 位于 `.github/workflows/windows-10-2004-ncm.yml`，SDK/WDK 头文件与库固定 `10.0.19041.0`、KMDF 1.31、NetAdapterCx 2.0；MSBuild 集成和构建工具使用预装 26100 版本，OSS region 为上海 `cn-shanghai`。`scripts/build_ncm.ps1` 下载锁定的 release_2004/DMF 至 `build/ncm-source/`，只构建 PC 使用的 Host，不把 release_21H2 离线参考作为输入。

## 四、系统与发布链路

```
BeeOne USB 设备
      │
      ▼
Windows 10 PnP/USB 探测器 ──确认设备身份与 USB 拓扑
      │
      ▼
Windows NCM 驱动 ──NetAdapterCx / USB NCM / NTB
      │
      ▼
Windows 网络栈

GitHub Actions Windows runner
      │  编译、测试、测试签名、完整驱动包
      ▼
阿里云 OSS 版本产物与 latest → 匿名下载校验
```

BEEONE 探测器是诊断和开发辅助工具，不是 NCM 驱动本体；它不安装驱动、不修改设备状态、不打开设备业务协议句柄。

## 五、目录结构

```
windows-ncm-driver/
├── AGENTS.md                         协作规则和项目维护约定
├── README.md                         项目简介、当前能力和构建说明
├── CMakeLists.txt                    CMake 构建入口
├── file.lock                         文件操作占用登记
├── .gitignore                        凭证、依赖和构建产物忽略规则
├── src/                              项目自己的 C++ 源代码
│   ├── README.md                     源代码目录说明
│   └── beeone-detector/              BEEONE PnP/USB 探测工具
├── tests/                            项目测试代码
├── scripts/                          构建打包与 OSS 发布脚本
├── installer/                        Windows EXE 向导与驱动安装/卸载逻辑
├── .github/
│   └── workflows/                    Windows 10 2004 构建发布 workflow
└── docs/
    ├── README.md                     文档目录说明
    ├── architecture.md               本文档：架构、边界和目录结构
    ├── design.md                     顶层目标与设计思路
    ├── testing/                      测试规范和测试记录
    ├── plan/                         实施计划与技术决策
    │   ├── 待实施/                    尚未开始执行的计划
    │   └── 已完成/                    已执行完成的计划
    ├── tracking/                      每轮任务的实施报告
    ├── problems/                      问题、卡点和异常记录
    │   └── 待处理/                    尚未解决的问题
    └── references/                    外部资料和参考代码快照
        ├── README.md                  参考资料总说明
        └── NCM-Driver-for-Windows/   Microsoft NCM 参考代码快照
```

## 六、项目自己的代码边界

### `src/beeone-detector/`

诊断工具计划使用 Windows SetupAPI 和 Config Manager：

- 枚举当前存在的 PnP 设备。
- 在设备描述、友好名称、总线报告名称、制造商、硬件 ID 和兼容 ID 中匹配 `BEEONE` 或命令行指定的名称。
- 沿 Config Manager 父节点链确认设备是否通过 USB 或 USB Hub 接入。
- 提供文本和 JSON 输出，以及脚本可用的退出码。

该工具只负责识别和报告，不安装驱动、不修改系统设备状态。实现入口为 `src/beeone-detector/main.cpp`，使用方式和退出码见该目录 README。

### NCM 驱动主体

驱动主体尚未实现。后续应面向 BeeOne 的实际 VID/PID、USB 描述符和 NCM 设备形态，独立确定：

- 设备是由 Host 侧驱动接入，还是需要 Function 侧配合。
- NetAdapterCx 适配器生命周期和队列实现。
- NTB 16/32 位格式、控制请求、数据传输和中断处理。
- Windows 10 支持范围、签名方式和安装/免驱分发方式。

## 七、参考代码结构

`docs/references/NCM-Driver-for-Windows/` 的主要模块来自 Microsoft 官方示例：

- `adapter/`：基于 NetAdapterCx 的适配器、发送队列和接收队列逻辑。
- `common/`：NTB 打包/解包及共享的预分配缓冲区和 WDF 请求管理。
- `host/`：USB Host 侧 `UsbNcmSample.sys` 示例驱动。
- `function/`：USB Function 侧 `UsbNcmFnSample.sys` 示例驱动。
- `inc/`：跨模块头文件、回调接口、NET_RING 辅助接口和 NTB 接口。
- `projects/` 与 `usbncm.sln`：Visual Studio 工程和解决方案。
- `dmf/`：上游 DMF 子模块的浅层快照。

参考快照的具体来源、分支、提交号和更新方式见 [`references/README.md`](references/README.md)。

## 八、边界与依赖关系

```
BeeOne 需求与设备事实
          │
          ▼
本项目设计/实现  ──参考──>  docs/references/NCM-Driver-for-Windows/
          │
          ├── BEEONE PnP/USB 探测器
          └── Windows 10 NCM 驱动
```

- 参考代码是只读式设计输入，不能直接当作本项目的发布驱动。
- 参考代码目录不纳入本项目构建入口，避免把上游 Visual Studio 工程和 DMF 依赖误接入本项目。
- 若后续需要复用上游实现，应先在 `docs/plan/` 记录许可证、代码边界、适配点和测试策略。
- OSS 只保存构建产物，不作为源代码或驱动依赖的事实来源。
- workflow 的 runner 是 Windows Server 2022；Windows 10 2004 通过 SDK/WDK 目标版本表达，不把 runner 宿主版本当作驱动目标版本。

## 九、2004 参考驱动构建与分发

- NCM：`40118f55a0843221f04c8036df8b97fa3512a007`；DMF：`38829d0d112d390835f556997d1cc526e0294364`，两者均为 MIT 许可，随产物分发许可证。
- CI 在临时源码副本修正上游 Host INF 误用 Function catalog 名称的问题；包内只取编译输出中同目录的 SYS、StampInf 后 INF、CAT，附公开测试证书和来源 manifest。
- OSS 凭证只由 Secrets 注入；只设置项目发布对象的公开读，不改桶 ACL。路径为 `windows-ncm-driver/releases/<commit>/<run>-<attempt>/`，另提供 `latest/`。使用工作流并发组串行发布，manifest 在 ZIP 下载校验后更新。
- CI 成功仅证明构建和分发链路；测试签名、示例硬件 ID、BeeOne 适配和真实系统加载状态必须如实标注。

## 十、Windows 可执行安装程序

Actions 在完整驱动包生成后，使用固定 Inno Setup 6.7.4 将 payload 和安装脚本编译为单文件 EXE；引导为 x86，系统门槛和驱动 payload 为 Windows build >=19041、x64。安装器经 UAC 提升权限，用户明确选择测试证书信任后调用 PnPUtil 入库并尝试更新匹配设备，记录 OEM INF、实际 Driver Store 结果及证书归属。卸载验证包身份，只移除自己拥有的包和新增证书。

工作流在 OSS 发布前实际执行安装/重复安装/卸载，发布后匿名下载 EXE 再执行；独立公开下载脚本检查 EXE/ZIP 的两套地址与哈希。云端没有 BeeOne，驱动入库成功不代表设备绑定或联网。安装 EXE 本身没有正式代码签名。

2026-12-01，运行 46576287905 已完成上述 EXE 闭环验收，并验证错误归属拒绝卸载、预存资源保留和新增证书清理。详细证据见 [EXE 安装记录](testing/EXE安装程序端到端验证.md)。

安装器现固定默认简体中文，不继承旧英语语言设置；文件复制结束后显示滚动进度及后端实际阶段。PowerShell 通过阶段协议驱动 Inno 状态文字，记录每阶段及总耗时；目标包查询采用 OEM INF 大小/哈希筛选和 SetupAPI Driver Store 解析，卸载定点校验 OEM INF，避免 DISM 全系统驱动扫描。真实设备更新的耗时由 Windows/PnPUtil 决定。

2026-12-01，运行 46582341677 已通过中文与安装等待修复回归并发布 OSS：默认语言/阶段日志、目标包验证、完整归属保护、下载后安装卸载均通过。耗时及边界见安装测试记录。


## 十一、Windows 10 22H2 构建目标

Actions 同一工作流以 2004/22h2 矩阵独立构建 Host 驱动与中文 EXE。目标配置源 `scripts/windows-targets.json` 由 PowerShell/Python 共用；二者 API 工具链同为 19041，22H2 的系统最低 build 为 19045。22H2 INF 在 catalog 生成/签名前添加 Models OS decoration，EXE 门槛和状态记录相同 build，默认目录与 AppId 独立。2004 发布路径保持，22H2 使用独立 OSS 前缀 `windows-ncm-driver/releases/windows10-22h2/`，每目标分别维护 latest 与版本 manifest；工作流级并发组继续防止不同运行乱序发布。单目标失败不取消另一个目标。

验收包括每目标完整安装/重复安装/卸载和资源保护、OSS 下载复测、目标与 INF 限制一致性。Windows Server runner 不等同真实 Windows 10 22H2；此改动不修改 BeeOne 硬件 ID 匹配逻辑。实际构建结果见 [22H2 端到端记录](testing/Windows10-22H2构建端到端验证.md)。

2026-12-03，运行 47030315604 的 2004/22h2 两个 job 均成功，完整编译、EXE 安装卸载与 OSS 下载回归已通过；本机验证两套 manifest/EXE/ZIP 和真实 INF OS decoration，22H2 下载前缀已生效。


## 十二、BeeOne 实测匹配

2026-12-03 取得 Mac 直连设备公共 USB 描述符：0525/A4A1/0601、设备类 02/00/00、唯一 NCM IAD 与接口 0/1。Windows 构建输入由 `scripts/prepare_ncm_inf.py` 在签名前加入精确 REV 的整设备匹配，策略存于 `scripts/beeone-device.json`，脱敏证据存于 tests/fixtures。Host 同时管理 NCM 控制/数据接口，不开放通用类、不猜 MI。manifest/state 与公开复验核对策略。Mac 上 DHCP/ping 已通过；Windows 内核加载、联网及插拔仍按真机验收标准处理。

精确匹配 1.0.1 已通过运行 47032365495 的双目标自动验收和 OSS 公开复验；Windows 真机绑定/加载/联网尚待用户采集结果。

2026-12-03 新增真实 Windows 正常机基准：微软签名的 UsbNcm/usbncm.inf 在 2004/19041.1 上已启动并与 BeeOne 通信。该路径与项目测试签名 UsbNcmSample 不同；故障机排查须先区分实际选中包、加载结果与网络状态，详见 [对照验证](testing/Windows正常机NCM对照验证.md)。

2026-12-04，用户确认手动选择本机 Microsoft/UsbNcm Host Device 可完成原故障设备安装关联。拟新增原生 x64 SetupAPI/NewDev 关联工具，使用现有微软驱动；仅完成可行性分析，未新增程序或替换当前参考包。未知类设备的网络类候选选择、指定实例安装和缺包/重启/恢复须原型验证。详见 [操作与自动化分析](BeeOne手动关联微软NCM驱动与EXE自动化分析.md) 和 [待实施计划](plan/待实施/微软NCM自动关联工具.md)。
