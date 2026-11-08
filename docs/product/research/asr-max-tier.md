# 调研：ASR 第四档「吃满性能」——比 qwen3-asr-0.6B int8 更强的离线模型
日期：2026-11-05
调研范围：sherpa-onnx 生态（k2-fsa/sherpa-onnx 及其文档站、GitHub Releases asr-models、csukuangfj / csukuangfj2 在 hf-mirror.com 的模型仓库）
目标机器：Mac mini M5 Pro（15 核 = 5 性能 + 10 能效，24GB 内存），macOS + Android 双端，Dart/Flutter API

## 结论（先看这里）

**推荐第四档用 FireRedASR2-AED int8（`sherpa-onnx-fire-red-asr2-zh_en-int8-2026-02-26`）：它是 sherpa-onnx 生态里已正式导出、可直接下载、Dart API 现成支持的最强中文 ASR，下载 838.6MB（解压约 1.23GB），文档基准机 1 线程 RTF 0.333，24GB 内存毫无压力；qwen3-asr-1.7B 才是同系列的正统升级，但 sherpa-onnx 尚未支持（issue #3535 仍 open），等它落地可再评估替换。**

三条核心判断：
1. **Qwen3-ASR 家族没有现成的升格路径**：官方家族只有 0.6B 和 1.7B 两档（无 4B）；sherpa-onnx 只导出了 0.6B int8 一个变体，无 fp32 官方版、无 1.7B。fp32 只能走社区导出脚本（Wasser1462/Qwen3-ASR-onnx）自行导出，属自担风险路线。
2. **FireRedASR2-AED 是当下最强中文档**：FireRedASR（v1，1.1B 参数）官方基准在普通话四大公开测试集平均 CER 3.18%，显著优于 SenseVoice-L（4.47%）、Paraformer-Large（4.56%）、Whisper-Large-v3（9.86%）；FireRedASR2 是 2026-02 发布的新一代，额外覆盖 20 多种中文方言（含粤语沪语吴语闽南语），且 int8 版比 v1 int8 体积小 40%、快近 6 倍（同机同线程 RTF 0.333 vs 1.945）。
3. **不要指望 CoreML/Metal 提速**：sherpa-onnx 的 provider 虽有 coreml 选项（合法值 cpu/cuda/coreml/openvino/trt/rknn/qnn，Dart 侧 `OfflineModelConfig.provider` 已暴露），但 macOS 上 ASR 用 coreml 有实测**反而更慢**（M2 Max 上 FireRedASR：CoreML RTF 0.470 vs CPU 0.427），还有「设置了 coreml 但静默回退 CPU」的 open issue。Apple Silicon 上的提速手段就是 CPU 多线程（numThreads）。

要避开的坑：
- **FireRedASR v1 AED-L int8 不要选**：同为 int8，比 v2 慢约 6 倍、大 40%，纯上一代。
- **Whisper large-v3 不要当中文档**：中文 CER 平均 9.86%，比 FireRedASR 差 3 倍，WenetSpeech 会议集差近 4 倍（18.87%），且 1.78GB 体积不占优。
- **SenseVoice fp32 不是升格**：937.6MB 的 fp32 与 239MB int8 是同一个 small 模型，精度差有限（未查到公开对比数字），速度更慢内存更大；SenseVoice-L（1.6B）sherpa-onnx 根本没导出。

## 候选模型对比表

速度列 RTF = 处理时长 / 音频时长，越小越快；「文档基准机」指 sherpa 文档解码日志所用机器（csukuangfj 的 Linux 服务器，非 Apple Silicon）。内存为估算值（模型文件体积 × 1.3~1.8，ORT 加载后），未实测。

