// ============================================================
// 总结：参与片段确认 → 生成（只发文字）→ Markdown 视图 → 可选飞书
// ============================================================

function SummaryScreen({ platform }) {
  const app = useApp();
  const sum = app.summary;
  const parts = app.clips.filter((c) => c.status === "confirmed");

  // —— 空态：今天没有可总结的内容，不调用模型 ——
  if (parts.length === 0 && sum.state === "idle") {
    return (
      <div className="screen" data-screen-label="总结">
        <div className="screen-head">
          <h2>总结</h2>
          {app.showDemo && <span className="demo-tag">演示数据</span>}
        </div>
        <div className="empty" style={{ padding: "60px 20px" }}>
          <div className="glyph"><Ic name="feather" size={26} /></div>
          <div style={{ fontSize: 15, color: "var(--ink)", marginBottom: 6 }}>今天没有录到对话</div>
          <div>没有可参与总结的文字稿，未调用模型。</div>
          <div style={{ marginTop: 16 }}>
            <button className="btn sm" onClick={() => app.go("today")}>回「今天」看看</button>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="screen" data-screen-label="总结">
      <div className="screen-head">
        <h2>总结</h2>
        {app.showDemo && <span className="demo-tag">演示数据</span>}
      </div>

      {/* —— 生成中 —— */}
      {sum.state === "run" && (
        <div className="card" style={{ maxWidth: 560 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 10, marginBottom: 16 }}>
            <Spinner tone="accent" /> <b style={{ fontSize: 14 }}>正在生成今日总结…</b>
          </div>
          <div className="sum-steps">
            <div className={"sum-step " + (sum.step > 0 ? "done" : "run")}>
              <span className="ic">{sum.step > 0 ? "✓" : ""}</span>
              <div>
                组装今天的文字稿（{parts.length} 段 · 按片段顺序）
                {sum.step === 0 && <div className="sub mono">[HH:mm:ss] 说话人 N：文本 · 已附加术语表 {app.settings.glossary.length} 个词</div>}
              </div>
            </div>
            <div className={"sum-step " + (sum.step > 1 ? "done" : sum.step === 1 ? "run" : "")}>
              <span className="ic">{sum.step > 1 ? "✓" : ""}</span>
              <div>
                发送文字至你配置的大模型
                {sum.step === 1 && (
                  <div className="sub mono">
                    {DATA.MISC.wordsSent.toLocaleString()} 字 → your-model @ llm.example.com · 超长将按字符预算自动分块
                  </div>
                )}
              </div>
            </div>
            <div className={"sum-step " + (sum.step > 2 ? "done" : sum.step === 2 ? "run" : "")}>
              <span className="ic">{sum.step > 2 ? "✓" : ""}</span>
              <div>
                生成 Markdown 总结并保存到本机
                {sum.step === 2 && <div className="sub mono">summaries/2026-10-13.md</div>}
              </div>
            </div>
          </div>
        </div>
      )}

      {/* —— 生成完成 —— */}
      {sum.state === "done" && (
        <div className="sum-grid">
          <div className="card">
            <Md text={DATA.SUMMARY_MD} />
            <hr className="hr" />
            <div style={{ display: "flex", gap: 8, flexWrap: "wrap", alignItems: "center" }}>
              {app.feishu.state === "idle" && (
                <button className="btn" onClick={app.publishFeishu}>
                  <Ic name="send" size={13} /> 发布到飞书云文档
                </button>
              )}
              {app.feishu.state === "run" && (
                <span className="btn" style={{ cursor: "default", color: "var(--ink2)" }}>
                  <Spinner /> 正在写入飞书云文档…
                </span>
              )}
              {app.feishu.state === "done" && (
                <span className="btn jade" style={{ cursor: "default", borderColor: "rgba(143,187,169,.4)" }}>
                  <Ic name="check" size={13} /> 已发布《2026-10-13 今日回响》· 已通知 张敏（演示）
                </span>
              )}
              <button className="btn quiet" onClick={() => app.setSummary({ state: "idle", step: 0 })}>
                重新生成
              </button>
              <span style={{ marginLeft: "auto", color: "var(--ink3)", fontSize: 11.5 }} className="mono">
                已存至本机 · summaries/2026-10-13.md
              </span>
            </div>
            <p style={{ color: "var(--ink3)", fontSize: 11.5, margin: "10px 0 0" }}>
              飞书与模型接口均未真实联调（演示）；凭据存放在系统安全存储，不进数据库。
            </p>
          </div>
          <div className="priv-panel">
            <h4><Ic name="shield" size={14} /> 这次请求发送了什么</h4>
            <ul>
              <li><span className="yes">✓</span> {parts.length} 段文字稿（约 {DATA.MISC.wordsSent.toLocaleString()} 字）</li>
              <li><span className="yes">✓</span> 术语表 {app.settings.glossary.length} 个词</li>
              <li><span className="no">✕</span> 音频文件（一个字节都没有）</li>
              <li><span className="no">✕</span> 文件路径或其他本地信息</li>
            </ul>
            <div style={{ marginTop: 10, color: "var(--ink2)", fontSize: 11.5, lineHeight: 1.7 }}>
              总结只在你点击「总结」时生成一次；当天不再自动运行。
            </div>
          </div>
        </div>
      )}

      {/* —— 待生成 —— */}
      {sum.state === "idle" && (
        <div className="sum-grid">
          <div>
            <p className="screen-sub" style={{ marginBottom: 12 }}>
              将把以下 <b style={{ color: "var(--ink)" }}>{parts.length}</b> 段已确认正事的文字稿发给<b style={{ color: "var(--ink)" }}>你自己配置</b>的大模型：
            </p>
            <div className="part-list">
              {parts.map((c) => (
                <div key={c.id} className="part-item">
                  <span className="time mono">{c.start} – {c.end}</span>
                  <span className="t">{c.title}</span>
                  <span style={{ color: "var(--ink3)", fontSize: 11.5 }}>{c.speakers} 人 · {c.dur}</span>
                </div>
              ))}
            </div>
            <div style={{ marginTop: 18 }}>
              <button className="btn primary" onClick={app.startSummary}>
                <Ic name="feather" size={14} /> 生成本日总结
              </button>
              <span style={{ color: "var(--ink3)", fontSize: 11.5, marginLeft: 12 }}>
                术语表会随文字稿一起发送，用来纠正专有名词
              </span>
            </div>
          </div>
          <div className="priv-panel">
            <h4><Ic name="shield" size={14} /> 这次请求发送了什么</h4>
            <ul>
              <li><span className="yes">✓</span> {parts.length} 段文字稿</li>
              <li><span className="yes">✓</span> 术语表 {app.settings.glossary.length} 个词</li>
              <li><span className="no">✕</span> 音频文件（一个字节都没有）</li>
              <li><span className="no">✕</span> 文件路径或其他本地信息</li>
            </ul>
            <div style={{ marginTop: 10, color: "var(--ink2)", fontSize: 11.5, lineHeight: 1.7 }}>
              目标接口：<span className="mono">your-model @ llm.example.com</span>（你的配置）· 总结生成后会通知你，平时保持安静。
            </div>
          </div>
        </div>
      )}
    </div>
  );
}

Object.assign(window, { SummaryScreen });
