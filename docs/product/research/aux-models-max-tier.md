# 辅助模型「第四档·吃满性能」调研

调研日期：2026-11-05。调研员：product-loop 调研员。
对象：VAD、降噪、说话人分割、说话人嵌入、实时字幕（流式 ASR）五个辅助组件 + 运行时参数（线程/并行）。
目标机：Mac mini M5 Pro（15 核 = 5 性能 + 10 能效，24GB 内存）。
当前依赖：`sherpa_onnx 1.13.8`（pub.dev，2026-09-11 发布）；最新版为 2.0.1（2026-10-26）。
检索方式：HF API（huggingface.co）、GitHub API（releases / issues / commits）、sherpa-onnx 官方文档源码（k2-fsa/sherpa 仓库 RST）、ModelScope API、ego-browser（补充搜索 + 读需登录态页面）。hf-mirror.com API 本次 308 重定向不可用，改用 HF 官方直连（本机可直连）。

---

## 一、结论先行（每组件的第四档建议）

| 组件 | 现状（三档共用） | 第四档建议 | 预期收益 | 代价 |
|---|---|---|---|---|
| VAD | silero_vad_v5（2.3MB） | **换 silero v6**（2.33MB，与 v5 接口兼容、sherpa-onnx 零代码改动）；备选 ten-vad | 噪声误触发率大幅下降（silero 官方基准：ESC-50 全段准确率 v6 0.87 vs v5 0.61） | 几乎为零；需自行放模型文件（sherpa-onnx 未官方收录 v6 下载） |
| 降噪 | gtcrn_simple（0.5MB） | **换 dpdfnet8（16kHz，14.6MB）**；这同时解锁 BACKLOG 里的「实时降噪」（在线流式降噪） | sherpa-onnx 生态里比 gtcrn 更新的唯一更强家族；支持流式 + 48kHz + 衰减限幅 | 体积 ×27（仍很小）；效果无 gtcrn 直接对比数据（见风险） |
| 说话人分割 | pyannote segmentation-3.0 fp32（6MB） | **维持现状**（该组件已是 sherpa-onnx 生态中文场景的合理最高档） | — | 唯一更大档 reverb-diarization-v2 是英文数据训练、非商业许可、99MB(int8)/393MB(fp32)，且对 v1 提升微弱 |
| 说话人嵌入 | 低/中 campplus 28MB，高档 eres2netv2 71MB | **换 3dspeaker_speech_eres2net_sv_zh-cn_16k-common（220.6MB）** | CN-Celeb EER 2.79% vs eres2netv2 3.81%（同为 200k 说话人系列，ModelScope 官方数字） | 体积 ×3；速度变慢（分离在录制后跑，不卡实时路径） |
| 实时字幕 | streaming-zipformer-bilingual-zh-en-2023-02-20 int8（encoder 182MB） | **双语流式无更高档，维持 int8 现状**；若接受「纯中文」可换 streaming-zipformer-zh-xlarge-int8-2025-06-30（encoder 726MB） | xlarge 中文 CER 显著更好（aishell-1 1.31 vs 双语模型 3.04） | **丢英文混说能力**（char+BPE 2000 词表、纯中文数据训练）；下载 598MB |
| 线程/并行 | 全组件 2 线程 | **大模型（转写/分离/嵌入）升到 4–6 线程；VAD/降噪维持 1 线程**；转写与分离改并行（不同 Isolate） | M2 实测 CPU provider 2→10 线程 RTF 0.470→0.372；并行化流水线直接压总时长 | VAD 加线程会因 onnxruntime 自旋空转反而更耗 CPU（有 issue 实证） |

一句话：**五个组件里真正有「更高档」的是降噪（dpdfnet8）和说话人嵌入（eres2net 220MB）+ VAD（silero v6）；分割与双语实时字幕已是生态最高档**。第四档的主要收益来自模型升级 + 线程 + 流水线并行三件事叠加。

---

## 二、逐组件对比表与证据

### 2.1 VAD（人声检测）

sherpa-onnx 支持的 VAD 家族全集（文档 `docs/source/onnx/vad/`，查询日 2026-11-05）：silero v3（旧）、v4、v5、ten-vad。**silero v6 未写入官方文档但接口兼容 v5、社区已实测可用**（见下）。