| 模型 | 下载/解压体积 | 内存（估） | 速度（RTF） | 中文准确率（CER） | Dart API 字段 | 状态 | 来源 |
|---|---|---|---|---|---|---|---|
| **FireRedASR2-AED int8**（2026-02-26）★推荐 | tar.bz2 838.6MB / 解压 1.23GB | 约 1.6~2.2GB | 文档基准机 1 线程 **0.333**；M2 Max 2 线程 0.427（版本待确认） | v1 同系列 AED 1.1B：四大集平均 3.18%（aishell1 0.55）；v2 支持 20+ 方言 | `fireRedAsr(encoder, decoder)` | 官方导出，Dart/Flutter 已支持 | HF `csukuangfj2/sherpa-onnx-fire-red-asr2-zh_en-int8-2026-02-26`；文档 `onnx/FireRedAsr/v2-aed.rst` |
| Qwen3-ASR-0.6B int8（现高档，基线） | tar.bz2 878.7MB / 解压 982.6MB | 约 1.3~1.8GB | 文档基准机 2 线程 0.146~0.168 | 无公开 CER 表；支持 30 语 + 20 方言 + 歌词说唱 | `qwen3Asr(convFrontend, encoder, decoder, tokenizer, ...)` | 官方导出（唯一变体） | HF `csukuangfj2/sherpa-onnx-qwen3-asr-0.6B-int8-2026-03-25` |
| Qwen3-ASR-1.7B | sherpa-onnx **无导出** | — | — | 官方仓库存在（Qwen/Qwen3-ASR-1.7B，164 万下载） | 无 | **未支持**，feature request #3535 open | GitHub issue #3535；HF Qwen/Qwen3-ASR-1.7B |
| Qwen3-ASR-0.6B fp32（自行导出） | 约 3.9GB（估，int8 的 4 倍） | 约 4GB+ | 无实测，预期慢 2~3 倍 | 与 int8 差异未知 | `qwen3Asr` | 社区导出脚本 Wasser1462/Qwen3-ASR-onnx；PR #3480 已修 fp32 初始化 | GitHub PR #3480 |
| FireRedASR v1 AED-L int8（2025-02-16） | tar.bz2 1469.5MB / 解压 1.74GB | 约 2.3~3GB | 文档基准机 1 线程 **1.945**（慢于实时） | AED 1.1B：四大集平均 3.18% | `fireRedAsr` | 官方导出，已被 v2 取代 | HF `csukuangfj/sherpa-onnx-fire-red-asr-large-zh_en-2025-02-16` |
| FireRedASR v1 AED-L fp16 | tar.bz2 2073MB / 解压 2.34GB | 约 3GB | 无实测 | 同上 | `fireRedAsr` | 官方导出，fp16 decoder 曾缺外部权重（#2917） | HF `csukuangfj/...-fp16-2025-02-16` |
| FireRedASR2-CTC int8（2026-02-25） | tar.bz2 520.5MB | 约 0.7~1GB | 未查到（CTC 通常更快） | 未查到公开 CER | `fireRedAsrCtc(model)` | 官方导出，Dart 已支持 | HF `csukuangfj2/sherpa-onnx-fire-red-asr2-ctc-zh_en-int8-2026-02-25` |
| SenseVoice small fp32 | 解压 937.6MB（int8 为 239.2MB） | 约 1.1~1.4GB | 未查到；CTC 前向 fp32 通常慢 2~4 倍 | small 无可比数字；SenseVoice-L 四大集平均 4.47% | `senseVoice(model, language, useItn)` | 官方导出 | HF `csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17` |
| Whisper large-v3 int8 | 解压 1.78GB（fp32 约 6.17GB） | 约 2.4~3GB | 未查到（自回归解码器偏慢） | 四大集平均 **9.86%**（ws_meeting 18.87%），中文明显弱 | `whisper(encoder, decoder, language, ...)` | 官方导出 | HF `csukuangfj/sherpa-onnx-whisper-large-v3`；FireRedTeam 基准表 |
| Whisper large-v3-turbo int8 | 解压 1.04GB | 约 1.4~1.9GB | 未查到 | 未查到中文 CER（turbo 为 4 层解码器蒸馏版） | `whisper` | 官方导出 | HF `csukuangfj/sherpa-onnx-whisper-turbo` |
| Paraformer-large zh（2025-10-07） | fp32 865MB（int8 版存在，体积未查） | 约 1.1~1.5GB | 未查到 | Paraformer-Large 四大集平均 4.56% | `paraformer(model)` | 官方导出 | HF `csukuangfj/sherpa-onnx-paraformer-zh-2025-10-07` |
| Dolphin base CTC | fp32 316.7MB | 约 0.5GB | 未查到 | 未查到 | `dolphin(model)` | 官方导出（多语 CTC，40 语） | HF `csukuangfj/sherpa-onnx-dolphin-base-ctc-multi-lang-2025-04-02` |
| Omnilingual ASR 1B CTC int8（Meta，1600 语） | 解压 1031.6MB（300M int8 为 348MB） | 约 1.4~1.9GB | 未查到 | 未查到（卖点是语言广度不是中文深度） | `omnilingual(model)` | 官方导出，Dart 文档齐 | HF `csukuangfj2/sherpa-onnx-omnilingual-asr-1600-languages-1B-ctc-int8-2025-11-12` |
| FunASR-Nano（LLM 式，2025-12-17） | 未查 | 未查 | 未查 | 未查 | `funasrNano(encoderAdaptor, llm, embedding, tokenizer, ...)` | 官方导出（int8 有） | HF `csukuangfj/sherpa-onnx-sense-voice-funasr-nano(-int8)-2025-12-17` |
| Moonshine base zh 量化版（2026-02-27） | 141.3MB | 约 0.2GB | 未查到 | 未查到 | `moonshine(...)` | 官方导出（社区微调源） | HF `csukuangfj2/sherpa-onnx-moonshine-base-zh-quantized-2026-02-27` |
| x-asr zipformer transducer zh-en 标点版（2026-06-03） | fp32 620.8MB（int8 有） | 约 0.8~1.2GB | transducer 通常快 | 未查到 | `transducer` | 官方导出，太新无评测 | HF `csukuangfj2/sherpa-onnx-x-asr-zipformer-transducer-zh-en-punct-2026-06-03` |

