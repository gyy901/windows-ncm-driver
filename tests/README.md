# 自动化测试

- `text_match_tests.cpp`：BEEONE 名称匹配及属性拼接，通过 CMake/CTest 执行。
- `test_publish_oss.py`：用本地 HTTP 服务验证匿名下载的哈希检查，并验证 manifest 被篡改时在访问云端前失败；不需要云凭证。

```sh
python3 -m unittest discover -s tests -p 'test_*.py' -v
```

Windows 构建发布及真实硬件测试规范见 [`../docs/testing/README.md`](../docs/testing/README.md)。