| 模型 | 体积 | sherpa-onnx Dart API（1.13.8） | 关键指标（Multi-Domain 17h 测试集 ROC-AUC / 噪声集全段准确率） |
|---|---|---|---|
| silero v4 | 1.72MB | 支持（`sileroVad.model`） | 0.91 / ESC-50 0.51 |
| silero v5（现用） | 2.22MB | 支持（现用） | 0.96 / ESC-50 0.61 |
| **silero v6** | 2.33MB | **可用**（接口同 v5，模型文件自 snakers4/silero-vad `src/silero_vad/data/silero_vad.onnx`） | **0.97 / ESC-50 0.87、私有噪声 0.71** |
| ten-vad | 324KB（int8 126KB） | 支持（`VadModelConfig.tenVad`，windowSize 256） | 0.93 / ESC-50 0.42 |

ROC-AUC 与噪声准确率数据全部来自 silero-vad 官方 wiki《Quality-Metrics》（厂商自家基准，对 silero 有利，但它同时给出了 TenVad/FireRed 的数字，且测试集公开）：
- https://github.com/snakers4/silero-vad/wiki/Quality-Metrics （查询日 2026-11-05）

对「今日回响」的意义：全天监听中 VAD 的**误唤醒率**直接决定无效录音段数量（噪音触发 → 白录 → 白跑降噪转写）；**截断/漏检**决定丢字。v6 在两项噪声集上的提升（0.61→0.87、0.44→0.71）正对这个痛点。

版本差异与社区反馈（重要，互相矛盾要并列）：
- silero 官方版本史：v4 2022-10、v5 2024-06、v6 2025-08、v6.2 2025-12（ifless ONNX）。https://github.com/snakers4/silero-vad/wiki/Version-history-and-Available-Models
- sherpa-onnx issue #2965（2025-12~2026-01，中文讨论）：多名用户称**实际使用 v5 不如 v4**（「v5 会出现大量的漏字」）；维护者 csukuangfj 回复「如果你有选择困难症，请用 v4」；同时确认「v5 和 v6 接口上是兼容的」。https://github.com/k2-fsa/sherpa-onnx/issues/2965
- issue #3528（2026-04-20）：csukuangfj 明确「v5 and v6 are compatible. No need to change any code」，提问者实测 v6 正常。https://github.com/k2-fsa/sherpa-onnx/issues/3528
- ten-vad：TEN 官方自述精度优于 silero、转换更快、体积更小（M1 RTF 0.016），但 sherpa-onnx 的实现以 TEN-framework/ten-vad#36 为参考、**把 pitch 特征置 0，官方自己注明「may degrade the performance」**；且许可证为 Apache-2.0 + 附加条款（不得用于与声网竞争的场景）。https://k2-fsa.github.io/sherpa/onnx/vad/ten-vad.html ；https://github.com/TEN-framework/ten-vad

**结论**：第四档换 silero v6（收益最确定的「更强 VAD」），同时把 v4 留作回退开关（社区反馈 v4 稳）。ten-vad 因 sherpa 实现降级 + 许可证附加条款，不推荐。注意：sherpa-onnx 官方下载表只挂了 v4/v5 的地址，v6 需从 silero 官方仓库取 ONNX（`silero_vad.onnx` 2.33MB），放进现有 `vad/` 目录即可，Dart 侧只改 model 路径。

### 2.2 降噪

sherpa-onnx 支持的降噪模型全集（`speech-enhancement-models` release，2025-03-10 建、2026 年持续补 DPDFNet）：**gtcrn_simple 一个 + DPDFNet 家族 8 个**。没有 DeepFilterNet 原版（DPDFNet 就是 DeepFilterNet2 的增强版）。

| 模型 | 体积 | 参数量 / MACs | sherpa-onnx 支持 | 定位 |
|---|---|---|---|---|
| gtcrn_simple（现用） | 0.54MB | 0.05M / 0.03G | 离线 + 在线 | 极轻量，VCTK-DEMAND PESQ 2.87 |
| dpdfnet_baseline | 8.79MB | 2.31M / 0.36G | 离线 + 在线 | 最快 |
| dpdfnet2 | 10.25MB | 2.49M / 1.35G | 离线 + 在线 | 实时/嵌入式 |
| dpdfnet4 | 11.71MB | 2.84M / 2.36G | 离线 + 在线 | 均衡 |
| **dpdfnet8（16kHz）** | **14.62MB** | **3.54M / 4.37G** | 离线 + 在线 | **最佳降噪质量** |
| dpdfnet8_48khz_hr | 14.9MB | 3.63M / 7.17G | 离线 + 在线 | 48kHz 高分辨率 |