排除项（查过、不符合）：kitten（仅英语）、NVIDIA parakeet / nemotron / canary（英语或欧洲语）、Voxtral（sherpa-onnx 无导出，只有社区 ONNX/GGUF/MLX）、wenetspeech-u2pp-conformer-ctc（355MB，老架构无优势证据）。

## 逐候选详细证据

以下所有链接查询日期均为 2026-11-05。体积数字来自 hf-mirror API 的仓库文件树（`/api/models/<repo>/tree/main`），RTF 来自 sherpa 文档站源文件（raw.githubusercontent.com，k2-fsa/sherpa master 分支）。

### 基线：Qwen3-ASR-0.6B int8（现有第三档）

- 文件构成：conv_frontend.onnx 44.1MB + encoder.int8.onnx 182.5MB + decoder.int8.onnx 755.9MB ≈ **982.6MB**；GitHub release 压缩包 878.7MB。
  来源：https://hf-mirror.com/csukuangfj2/sherpa-onnx-qwen3-asr-0.6B-int8-2026-03-25 ；https://github.com/k2-fsa/sherpa-onnx/releases/tag/asr-models（资产 `sherpa-onnx-qwen3-asr-0.6B-int8-2026-03-25.tar.bz2`）
- 速度：文档基准机（Linux 服务器）2 线程，fast1.wav（11.38s 中文极快语速）RTF **0.168**；raokouling.wav（20.76s 绕口令）RTF **0.146**。
  来源：https://github.com/k2-fsa/sherpa/blob/master/docs/source/onnx/qwen3-asr/code/fast1.txt 、code/raokouling.txt
- 语言：30 种语言 + 20 余种中文方言 + 歌词/说唱识别。
  来源：https://k2-fsa.github.io/sherpa/onnx/qwen3-asr/index.html
- Dart API：`OfflineQwen3AsrModelConfig{convFrontend, encoder, decoder, tokenizer, maxTotalLen=512, maxNewTokens=128, temperature, topP, seed, hotwords}`，已进 `OfflineModelConfig.qwen3Asr`。
  来源：https://github.com/k2-fsa/sherpa-onnx/blob/master/flutter/sherpa_onnx/lib/src/offline_recognizer_config.dart
