# 自动化测试

- `text_match_tests.cpp`：BEEONE 名称匹配及属性拼接，通过 CMake/CTest 执行。
- `test_publish_oss.py`：用本地 HTTP 服务验证匿名下载的哈希检查，并验证 manifest 被篡改时在访问云端前失败；不需要云凭证。

发布测试也覆盖 EXE 内容被修改时在任何上传前拒绝。真实安装验收由 [`scripts/test_installer.ps1`](../scripts/test_installer.ps1) 在临时 Windows runner 执行，包含明确同意、安装/重复安装、卸载归属保护、预存资源保留、Driver Store 和证书清理；结果见 [EXE 测试记录](../docs/testing/EXE安装程序端到端验证.md)。

```sh
python3 -m unittest discover -s tests -p 'test_*.py' -v
```

Windows 构建发布及真实硬件测试规范见 [`../docs/testing/README.md`](../docs/testing/README.md)。

`test_windows_targets.py`：实际走完整发布流程的模拟 OSS 测试，验证同 SHA/run 的双目标发布不覆盖彼此 manifest；生成自包含 ZIP 输入验证目标串包、22H2 缺少 INF OS 限制、安装器门槛/目标错配均被拒绝。真实编译产物签名和运行行为由 Windows CI 独立检查。

`test_beeone_binding.py` 使用真实配置描述符约束单 NCM 功能，验证复合设备/其他固件/截断/错误接口被拒绝；核对双目标精确 REV 匹配并拒绝旧样例单项、无 REV、猜 MI 和通用类扩展。