来源：sherpa-onnx 文档 `docs/source/onnx/speech-enhancement/dpdfnet.rst`（https://k2-fsa.github.io/sherpa/onnx/speech-enhancement/dpdfnet.html）+ release 资产实测体积（https://github.com/k2-fsa/sherpa-onnx/releases/tag/speech-enhancement-models）。

效果证据：
- DPDFNet 论文（arXiv 2512.16420，Ceva-IP，2025-12）：causal 单声道、DeepFilterNet2 + Dual-Path RNN 编码器；在 VoiceBank+DEMAND 与 DNS4 blind test 上「consistent gains over DeepFilterNet2」，且专为 always-on 场景微调、加了抑制过度衰减的损失。https://arxiv.org/abs/2512.16420
- gtcrn 论文（ICASSP 2024，Xiaobin-Rong/gtcrn）：VCTK-DEMAND PESQ 2.87（比 DeepFilterNet 2.81 略高）、DNS3 DNSMOS OVRL 2.70。https://github.com/Xiaobin-Rong/gtcrn
- **未查到 gtcrn 与 dpdfnet8 的直接对比数字**（两者测试集口径也不同：gtcrn 报 VCTK-DEMAND/DNS3，DPDFNet 报 VoiceBank+DEMAND/DNS4 + 自建 12 语种低 SNR 集）。只能确定：dpdfnet8 是 sherpa-onnx 生态里「最新的、参数量最大的、官方标注 Best enhancement quality」的降噪档。

对「今日回响」的额外价值：BACKLOG 里唯一剩下的大项「实时降噪（录制中）」正对应 sherpa-onnx 的 `OnlineSpeechDenoiser`（gtcrn 与 dpdfnet 都支持在线模式，Dart API 在 1.13.8 已具备：`OnlineSpeechDenoiserConfig` + `run()`，见 `~/.pub-cache/hosted/pub.dev/sherpa_onnx-1.13.8/lib/src/online_speech_denoiser.dart`）。本机验证过 1.13.8 的 macOS dylib（55MB）里已包含 `OnlineSpeechDenoiserDpdfNetImpl`/`OfflineSpeechDenoiserDpdfNetImpl`/`TenVadModel` 符号——**升级模型不需要动 sherpa_onnx 版本**。
还有仅离线可用的 `attenuationLimitDb`（Dart 字段 `attenuationLimitDb`，防过度抑制混回噪声谱）——对「降噪后音量被压 8–13dB」的老问题是可调旋钮。

另：2026-10-25 sherpa-onnx 又加了 VoxLock（目标说话人声音隔离，72.5MB int8），但只在 v2.0.x 里，1.13.8 用不了；对单人录音日记价值也有限，先不追。https://github.com/k2-fsa/sherpa-onnx/commit（PR #4085，2026-10-25）

### 2.3 说话人分割（segmentation）

sherpa-onnx 生态内的分割模型全集（`speaker-segmentation-models` release）：

| 模型 | fp32 / int8 | 许可证 | 训练数据 | 效果（Rev 官方 WDER，英文测试集） |
|---|---|---|---|---|
| pyannote segmentation-3.0（现用） | 5.7MB / 1.5MB | MIT | DIHARD 等公开数据 | earnings21 0.051 / rev16 0.090 |
| sherpa-onnx-reverb-diarization-v1 | 9.1MB / 2.3MB | 非商业（Rev） | Rev 26,000 小时人工标注 | 0.047 / 0.077 |
| sherpa-onnx-reverb-diarization-v2 | 392.9MB / 99.1MB | 非商业（Rev） | 同上 + WavLM 特征替代 SincNet | 0.046 / 0.078 |