- 已知坑：默认 `maxTotalLen=512` 下 30 秒片段会把生成预算吃光（#4034，PR #4035 拟提到 1024）；静音音频上 hotwords/language 参数曾触发幻觉文本（#3509，PR #3907 已修）；VAD 切段的模拟流式用法官方有示例（real-time.rst）。

### Qwen3-ASR 家族更大版本（调研问题 1）

- **无 4B**：HF 全站搜索 qwen3-asr 前 100 条，官方家族只有 `Qwen/Qwen3-ASR-0.6B`（79 万下载）与 `Qwen/Qwen3-ASR-1.7B`（163 万下载）两档，无更大版本。其余均为社区微调/GGUF/MLX/CoreML 衍生。
  来源：https://hf-mirror.com/api/models?search=qwen3-asr
- **1.7B 未被 sherpa-onnx 支持**：GitHub release asr-models 全部 499 个资产里 qwen3 仅 0.6B int8 一件；csukuangfj2 的 101 个仓库里也仅此一件；feature request #3535（1.7B int8 支持）截至查询日仍 open。
  来源：https://github.com/k2-fsa/sherpa-onnx/issues/3535
- **fp32 无官方导出，社区导出可行但自担风险**：导出脚本在 Wasser1462/Qwen3-ASR-onnx（sherpa 文档 index.rst 明确引用）；sherpa-onnx PR #3480「Fix initializing fp32 Qwen3-ASR models」已合并，说明 fp32 导出物能在 sherpa-onnx 里加载，但没有官方发布的 fp32 权重、无速度/精度数据。
  来源：https://github.com/k2-fsa/sherpa-onnx/pull/3480 ；https://github.com/k2-fsa/sherpa/blob/master/docs/source/onnx/qwen3-asr/index.rst

### FireRedASR2-AED int8（2026-02-26）——推荐

- 文件构成：encoder.int8.onnx 817.3MB + decoder.int8.onnx 417.3MB + tokens.txt ≈ **1234.7MB**（fp32 版仓库为 encoder.weights 3103MB + decoder 1584MB ≈ 4.69GB）。
  来源：https://hf-mirror.com/csukuangfj2/sherpa-onnx-fire-red-asr2-zh_en-int8-2026-02-26 、https://hf-mirror.com/csukuangfj2/sherpa-onnx-fire-red-asr2-zh_en-2026-02-26
- 速度：文档基准机 **1 线程**解码 10.053s 测试 wav，耗时 3.343s，**RTF 0.333**；识别器初始化 1.276s。同一台机器、同样 1 线程下，v1 AED-L int8 同一 wav RTF 1.945——**v2 比 v1 快约 5.8 倍**。
  来源：https://github.com/k2-fsa/sherpa/blob/master/docs/source/onnx/FireRedAsr/code/2026-02-26-aed.txt 、code/2025-02-16.txt
- Apple Silicon 实测（间接）：issue #2910 在 macOS 26.0.1 / M2 Max、2 线程下测 FireRedASR int8：CPU RTF **0.427**，CoreML RTF 0.470（CoreML 更慢）。注意该 issue 未写明是 v1 还是 v2，引用时需注明。
  来源：https://github.com/k2-fsa/sherpa-onnx/issues/2910
- 中文准确率（间接，v1 同系列官方基准）：FireRedASR-AED（1.1B）在 aishell1 CER 0.55%、aishell2 2.52%、WenetSpeech-net 4.88%、WenetSpeech-meeting 4.76%，平均 3.18%；同期对比 SenseVoice-L（1.6B）4.47%、Paraformer-Large 4.56%、Whisper-Large-v3 9.86%、FireRedASR-LLM（8.3B）3.05%。方言集 KeSpeech 上 AED 4.48%（此前 SOTA 6.70%）。
  来源：https://github.com/FireRedTeam/FireRedASR（README 评测表）
