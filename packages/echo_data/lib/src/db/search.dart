/// 全文检索查询的构造：LIKE 回退与 FTS5 MATCH 的输入转义。
///
/// 纯函数，无数据库依赖，便于单元测试。
library;

/// FTS5 trigram 分词器要求查询至少 3 个字符；更短的查询走 [likePattern]。
const int minTrigramChars = 3;

/// 把用户输入转成安全的 FTS5 短语：整体加双引号，内部 `"` 翻倍。
///
/// 引号短语让 `%`、`_`、`*`、`(` 等一律按字面量参与匹配，避免 MATCH 语法错误。
String ftsPhrase(String query) => '"${query.replaceAll('"', '""')}"';

/// 把用户输入转成 LIKE 模式 `%q%`，并转义 `%`、`_` 与转义符本身。
///
/// 需配合 `ESCAPE '\'` 使用（见 [likeEscapeChar]）。
String likePattern(String query) => '%${escapeLikeBody(query)}%';

/// 仅转义 LIKE 模式主体（不带两侧的 `%`）。
///
/// 引号无需处理：参数经 drift 预编译语句绑定，不存在注入风险。
String escapeLikeBody(String query) =>
    query.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

/// LIKE 转义使用的转义字符。
const String likeEscapeChar = r'\';

/// 查询是否达到 trigram 分词的最小长度（按 Unicode 码点计数）。
bool supportsTrigram(String query) => query.trim().runes.length >= minTrigramChars;