- pyannote 官方 HF 组织（查询日 2026-11-05）**没有 segmentation-3.1**；3.1/community-1 都是完整 pipeline（含 embedding + VBx 聚类），sherpa-onnx 只用「分割模型 + 自家嵌入 + fast clustering」的组合，用不上 pipeline 里的其他件。community-1（2025-09，CC-BY-4.0，需接受条款）在 AMI/SDM 等 12 个基准上 DER 明显好于 3.1（如 AliMeeting 20.3 vs 24.5），但其分割子模型没有 ONNX 导出进入 sherpa-onnx 生态。https://huggingface.co/pyannote/speaker-diarization-community-1
- reverb v2 的 WDER 数据与「WavLM 替代 SincNet」说明来自 Rev 官方博客（2024-10-03）：https://www.rev.com/blog/speech-to-text-technology/introducing-reverb-open-source-asr-diarization ——注意 v2 相对 v1 几乎无提升（0.046 vs 0.047；rev16 还略差），提升主要来自 v1 对 pyannote3.0。
- sherpa-onnx 官方文档只收录 v1（`docs/source/onnx/speaker-diarization/models.rst`），v2 只有 tarball 和 HF 仓库（csukuangfj/sherpa-onnx-reverb-diarization-v2，254MB tar），无文档、无示例。

**结论：维持 segmentation-3.0。** 理由：① Rev 两代都在**英文**数据上微调，用户是中文场景，收益不保证；② v2 体积暴涨 65 倍（int8 99MB）但英文指标只与 v1 打平；③ 非商业许可（个人自用不违反，但与项目「随时可开源/分发」的自由度冲突）；④ sherpa-onnx 未文档化。中文场景下 3D-Speaker 自家基准显示其 diarization 组合（3D-Speaker 训练的分割+嵌入）在中文会议集上优于 pyannote.audio 官方 pipeline（Aishell-4 DER 10.30% vs 12.2%，见 3D-Speaker README），也就是说**中文分离效果的瓶颈更可能在嵌入与聚类侧，而不是分割侧**——这正是下一个组件能升级的地方。

### 2.4 说话人嵌入（speaker embedding）

sherpa-onnx 生态内中英相关嵌入模型全集（`speaker-recongition-models` release = HF csukuangfj/speaker-embedding-models，两者文件一致，查询日 2026-11-05）：

| 模型 | 体积 | 训练 | CN-Celeb Test EER |
|---|---|---|---|
| campplus zh-cn 16k-common（低/中档现用） | 28.3MB | 200k 说话人中文 | 4.32% |
| campplus zh_en advanced | 28.3MB | 200k 说话人中英 | 未查到单独数字 |
| eres2net_base_200k zh-cn | 39.6MB | 200k 说话人中文 | — |
| eres2netv2 zh-cn（高档现用） | 71.4MB | 200k 说话人中文 | 3.81% |
| eres2net_large zh-cn 3dspeaker | 116.1MB | 3D-Speaker 数据集 | 6.17%（3D-Speaker README 口径） |
| **eres2net zh-cn 16k-common** | **220.6MB** | 200k 说话人中文 | **2.79%** |
| nemo titanet_large（英文） | 101.4MB | 英文 | — |
| wespeaker resnet293_LM（英文） | 114.3MB | 英文 | — |

EER 数字来源（两套口径，注意区分）：
- **200k 说话人系列**（campplus/eres2net/eres2netv2 三个 zh-cn 16k-common）：ModelScope 官方模型卡，iic/speech_eres2net_sv_zh-cn_16k-common（ERes2Net 2.79%）、iic/speech_eres2netv2_sv_zh-cn_16k-common（3.81%）、iic/speech_campplus_sv_zh-cn_16k-common（4.32%）。https://modelscope.cn/models/iic/speech_eres2net_sv_zh-cn_16k-common （查询日 2026-11-05）
- 3D-Speaker 数据集系列（eres2net_large/base_3dspeaker）：3D-Speaker GitHub README 的 benchmark 表（CN-Celeb：ERes2NetV2 6.14% / ERes2Net-large 6.17%；3D-Speaker 测试集：large 6.34% 优于 V2 6.52%）。https://github.com/modelscope/3D-Speaker