- v2 相对 v1 的增量：源自 ModelScope FireRedTeam/FireRedASR2-AED；支持中英 + 20 余种方言/口音（粤语香港/广东、四川、上海、吴语、闽南、安徽、福建、甘肃、贵州、河北、河南、湖北、湖南、江西、辽宁、宁夏、陕西、山西、山东、天津、云南）；官方同期还发了 FireRedASR2-LLM 与 FireRedVAD/LID/Punc。**v2 自身的公开 CER 表本轮未取到**（在 ModelScope/GitHub FireRedASR2S 仓库，未逐页核实）。
  来源：https://github.com/k2-fsa/sherpa/blob/master/docs/source/onnx/FireRedAsr/v2-aed.rst ；https://github.com/FireRedTeam/FireRedASR
- Dart API：与 v1 共用 `OfflineFireRedAsrModelConfig{encoder, decoder}`（`OfflineModelConfig.fireRedAsr`），Dart/Flutter 在官方支持语言列表里；文档示例命令用 `--fire-red-asr-encoder/--fire-red-asr-decoder`。
  来源：offline_recognizer_config.dart（同上）；https://k2-fsa.github.io/sherpa/onnx/FireRedAsr/index.html
- 工程细节：FireRedASR 解码已启用 ORT I/O binding（PR #3010/#3011，提速优化）；v1 有「含空白音频时后半段丢失」的 issue（#2790，open）。

### FireRedASR2-CTC int8（2026-02-25）

- tar.bz2 520.5MB（GitHub release）；HF fp32 仓库 model.weights 2937.8MB。Dart 字段 `fireRedAsrCtc(model)`。CTC 架构通常比 AED 快、体积小，但**公开准确率证据未查到**， FireRedASR 官方基准表只覆盖 AED/LLM 两个变体。可作「低配高性能档」备选，不作首选。
  来源：https://hf-mirror.com/csukuangfj2/sherpa-onnx-fire-red-asr2-ctc-zh_en-int8-2026-02-25 ；https://github.com/k2-fsa/sherpa/blob/master/docs/source/onnx/FireRedAsr/v2-ctc.rst

### SenseVoice（调研问题 3）

- sherpa-onnx 只导出了 **small**：2024-07-17 仓库里 int8 239.2MB + fp32 937.6MB 同仓；2025-09-09 刷新版拆成两仓（int8 237.1MB / fp32 929.2MB）。**fp32 存在，但与 int8 是同一个模型**，收益上限是量化精度损失（未查到公开 CER 对比数字），代价是体积 ×4、速度更慢、内存更大。
  来源：https://hf-mirror.com/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17 、https://hf-mirror.com/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2025-09-09
- **SenseVoice-L（1.6B）无 sherpa-onnx 导出**：csukuangfj / csukuangfj2 全部仓库清单里只有 small 系（含 funasr-nano 衍生）；「升格 SenseVoice」这条路在 sherpa-onnx 生态走不通。作为参照，SenseVoice-L 官方体系在 FireRedASR 基准表里四大集平均 CER 4.47%，仍逊于 FireRedASR-AED 的 3.18%。
  来源：https://hf-mirror.com/api/models?author=csukuangfj 、https://github.com/FireRedTeam/FireRedASR

### Whisper large-v3 / large-v3-turbo（调研问题 4）

- large-v3：int8 = encoder 766.7MB + decoder 1008.3MB ≈ 1.78GB；fp32 ≈ 6.17GB。turbo：int8 = encoder 674.7MB + decoder 361.1MB ≈ 1.04GB。
  来源：https://hf-mirror.com/csukuangfj/sherpa-onnx-whisper-large-v3 、https://hf-mirror.com/csukuangfj/sherpa-onnx-whisper-turbo
- 中文准确率：Whisper-Large-v3 在 FireRedASR 官方基准里四大集平均 CER **9.86%**（aishell1 5.14%，WenetSpeech-meeting 18.87%），是表中表现最差的大模型之一。
  来源：https://github.com/FireRedTeam/FireRedASR
- Dart 字段 `whisper(encoder, decoder, language, task, tailPaddings, ...)` 已支持。速度：本轮未取到 sherpa 文档里 large-v3 的 RTF 日志（文档页以 CUDA 环境为主）；自回归解码器在 CPU 上通常偏慢。结论：中文场景无竞争力，不推荐。

