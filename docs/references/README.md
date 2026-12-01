# 外部参考资料

本目录保存项目使用的外部代码和资料快照。内容用于阅读和设计参考，不默认参与项目构建；每个快照目录应说明来源、用途和许可证。

## Microsoft NCM Driver for Windows

- 来源：[Microsoft/NCM-Driver-for-Windows](https://github.com/microsoft/NCM-Driver-for-Windows)
- 快照日期：2026-12-01
- 上游分支：`release_21H2`
- 上游提交：`48d93213022dce92d518adc60c91fbbb0beab498`
- DMF 子模块提交：`882548892785584891aac15963de036ebd37f0f4`
- 获取方式：`git clone --depth 1 --recurse-submodules --shallow-submodules`
- 本地位置：[`NCM-Driver-for-Windows/`](NCM-Driver-for-Windows/)

快照包含 USB Host/Function 两侧示例驱动、NetAdapterCx 适配层、NTB 数据处理、INF/Visual Studio 工程和 DMF 子模块。嵌套 Git 元数据已移除，参考代码作为普通文件随本项目版本管理。

### 使用边界

- 参考代码不等同于本项目实现，不直接参与本项目构建或发布。
- 参考代码保留上游 `LICENSE`、`SECURITY.md` 和 `.gitmodules`，使用时遵守上游许可证和贡献要求。
- 若复用上游实现，应先在 `docs/plan/` 记录许可证、代码边界、适配点和测试策略。

### 更新方式

更新时重新执行带 `--depth 1 --recurse-submodules --shallow-submodules` 的浅克隆流程，记录新的主仓库提交和 DMF 提交，并同步更新本 README、`docs/architecture.md` 和实施报告。