两个口径都指向同一结论：**eres2net（220.6MB，200k 系列的完整版 ERes2Net）是 sherpa-onnx 渠道里中文最强的嵌入模型**，比现高档 eres2netv2 的 EER 低约 1 个百分点（2.79% vs 3.81%，相对降低 27%）。eres2netv2 的卖点是「保持性能、计算量-22.2%、参数-14%」——是效率取向，不是精度取向。
更值得注意：ModelScope 还有 **ERes2NetV2_w24s4ep4**（2024-08 发布，CN-Celeb EER 2.31%，比 220MB eres2net 还好），但**没有进 csukuangfj 的 ONNX 导出渠道**，要用得自己从 3D-Speaker 源码导出，超出「sherpa-onnx 生态最高档」边界，列为风险区的可选跟进项。https://modelscope.cn/models/iic/speech_eres2netv2w24s4ep4_sv_zh-cn_16k-common

Dart API：`SpeakerEmbeddingExtractorConfig(model:...)` 直接换路径即可（sherpa-onnx 官方 Dart 示例即用 3dspeaker 嵌入 + pyannote 分割组合）。嵌入模型变大会拖慢分离阶段（录制后跑），第四档正该吃这个开销。

### 2.5 实时字幕（流式 ASR）

sherpa-onnx online 模型全集里中文/中英相关的（`docs/source/onnx/pretrained_models/online-*`，查询日 2026-11-05）：

| 模型 | int8 体积构成 | 语言 | 效果证据 |
|---|---|---|---|
| streaming-zipformer-bilingual-zh-en-2023-02-20（现用） | encoder 174MB + decoder 13MB + joiner 3.1MB | 中英 | AIShell-1 CER 3.04、WenetSpeech TEST_NET 8.97 / TEST_MEETING 8.83（modified beam search 流式） |
| streaming-zipformer-small-bilingual-zh-en-2023-02-16 | 更小 | 中英 | 更弱（现用的缩小版） |
| streaming-paraformer-bilingual-zh-en | encoder 158MB + decoder 68MB | 中英 + 方言 | 无时间戳；效果未查到公开 WER |
| streaming-paraformer-trilingual-zh-cantonese-en | 同上量级 | 中英粤 | 同上 |
| **streaming-zipformer-zh-int8-2025-06-30（large，160M 参数）** | encoder 154MB + decoder 4.9MB + joiner 1.0MB | 纯中文 | 流式 greedy：aishell-1 1.91 / aishell-2 4.12 / wenetspeech test_meeting 7.91 / test_net 8.54 |
| **streaming-zipformer-zh-xlarge-int8-2025-06-30（~700M 参数）** | encoder **726MB** + decoder 8.1MB + joiner 1.5MB | 纯中文 | 全上下文解码：aishell-1 1.31 / aishell-2 3.27 / wenetspeech test_meeting 5.85 / test_net 6.89 |
| streaming-zipformer-ctc-zh-(xlarge)-int8-2025-06-30 | 128MB / 590MB | 纯中文 | CTC 头版本，CER 略差于 transducer 同档 |
| streaming-zipformer-small-ctc-zh-2025-04-01 | 小 | 纯中文 | 小模型 |

来源：
- 2025-06-30 两档中文流式模型：sherpa-onnx 文档 https://k2-fsa.github.io/sherpa/onnx/pretrained_models/online-transducer/zipformer-transducer-models.html ；训练结果 icefall `egs/multi_zh-hans/ASR/RESULTS.md`（https://github.com/k2-fsa/icefall/blob/master/egs/multi_zh-hans/ASR/RESULTS.md ，多中文数据集 char+BPE 训练；xlarge 只有全上下文解码数字，流式会略差，文档未给流式数字——如实说明）；HF 源 yuekai/icefall-asr-multi-zh-hans-zipformer-xl。
- 现用双语模型：HF csukuangfj/k2fsa-zipformer-chinese-english-mixed README（AIShell-1 3.04 等）。
- 2023-02-20 之后**没有新的双语流式模型**（2025-2026 新增的流式模型都是单语：俄语 2025-09、孟加拉 2026-02 等）。「qwen 流式」不存在：Qwen3-ASR 在 sherpa-onnx 是**离线**模型（`OfflineQwen3AsrModelConfig`，实时用法是 VAD 切段 + 模拟流式），本项目高档正式转写已经在用它。

