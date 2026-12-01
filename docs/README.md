# 项目文档

本目录保存项目架构、设计、实施计划、问题记录、测试记录和外部参考资料。项目目标以 `design.md` 为准：在 Windows 10 上让 USB 连接的 BeeOne 设备免驱运行，并使用 GitHub Actions 编译、上传阿里云 OSS。代码变更遵循“先计划、后实施、再记录”的顺序。

- `architecture.md`：代码和文档目录的当前架构。
- `design.md`：产品目标和总体设计。
- `plan/`：待实施事项、技术决策及其生命周期。
- `tracking/`：每轮任务的实施报告。
- `problems/`：实施中遇到的问题和处理结论。
- `testing/`：测试规范和测试记录。
- `references/`：不参与构建的外部参考资料。
- `../src/`：项目自己的 C++ 源代码，当前包含 BEEONE USB/PnP 探测器。
- `../tests/`：项目测试代码。

Windows 驱动的构建、测试、签名和 OSS 上传流程尚在实施中；流程落地后应同步更新 `architecture.md` 和本目录说明。
