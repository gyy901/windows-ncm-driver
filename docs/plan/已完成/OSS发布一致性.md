# OSS 发布一致性

已于 2026-12-01 通过手动运行 46571157078 和本机匿名下载验收，见 [测试记录](../../testing/编译部署端到端验证.md)。

## 问题描述与背景

同一 Git 提交重跑时，测试签名证书、时间戳会改变，使用提交号作为唯一对象目录会覆盖原包。原发布脚本只验证 latest ZIP，未校验输入 manifest，也未验证版本化 URL 和公开 manifest。并发发布可能交错更新 latest。

## 可选方案

1. 只保留 latest：链接简单，但没有可复查的版本证据。
2. 以提交号保存版本：可以追溯代码，但同一提交重跑覆盖内容。
3. 提交号 + run ID + attempt，工作流串行发布：能区分每次真实构建，保留稳定 latest 入口。

## 最终决策

采用方案 3。上传前校验 manifest 的提交、文件名、字节数、哈希。上传时原子设置对象 public-read，不修改桶权限；匿名验证版本 ZIP 后更新 latest，验证两套 ZIP 和 manifest。manifest 最后发布；这不是 OSS 多对象事务，发布进行中消费者应优先使用版本化 manifest/ZIP，失败按工作流错误处理。使用 concurrency 串行运行并禁用运行中取消。将 OSS SDK 固定为 2.19.1。

## 参考链接

- https://docs.github.com/actions/using-jobs/using-concurrency
- https://help.aliyun.com/zh/oss/developer-reference/manage-object-acls-2

## 验收

真实 workflow_dispatch 结束成功；latest/版本 ZIP、两套 manifest 无凭证读取，内容和 SHA-256 对应同一次构建。
