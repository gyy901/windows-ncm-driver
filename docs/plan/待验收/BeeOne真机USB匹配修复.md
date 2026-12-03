# BeeOne 真机 USB 匹配修复

日期：2026-12-03。

## 需求与已知证据

用户已将 BeeOne 连接本机，要求读取设备 ID 并修复 Windows 安装后无法关联。当前主机为 macOS；只读系统枚举已发现 BeeOne AI Device，VID=0525、PID=A4A1、bcdDevice=0601、bDeviceClass/SubClass/Protocol=02/00/00，单配置。IORegistry 已显示控制接口 0 为 02/0D/00，数据接口 1 为 0A/00/01，macOS AppleUSBNCMControl/Data 已绑定并产生 en3，链路活动。真实 Windows PnP 实例及错误码尚未直接取得。

## 需求拆解

1. 保存去除序列号等无关身份信息的设备与接口证据，读取原始配置描述符，确认 NCM union/IAD、接口数量和端点。
2. 对照 Microsoft USB 身份/复合枚举规则及 Host 示例的接口选择实现，确定绑定设备还是 MI_00 功能接口；不得只看到 VID/PID 就强绑复合父节点。
3. 在修改代码前记录最终 INF 匹配决策；保持 2004/22H2 矩阵、CAT 重签、中文 EXE 与资源归属保护。
4. 增加有意义的真实描述符/匹配范围验证，CI 读实际 INF 验证两目标包含精确 BeeOne 项并继续安装卸载/OSS 验收。
5. 收集可行的本机 NCM 链路证据；如本机无 Windows，不将 macOS 或 CI 入库冒充 Windows 真机绑定。提供重建后的安装包和 Windows 结果采集办法。

## 方案比较

- 启用所有 USB NCM 类匹配：覆盖范围过大，设备已知时不优先。
- 加入精确 VID/PID 的正确设备/接口匹配：范围可控，须先确认单功能设备与 Windows 枚举规则，优先。
- 修改 BeeOne 固件添加 Microsoft OS Compatible ID：需要固件源码/部署流程，本任务暂无依据，暂不采用。
- 只在 Windows 手工强制选驱动：不可重复、无法确保父/接口正确，不采用。

## 当前决策与顺序

先继续只读读取描述符和主机网络证据，再补充最终绑定对象与 INF 项后实施。继续保留硬件未验证字段，只有真实 Windows 绑定/联网通过才关闭此前设备关联问题。

## 参考

- https://learn.microsoft.com/en-us/windows-hardware/drivers/install/standard-usb-identifiers
- https://learn.microsoft.com/en-us/windows-hardware/drivers/usbcon/enumeration-of-the-composite-parent-device
- https://learn.microsoft.com/en-us/windows-hardware/drivers/usbcon/support-for-interface-collections
- https://github.com/microsoft/NCM-Driver-for-Windows

## 最终匹配决策（修改代码前）

只读读取 IOUSBLib 缓存配置描述符成功，未打开/复位/夺占设备：总长 94 字节，唯一 IAD 从接口 0 开始、涵盖 2 个接口，功能类 02/0D/00；CDC Union master=0/slave=1；NCM 1.0；控制 0/alt0 中断 IN，数据 1/alt0 零端点、1/alt1 bulk IN/OUT，除此没有其他功能。设备级 class=02/00/00 不满足 Windows 默认 USB COMPOSITE（00 或 EF/02/01）的条件，故不能凭空要求 MI_00 子节点；本次匹配整台单 NCM 功能设备，由 Host 同时管理控制/数据接口。上游 Host 源码正是联合选择这两个接口，与观察一致。

采用精确 `USB\VID_0525&PID_A4A1&REV_0601`，保留原样例项，加入 BeeOne 测试网卡名称。0525/A4A1 不是独占 BeeOne 的 VID/PID，采用实测 REV 限制到本轮固件，不增加无 REV 的父设备匹配、不猜 MI、不启用通用 NCM 类、不改离线快照。后续固件改变版本或功能组合时重新采证，不自动扩大匹配。

用 Python 统一生成和核验实际 INF，修改必须发生在 StampInf/Inf2Cat/签名前；两目标完整重建。记录 descriptor fixture 与策略版本到 manifest，CI/公开复验对精确允许列表核验，拒绝串入泛匹配。将安装器版本提高到 1.0.1，便于用户识别适配包。本机 macOS DHCP 已得到 192.168.77.2/24，ping BeeOne 192.168.77.1 三次均成功；这证明硬件 NCM 功能有效，不能代替 Windows 加载测试。已向用户询问 Windows 测试机可用性，先继续完成修复包。

## 实施结果与剩余验收

运行 [47032365495](https://github.com/gyy901/windows-ncm-driver/actions/runs/47032365495) 双目标成功，提交 `586f407b6cad38f799e7f3e0d1af796d82fd15fc`；已重建 1.0.1、通过真实 EXE 资源保护和 OSS 下载复测。本机公开下载的目标、策略、精确 ID、INF 和完整性均通过，诊断日志已取回。用户已获 Windows GUI/PowerShell ID 采集方法。剩余：真实 Windows 直接 PnP 输出与设备选中 INF、加载、联网、插拔；未完成前保持待验收，不将云端入库当作硬件修复完成。