判断：
- **中文单语 xlarge 是实打实的强**（wenetspeech 会议场景 5.85 vs 双语 8.83），且 24GB 内存装得下（726MB int8 加载后约 1.5GB 级）。
- 但产品是中文用户全天录音，**日常混说英文词（产品名、术语、人名）很常见**，char+BPE 2000 词表的纯中文模型会把英文念成汉字或丢弃。实时字幕是「看得见的门面」，丢英文的观感伤害大于 CER 收益。
- 折中方案（如做第四档，二选一，需用户拍板）：
  - A（保守，推荐默认）：维持双语 int8，把线程给足（见 §2.6）；
  - B（激进）：第四档换 zh-xlarge-int8（598MB 下载），设置页明示「不识别英文」。
- 同模型 fp32 化（encoder 315MB fp32 替 int8 174MB）是第三个思路，但 int8 量化损失无公开数据，收益不保证，不推荐为此花下载量。

### 2.6 运行时参数（线程 / 并行）

**线程数证据**：
- sherpa-onnx 把 `num_threads` 同时设为 onnxruntime 的 intra-op 和 inter-op 线程数（issue #2376 里贴了 `session.cc`：`SetIntraOpNumThreads(num_threads)` + `SetInterOpNumThreads(num_threads)`）。https://github.com/k2-fsa/sherpa-onnx/issues/2376
- 维护者对线程问题的官方指引就是链到 onnxruntime 文档：https://onnxruntime.ai/docs/performance/tune-performance/threading.html （#2376，2025-07-11）
- **小模型加线程有害的实证**（同 issue）：用户设 `num_threads=2` 后 VAD 空转占 100–200% CPU——onnxruntime 线程池默认启用 spinning（自旋等待），线程多于活干时纯烧 CPU。结论：**VAD / gtcrn / dpdfnet 这类每帧几毫秒的小模型保持 1 线程**。
- **大模型加线程有益的实证**：issue #2910（M2，FireRedASR，CPU provider）2 线程 RTF 0.470 → 10 线程 0.372（约 -21%）。https://github.com/k2-fsa/sherpa-onnx/issues/2910 （2025-12）
- M5 Pro 结构（5P+10E）没有 sherpa-onnx 直接实测数据（未查到 M 系新档位基准）；按 onnxruntime 通用经验，P 核数附近（4–6 线程）通常是收益拐点，超过后 E 核拖尾、上下文切换反噬。**建议 4–6 起步、以实测 RTF 定档**，别直接拉满 15。

**多 Isolate 并行**：
- sherpa-onnx Dart 官方方向就是「重活离开主 isolate」：2026-10-26 合并的 `OfflineRecognizer.createAsync()`（PR #4070，issue #3165）用 `Isolate.run` 初始化、指针留在调用 isolate——即官方认可「一个模型实例归属一个 isolate」的用法。
- 项目现状（PRODUCT.md）：后处理链是**串行**的「降噪→归一化→整段转写→说话人分离→句子归属」。转写与分离都只依赖降噪后的 WAV、互不依赖，**可以并行跑在两个 isolate 再汇合**（句子归属需要两者结果）。这是第四档「吃满性能」里不花下载量的最大提速项（建议新增环节）。
- 注意：并行 isolate 各自建 recognizer 实例（FFI 指针不跨 isolate），内存峰值 = 两模型同时加载；xlarge 嵌入 220MB + 转写模型同时驻留时留意 24GB 上限（移动端 Android 低内存机器别开并行——档位推荐逻辑已有内存门槛，可复用）。

---

## 三、风险与不确定处