### Paraformer-large、dolphin 与 2025-2026 新模型（调研问题 5）

- **Paraformer-large zh（2025-10-07 新导出）**：fp32 864.9MB，int8 版存在（体积未查）。Paraformer-Large 官方体系四大集平均 CER 4.56%（FireRedTeam 表）。适合做「大而稳的中档备胎」，不是天花板。
  来源：https://hf-mirror.com/csukuangfj/sherpa-onnx-paraformer-zh-2025-10-07
- **dolphin base/small CTC**：fp32 316.7MB（base），多语 CTC。中文 CER 未查到；定位偏「小而多语」，不构成第四档。
  来源：https://hf-mirror.com/csukuangfj/sherpa-onnx-dolphin-base-ctc-multi-lang-2025-04-02
- **omnilingual ASR（Meta，1600+ 语言）**：300M int8 348MB、1B int8 1031.6MB，2026-02-05 有 v2。卖点是语言广度；中文深度未查到评测。Dart 文档齐全（docs/source/onnx/omnilingual-asr/dart.rst）。
  来源：https://hf-mirror.com/csukuangfj2/sherpa-onnx-omnilingual-asr-1600-languages-1B-ctc-int8-2025-11-12
- **FunASR-Nano（LLM 式 ASR，2025-12-17）**：有 fp32/int8 导出，Dart 有 `funasrNano` 字段（encoderAdaptor/llm/embedding/tokenizer，生成式解码，参数形态与 qwen3-asr 类似）。太新，无公开中文评测；可作为后续观察项。
  来源：https://hf-mirror.com/csukuangfj/sherpa-onnx-sense-voice-funasr-nano-int8-2025-12-17
- **kitten / parakeet / nemotron / canary / moonshine**：kitten 全系仅英语（nano/mini/micro-en）；parakeet-tdt、nemotron-speech 仅英语；canary 为 en-es-de-fr；moonshine 有 base-zh 量化版（141MB，2026-02-27）但无评测证据。均排除。
- **Voxtral（Mistral）**：sherpa-onnx **无导出**（HF 上只有 onnx-community、GGUF、MLX 社区版），排除。
  来源：https://hf-mirror.com/api/models?search=voxtral
- **x-asr zipformer transducer zh-en（2026-06-03）**：fp32 620.8MB，带标点版，int8 有。transducer 速度快，但发布极新、无公开评测，观察项。
  来源：https://hf-mirror.com/csukuangfj2/sherpa-onnx-x-asr-zipformer-transducer-zh-en-punct-2026-06-03

### CoreML/Metal 加速与 int8 vs fp32（调研问题 7）

- provider 合法值：`cpu, cuda, coreml, openvino, trt, rknn, qnn`（C++ `ProviderConfig::Register` 注册的说明原文）。Dart 侧 `OfflineModelConfig.provider`（默认 `'cpu'`）已完整暴露，Flutter 可设。
  来源：https://github.com/k2-fsa/sherpa-onnx/blob/master/sherpa-onnx/csrc/provider-config.cc ；flutter/sherpa_onnx/lib/src/offline_recognizer_config.dart
- macOS 实测证据（负面为主）：
  - #2910（open）：M2 Max / macOS 26.0.1，FireRedASR int8 2 线程，**CoreML RTF 0.470 > CPU RTF 0.427**，提问者即为此困惑。
  - #2409（open）：M1 Pro 上 `--provider=coreml` 设置后实际仍只用 CPU（期望落空）。
  - #902（open）：paraformer 模型无法使用 coreml provider；#3099（open）：funasr-nano 加 coreml 报错；#1448/#1603：标点、关键词 spotting 的 CoreML 问题。
  - sherpa-onnx 仓库内无任何 CoreML 专用适配代码（全库文件名搜索无 coreml 命中）；CoreML 支持源自 2021 年的 PR #151（macOS），覆盖面与维护度有限。
  - **无 Metal/MPS EP**。
