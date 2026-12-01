# 引入 NCM 参考代码实施报告

## 需求

浅克隆 Microsoft `NCM-Driver-for-Windows` GitHub 仓库到 `docs/references/`，作为本项目的参考代码，并同步更新架构文档和相关 README。

## 实施思路

1. 检查项目当前目录和文档状态，确认 `docs/references/` 只有占位文件。
2. 先记录实施计划和方案取舍。
3. 使用 `git clone --depth 1 --recurse-submodules --shallow-submodules` 获取上游仓库及 DMF 子模块。
4. 移除参考副本的嵌套 Git 元数据，使代码作为普通文件随本项目版本管理。
5. 补齐根目录、`docs/` 和 `docs/references/` README，并更新 `docs/architecture.md` 与 `AGENTS.md` 中的项目状态说明。

## 改动说明

- 新增 `docs/references/NCM-Driver-for-Windows/`：Microsoft NCM 参考代码快照。
- 新增 `docs/references/README.md`：记录来源、快照日期、提交号、许可证边界和更新方式。
- 新增根目录 `README.md` 和 `docs/README.md`：补齐项目与文档目录说明。
- 更新 `docs/architecture.md`：补充项目简介、当前进度、技术栈、目录结构、参考代码模块和依赖边界。
- 更新 `AGENTS.md`：填充项目简介和项目进度占位内容。
- 新增本报告。

## 参考快照信息

- 来源：<https://github.com/microsoft/NCM-Driver-for-Windows>
- 分支：`release_21H2`
- 主仓库提交：`48d93213022dce92d518adc60c91fbbb0beab498`
- DMF 提交：`882548892785584891aac15963de036ebd37f0f4`
- 快照日期：2026-12-01

## 检验结果

- 参考目录包含 572 个普通文件，其中 DMF 子模块包含 536 个文件。
- `docs/references/NCM-Driver-for-Windows/.git` 及 DMF 子模块的嵌套 Git 元数据已移除。
- 主仓库 `git diff --check` 通过。
- 已核对 `docs/architecture.md`、根目录 README、`docs/README.md` 和 `docs/references/README.md` 与实际目录一致。
- 本轮未编译驱动：参考代码仅作为资料纳入，当前项目尚无自己的构建入口。

## 下一步规划

明确目标 Windows 版本、支持的 USB NCM 设备类型和 Host/Function 范围，随后在 `docs/plan/` 记录本项目驱动实现方案和测试策略。
