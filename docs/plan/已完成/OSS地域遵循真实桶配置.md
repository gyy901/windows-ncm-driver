# OSS 地域遵循真实桶配置

已于 2026-12-01 读取桶位置核对、修正 region Secret 并通过运行 46571157078 上传及匿名公开下载；对象 ACL 确认为 public-read。

## 问题与背景

旧方案固定杭州，实际桶由 OSS 返回上海 endpoint，导致真实上传 403。用户授权的是向现有 OSS 发布并公开下载，没有要求迁桶或新建杭州桶。

## 可选方案

1. 新建杭州桶：新增资源和维护成本，不必要。
2. 使用现有上海桶，region 配置化：符合现有资源和最小变更范围。

## 最终决策

采用方案 2。只读取桶位置并修正 ALIBABA_CLOUD_OSS_REGION Secret 为 cn-shanghai；AccessKey 不改动。移除脚本 cn-hangzhou 硬限制，对 region 做格式验证。文档和公开下载地址以真实桶地域为准。

## 参考与验收

- OSS 请求 6B0E41558988403334A9E6FE 返回 Endpoint=oss-cn-shanghai.aliyuncs.com。
- https://help.aliyun.com/zh/oss/user-guide/regions-and-endpoints
- 验收真实 Actions 上传、对象公开读和匿名 HTTPS 完整下载。
