# Windows 正常机驱动对照

日期：2026-12-03。用户要求通过已建立的 UU 远程会话检查正常识别 BeeOne 的 Windows 电脑，作为另一台故障电脑的参照。

通过 UU 读取设备管理器画面；远程画面坐标控制返回 noWindowsAvailable，改用 UU 自带终端，通过可访问原生窗口输入只读 PowerShell 查询完成。未安装/卸载驱动、改证书、安全或网络配置。

取得 Windows 10 Pro 2004/19041.1、0525/A4A1/0601、无 MI 的设备实例、NCM 类兼容 ID、ProblemCode=0、usbncm.inf、UsbNcm 服务 Running、微软签名有效的 UsbNcm.sys；网卡 Up、192.168.77.2，指定源地址 ping BeeOne 三次均成功。该结果验证的是微软驱动，不能记作项目自编译 UsbNcmSample 的实机验收。详细结果见 [测试记录](../testing/Windows正常机NCM对照验证.md)。

用户确认目前只能访问正常机，因此原问题继续待处理。记录了对照路线，暂不改代码或发布。历史迁移失败和配置事件不代替当前故障机 ProblemCode；下轮应比较故障机实际 INF/SYS、签名、当前错误码、服务及网络状态。

本轮为只读硬件对照与文档校正，无代码变更，无需重跑编译。文档同步后提交推送。
