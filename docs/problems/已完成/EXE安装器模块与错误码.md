# EXE 安装器模块与错误码

## 关闭结论

运行 46575635368 及最终 46576287905 已通过 WinPS 5.1 实际安装、重复安装、错误归属非零退出并保留文件、正常卸载及清理。后者还验证预存资源保留和 OSS 下载 EXE 重测。模块错误不再出现，本问题关闭；错误码与系统状态继续双重检查。

## 现象与证据

运行 46575025727 已生成 EXE，无同意路径正确拒绝。实际安装时 Windows PowerShell 5.1 transcript 报 Get-FileHash 不可用；Inno 日志记录 Driver action Install exit code: 1、ssPostInstall 异常，但外层 EXE 仍返回 0。验收检查状态文件缺失而失败，未发布 OSS。

## 分析

子进程继承 Actions PowerShell 7 的模块环境，可能影响系统 PowerShell 5.1 的自动加载；应显式选取本机模块而非依赖继承环境。Inno 的 ssPostInstall 已在文件安装成功之后，抛异常不等价于可靠的安装进程失败码。

## 决策与处理

重建 Windows PowerShell 模块搜索路径并显式加载系统 Utility/Management/Security/Dism 模块；记录版本及位数。使用 GetCustomSetupExitCode 对驱动动作失败返回非零，状态文件和 Driver Store 检查仍作为独立验收条件。无归属记录时卸载只移除应用文件，不猜测删除驱动或证书。升级继承自有包清单，失败尝试回滚新包及新证书。

卸载动作失败时明确终止卸载进程并返回非零，防止 Inno 吞掉事件异常后删除诊断文件。CI 故意修改归属哈希验证卸载拒绝、Driver Store 和文件保留，再恢复记录完成正常卸载。
