# OSS 桶地域配置不一致

## 关闭结论

已通过 OSS API 确认 oss-cn-shanghai，修正 GitHub region Secret，运行 46571157078 发布成功；runner 与本机匿名下载、对象 public-read ACL 查询均通过。

## 现象

运行 `46569827947` 的 Host 编译、INF VALID、SHA256 测试签名与打包均成功，首次实际 OSS 上传返回 HTTP 403 AccessDenied：要求使用 `oss-cn-shanghai.aliyuncs.com`。

## 原因

前期文档和脚本未经真实桶验证就固定 cn-hangzhou，现有 Secrets 也沿用该值；现有桶实际位于上海。

## 决策与处理

使用现有桶，不另建桶、不修改桶权限。脚本接受有效 region 配置，移除杭州硬限制；通过现有授权凭证读取桶位置核对，将 GitHub Secret 更新为 cn-shanghai。发布对象仍仅使用项目 releases 前缀和 public-read。后续必须实际匿名下载验证，不把成功打包当作成功发布。
