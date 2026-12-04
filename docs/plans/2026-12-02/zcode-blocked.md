# ZCode 方案：本次未产出（线路阻塞）

## 结论

ZCode 这次没有拿到方案，不是任务本身失败，而是它的模型线路在请求阶段就返回了 502：

```text
ZCode Start Plan has no endpoint configured (502: you can retry your request)
```

尝试了 3 次，包括：

1. `--mode guarded`：约 178 秒后退出，同上。
2. `--mode yolo` + 完整 brief：约 178 秒后退出，同上。
3. `--mode yolo` + 极短 prompt「只回复 OK」：约 178 秒后退出，同上。

短 prompt 也失败，说明不是 brief 太长、不是仓库太大，也不是任务太复杂；是 ZCode/magpie 的 `self/group/glm-5.3-flash` 在当前配置下没有可用的 Start Plan endpoint。

## 现场

- `zcodectl run --json --mode yolo --cwd /tmp/today_echo_plan_zcode --timeout 1200 "$(cat BRIEF_ZCODE.md)"`
- 返回：`ok=false`, `code=run_failed`, `exit_code=1`
- 日志：`~/.zcode/cli/log/zcode-2026-12-02.jsonl`
- 模型：`self/group/glm-5.3-flash`
- Provider：`magpie`（`http://127.0.0.1:3425`）
- 原始错误：`ProviderBusinessError: ZCode Start Plan has no endpoint configured (502)`

## 为什么没有换模型

按照约定，ZCode 固定用 `self/group/glm-5.3-flash`，模型报错先重试，不擅自换模型。这次连续 3 次同错误，已经不是“偶发失败”，换模型需要主控/用户明确同意。

## 建议

- 先把 ZCode 的 Start Plan endpoint 补上，或确认 `self/group/glm-5.3-flash` 是否支持 ZCode 的 plan 能力；
- 修好后用同一份 `BRIEF_ZCODE.md` 重跑，不需要改任务描述；
- 在修好前，先采用 DSH 与 Claude 的两份方案，不把 ZCode 的空结果当成“没有意见”。

## 本次没有修改

只读运行，工作区在 `/tmp/today_echo_plan_zcode`；除复制 `docs/bug-inventory-2026-12-02.md` 作为只读参考外，没有改动源码。