- 结论：macOS 上 ASR 提速的现实手段是 **CPU + 更多线程**（numThreads）。M5 Pro 15 核建议实测 4/6/8 线程的 RTF 曲线再定默认值；文档示例多用 1~3 线程。
- int8 vs fp32 在 Apple Silicon 上的速度差异：**未查到公开对比实测**。仅有的一般性事实：fp32 体积约为 int8 的 4 倍（见上表各仓库双版本体积），ORT CPU EP 上 fp32 卷积/矩阵乘通常慢于 int8（无量化加速时差距缩小）。标注为不确定，需要的话可在本机用同一模型双版本实测。

## 风险与不确定处

1. **FireRedASR2 自身的 CER 数字未取到**：上表引用的 3.18% 是 v1 AED（1.1B）的官方成绩；v2 官方宣传「更强 + 20 方言」，但本轮未核实其公开评测表（在 ModelScope / FireRedASR2S 仓库）。落地前建议用项目自己的验收集（真实全天录音抽检）对比 qwen3-asr 高档与 FireRedASR2 第四档。
2. **Apple Silicon 上的速度是推断不是实测**：RTF 0.333 来自文档基准机（Linux 服务器，1 线程）；#2910 的 M2 Max 0.427 版本不明。M5 Pro 上必须实测（不同线程数），预计 4~8 线程可明显低于 0.3，但无保证。
3. **内存占用全部是估算**：按文件体积 × 1.3~1.8 推得，未实测。today_echo 还要同时跑 VAD、降噪、说话人分离和 drift 数据库，24GB 应该够，但建议实测第四档开启后的常驻内存。
4. **语言覆盖收窄**：FireRedASR2 仅中英（方言含粤语）。中档 sense-voice 覆盖 ja/ko/yue，高档 qwen3 覆盖 30 语。第四档定位应明确为「中文极致档」，UI 文案要说明。
5. **AED 解码器对异常输入的行为**：v1 有空白音频丢后半段的 open issue（#2790）；qwen3 也有静音幻觉史（#3509→PR #3907 修）。today_echo 有 VAD 切段兜底，但验收用例里应加「空白段/极短段不幻觉、不丢段」。
6. **生成预算参数**：qwen3 的 maxTotalLen=512 在 30 秒段会紧张（#4034/#4035）；FireRedASR 有 token 上限相关 PR（#2459）。第四档接入时，VAD 段长上限要与解码预算联动调整。
7. **qwen3-asr-1.7B 随时可能落地**（#3535 open 中）：一旦 sherpa-onnx 发布 1.7B int8（估约 2.5~3GB），可能反超 FireRedASR2，届时第四档可再评估。建议把「关注 #3535」写进 BACKLOG。
8. **未查到**：FireRedASR2-CTC 与 omnilingual/FunASR-nano/x-asr 的中文 CER；SenseVoice small int8 vs fp32 的精度差；whisper large-v3/turbo 在 sherpa-onnx 的官方 RTF；fp32 模型在 Apple Silicon 的实测速度。

## 建议新增的环节（交产品经理决定）

| 环节 | 为什么需要 | 依据 |
|---|---|---|
| 第四档 UI 定位文案「中文极致档（仅中英）」 | 语言覆盖比 qwen3 档窄，用户需知情 | FireRedASR2 官方语言列表 |
| 空白段/极短段验收用例 | AED 类模型在异常输入上有幻觉/丢段前科 | issues #2790、#3509 |
| 下载页体积与磁盘占用提示（838.6MB 压缩包） | 与现有三档同量级但仍需明示 | GitHub release 资产 |
| 接入后跑一次 M5 Pro 线程数-RTF 实测再定默认 numThreads | 文档 RTF 非 Apple Silicon | 本文档风险 2 |

## 查询方法备注

- 工具：hf-mirror HF API（`/api/models?author=...`、`/api/models/<repo>/tree/main`）、GitHub API（release 资产分页、issues 搜索与正文、git trees）、raw.githubusercontent.com 拉文档源码与 Dart 绑定源码。未使用浏览器（ego-browser 未用上，公开 API 已足够；无需总指挥补查页面）。
- 所有链接查询日期：2026-11-05。
