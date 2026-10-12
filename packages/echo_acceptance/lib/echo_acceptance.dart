/// 今日回响验收测试包入口：导出测试装配工具（语音素材、假 LLM 服务器、完整流水线装配）。
///
/// 本包不参与产品运行时；`lib/` 下的装配器供 `test/` 下的端到端验收用例复用，
/// 也可以被其他集成测试或联调脚本引用。
library;

export 'src/acceptance_harness.dart';
export 'src/speech_material.dart';