1. **silero v6 未被 sherpa-onnx 官方文档收录**：接口兼容是维护者在 issue 里的口头确认 + 单个用户实测，不是承诺。落地时留 v5/v4 一键回退；先在真机上用一天真实音频对比「噪音触发段数 / 漏字」再定。
2. **DPDFNet vs GTCRN 无直接对比数据**：不同测试集、不同口径，只能确定「更新、更大、官方定位更高质量」。建议落地前用 echo_acceptance 的双音色 WAV 套件自测降噪后识别率变化（项目已有 RTF 0.08 的验收基线可比对）。另外 dpdfnet 输入输出采样率行为（自动重采样到模型原生采样率）与现有 16k 链路的兼容要在验收里覆盖。
3. **「v5 不如 v4」的社区反馈与 silero 官方基准矛盾**：已并列两方来源。真实原因可能是 v5 的默认阈值/窗口在不同信噪比下的行为差异，而非模型本身。换 v6 时建议把 threshold 也做成可调参数观察。
4. **eres2net 220MB 的 EER 数字是说话人验证口径**（成对判别），对 diarization（聚类分割）的最终 DER 提升没有直接文献数字；3D-Speaker 基准显示中文 diarization 的组合收益存在，但具体到「pyannote 分割 + eres2net 嵌入 + fast clustering」这一组合无公开 DER。预期是「聚类更不容易把两人并一人」，需用 echo_acceptance 双音色用例验证。
5. **zh-xlarge 丢英文**：用户每天必有一定量英文混说（代码、产品名）。若选方案 B，UI 必须明示；建议第四档安装页给「中文-only，英文词会被跳过/音译」的说明。
6. **线程数上限未在 M5 Pro 上实测**：4–6 是推断值（M2 十线程数据 + onnxruntime 通用经验），落地时用 `time` + RTF 实测定档；并留意 macOS 的 QoS（后台 isolate 别被系统降频误判）。
7. **许可**：pyannote segmentation-3.0 MIT、silero MIT、DPDFNet/3D-Speaker 系 Apache 系（DPDFNet 论文 arXiv 页未标注冲突）、reverb 系列非商业（未采用）。ten-vad Apache-2.0+附加条款（未推荐）。项目个人自用无合规问题；若未来开源分发，避免引入 reverb/ten-vad 即可。
8. **sherpa_onnx 2.0.1 已发布**（2026-10-26，含 VoxLock 等）：本调研全部结论基于 1.13.8（现依赖）验证；若升级到 2.x 需重新验证 API 兼容性（2.0 是大版本号跳跃）。

## 四、建议新增环节（通往「吃满性能」必需、用户没提的）

1. **转写 ∥ 说话人分离并行化**（后处理链改造）：不花下载量的最大提速，两 isolate 汇合后做句子归属。
2. **第四档的实测验收基线**：沿用 echo_acceptance，加「噪声段误触发数」「双说话人 DER 代理指标（已知双音色用例的归属正确率）」「xlarge/嵌入升级后的 RTF」三条，让「吃满」有数可看。
3. **VAD 版本回退开关**：v6/v5/v4 三选一放设置页（文件都在 `vad/` 目录），配合 1 的指标实测选型。
4. （可选跟进）ERes2NetV2_w24s4ep4（EER 2.31%）自行导出 ONNX——超出 sherpa-onnx 官方渠道，仅在 eres2net 220MB 验证后仍不满足时再投入。

## 五、主要来源清单（均为 2026-11-05 查询）

- sherpa-onnx 文档（k2-fsa/sherpa 仓库 RST 源码）：vad/silero-vad.rst、vad/ten-vad.rst、speech-enhancement/dpdfnet.rst、speech-enhancement/models.rst、speaker-diarization/models.rst、pretrained_models/online-transducer/zipformer-transducer-models.rst、online-paraformer/paraformer-models.rst、qwen3-asr/index.rst
- GitHub release 资产（k2-fsa/sherpa-onnx）：asr-models、speaker-segmentation-models、speaker-recongition-models、speech-enhancement-models
- GitHub issues：k2-fsa/sherpa-onnx #2376（VAD 线程自旋）、#2910（M2 线程 RTF）、#2965/#2748/#3528（silero v5/v6）、#3165/#4070（Dart 异步/Isolate）
- HF：csukuangfj 全仓库列表（API）、csukuangfj/speaker-embedding-models、csukuangfj/sherpa-onnx-reverb-diarization-v2、csukuangfj/k2fsa-zipformer-chinese-english-mixed、pyannote 组织列表、pyannote/speaker-diarization-community-1（ego-browser 登录态读取）
- ModelScope API：iic/speech_eres2net_sv_zh-cn_16k-common、iic/speech_eres2netv2_sv_zh-cn_16k-common、iic/speech_eres2netv2w24s4ep4_sv_zh-cn_16k-common 的 README（EER 表）
- 论文/官方基准：arXiv 2512.16420（DPDFNet）、GTCRN（ICASSP 2024，GitHub README）、silero-vad wiki Quality-Metrics 与 Version-history、TEN-framework/ten-vad README、Rev 官方博客（reverb diarization）、3D-Speaker README、icefall multi_zh-hans RESULTS.md
- 本机验证：`sherpa_onnx-1.13.8` Dart 绑定源码（vad_config / offline+online_speech_denoiser / offline_recognizer_config）与 macOS dylib 符号表
