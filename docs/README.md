# 项目文档

本目录保存项目架构、设计、实施计划、问题记录、测试记录和外部参考资料。项目目标以 `design.md` 为准：在 Windows 10 上让 USB 连接的 BeeOne 设备免驱运行，并使用 GitHub Actions 编译、上传阿里云 OSS。代码变更遵循“先计划、后实施、再记录”的顺序。

- `architecture.md`：代码和文档目录的当前架构。
- `design.md`：产品目标和总体设计。
- [编译下载与安装 README 指南](README-编译下载与安装指南.md)：触发构建、下载安装程序、安装、验证和参考链接；面向开发与测试人员。
- [Windows 驱动编译部署复盘](Windows驱动编译部署复盘.md)：本轮执行路径、卡点分析、踩坑记录和类似任务执行要点。
- `plan/`：待实施事项、技术决策及其生命周期。
- `tracking/`：每轮任务的实施报告。
- `problems/`：实施中遇到的问题和处理结论。
- `testing/`：测试规范和测试记录。
- `references/`：不参与构建的外部参考资料。
- `../src/`：项目自己的 C++ 源代码，当前包含 BEEONE USB/PnP 探测器。
- `../tests/`：项目测试代码。

2026-12-01 已完成 Windows 10 2004 Host 参考驱动的 Actions 编译、测试签名、打包、OSS 发布和匿名下载验收，见 [测试记录](testing/编译部署端到端验证.md) 与 [实施报告](tracking/编译部署闭环验收.md)。真实 BeeOne 硬件适配、加载和联网仍待验收，Function 示例暂不构建。

Windows EXE 安装程序已通过真实安装、重复安装、卸载、预存资源保留和 OSS 下载后重测，见 [EXE 测试记录](testing/EXE安装程序端到端验证.md)、[安装器实施报告](tracking/Windows安装器与OSS发布.md) 和 [安装器源码说明](../installer/README.md)。

新增目标：[Windows 10 22H2 构建端到端验证](testing/Windows10-22H2构建端到端验证.md)、[增加 22H2 驱动构建报告](tracking/增加22H2驱动构建.md)。

真机适配：[BeeOne 真机 USB 与匹配验证](testing/BeeOne真机USB与匹配验证.md)，含 Windows 设备 ID 采集与验收方法。

Windows 真机基准：[正常机 NCM 对照验证](testing/Windows正常机NCM对照验证.md)。

已成功的手动安装路径与工具分析：[BeeOne 关联微软 NCM 驱动](BeeOne手动关联微软NCM驱动与EXE自动化分析.md)。
