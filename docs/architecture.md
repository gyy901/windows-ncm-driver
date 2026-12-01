# 项目架构

## 一、项目简述

本项目用于在 Windows 10 上为通过 USB 连接的嵌入式设备 BeeOne 实现 NCM（Network Control Model）网卡驱动，使用户无需手动安装专用驱动即可使用设备网络能力。

当前仓库还包含一个不修改系统状态的 BEEONE PnP/USB 探测器，用于在驱动开发前确认设备身份、PnP 属性和 USB 父节点链。Microsoft `NCM-Driver-for-Windows` 是离线参考快照，用于理解 Windows NCM 驱动和 NetAdapterCx 的模块划分，不属于本项目实现，也不自动参与本项目构建。

## 二、当前进度

- 产品目标已明确：Windows 10、USB 连接的 BeeOne 和免驱使用体验。
- 已完成 `src/beeone-detector/` 第一版，实现 CMake 配置、设备属性探测、USB 父节点遍历、目录说明和文本匹配测试。
- 当前 macOS 环境已通过平台无关 CTest；Windows SDK 原生构建和真实 BEEONE 插拔验证仍待在 Windows 机器上执行。
- Microsoft NCM 参考代码及其 DMF 子模块已以浅层快照纳入 `docs/references/`。
- NCM 驱动主体、GitHub Actions Windows 构建、签名、阿里云 OSS 上传和端到端测试尚未完成。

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

GitHub Actions 和 OSS 是 `docs/design.md` 中确定的构建发布方向，workflow 位于 `.github/workflows/windows-10-2004-ncm.yml`，使用 WDK/SDK `10.0.26100.0` 编译，并将最低目标固定为 `10.0.19041.0`，OSS region 固定为杭州 `cn-hangzhou`。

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
      │  编译、测试、签名（规划中）
      ▼
阿里云 OSS 构建产物（规划中）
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
