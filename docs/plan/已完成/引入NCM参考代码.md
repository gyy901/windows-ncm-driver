# 引入 Microsoft NCM-Driver-for-Windows 参考代码

## 需求拆解

1. 从 Microsoft 的 GitHub 仓库浅克隆 `NCM-Driver-for-Windows`。
2. 将参考代码放入 `docs/references/NCM-Driver-for-Windows/`，作为本项目的离线参考资料。
3. 更新 `docs/architecture.md`，说明参考代码的位置、边界和用途。
4. 补齐根目录、`docs/`、`docs/references/` 的 README，保证目录可自解释。
5. 记录本次同步的来源、快照提交、校验结果和后续维护方式。

## 方案分析

### 方案 A：直接浅克隆并保留嵌套 `.git`

- 优点：保留上游 Git 元数据，后续可直接拉取更新。
- 缺点：主仓库会将参考目录识别为嵌套仓库，容易形成不可独立复现的 gitlink，参考文件也不会按普通文件纳入主仓库。

### 方案 B：浅克隆后移除嵌套 `.git`，将快照作为普通参考代码纳入主仓库

- 优点：参考代码随本项目版本管理，离线可用，主仓库状态清晰。
- 缺点：更新时需要重新获取上游快照，并在 README 中更新来源提交。

## 最终决策

采用方案 B。使用 `git clone --depth 1 --recurse-submodules --shallow-submodules` 获取上游及其 DMF 子模块的浅层快照，移除仅属于参考副本的 `.git` 元数据，再把代码作为普通文件放入 `docs/references/NCM-Driver-for-Windows/`。参考代码不参与本项目构建，也不改变本项目的实现依赖。

上游仓库的 `dmf` 子模块是参考代码的重要组成部分，因此一并获取；README 会分别记录主仓库和 DMF 的快照提交，避免把“未初始化子模块”的不完整目录误认为完整参考实现。

## 参考链接

- 上游仓库：<https://github.com/microsoft/NCM-Driver-for-Windows>
- GitHub 浅克隆文档：<https://git-scm.com/docs/git-clone>

## 验收标准

- `docs/references/NCM-Driver-for-Windows/` 存在上游代码文件。
- 参考目录不包含嵌套 `.git` 元数据。
- `docs/architecture.md` 与各级 README 描述和实际目录一致。
- Git 工作区状态、文件数量及上游提交信息可核验。
