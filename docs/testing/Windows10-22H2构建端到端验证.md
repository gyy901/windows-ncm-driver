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

待推送本轮提交触发矩阵后补充 run ID、构建提交、每目标结果、产物链接与哈希。此处不提前声称已通过。
