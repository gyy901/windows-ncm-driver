# BEEONE 设备 USB 探测器

## 需求拆解

1. 在 Windows 上枚举当前已存在的 PnP 设备。
2. 默认查找名称为 `BEEONE` 的设备，并允许通过命令行参数替换匹配名称。
3. 输出设备描述、制造商、类别、服务、硬件 ID、实例 ID 等信息。
4. 通过 PnP 父节点链判断是否挂在 USB 总线上，并输出连接方式、位置和父节点链。
5. 在未找到、找到但不是 USB、找到且是 USB 三种情况下提供可脚本化的退出码。

## 背景与范围

BEEONE 的 VID/PID、USB 类别和厂商驱动信息尚未提供，因此第一版不硬编码某一组 VID/PID，而是匹配 Windows PnP 暴露的设备描述、友好名称、总线报告名称、制造商、硬件 ID 和兼容 ID。随后使用 Config Manager 的父节点关系确认 USB 连接。本工具只负责识别和报告，不安装驱动、不打开设备句柄、不读取业务协议，也不修改系统设备状态。

## 方案与决策

采用 Windows SetupAPI + Config Manager：

- `SetupDiGetClassDevsW(..., DIGCF_ALLCLASSES | DIGCF_PRESENT)` 枚举当前设备。
- 从设备描述、友好名称、总线报告名称、制造商、硬件 ID 和兼容 ID 中不区分大小写匹配目标名称。
- 使用 `CM_Get_Parent` 向上遍历父节点；当前节点或任一父节点的实例 ID/枚举器明确为 USB 时，判定为 USB 连接。
- 默认文本输出，同时提供 `--json`、`--name`、`--all` 和 `--verbose`。
- 退出码：`0` 找到且确认 USB；`1` 没找到或未确认 USB；`2` 参数或枚举错误。

底层 USB Hub IOCTL 暂不采用，保留给后续需要精确物理端口号或 USB 描述符的场景。

## 参考链接

- [SetupDiGetClassDevsW](https://learn.microsoft.com/windows/win32/api/setupapi/nf-setupapi-setupdigetclassdevsw)
- [SetupDiGetDeviceRegistryPropertyW](https://learn.microsoft.com/windows/win32/api/setupapi/nf-setupapi-setupdigetdeviceregistrypropertyw)
- [CM_Get_Parent](https://learn.microsoft.com/windows-hardware/drivers/ddi/wdm/nf-wdm-cm_get_parent)
- [CM_Get_DevNode_PropertyW](https://learn.microsoft.com/windows-hardware/drivers/ddi/cfgmgr32/nf-cfgmgr32-cm_get_devnode_propertyw)

## 实施状态与验收

实现已完成，代码位于 `src/beeone-detector/`，跨平台 CTest 已通过。2026-12-01 已通过 GitHub Actions Windows 原生 x64 Release 编译和 CTest；计划保持待验收，剩余项为 Windows + BEEONE 实物插入/拔出和 JSON 输出验证，见 `docs/problems/待处理/BEEONE探测器Windows端验证受限.md`。

