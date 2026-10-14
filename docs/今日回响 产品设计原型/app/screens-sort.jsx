// ============================================================
// 归置：待确认（疑似） / 最近删除（可恢复，到期彻底删除）
// ============================================================

function SortScreen({ platform }) {
  const app = useApp();
  const [tab, setTab] = React.useState(app.sortTab || "pending");
  const [openIds, setOpenIds] = React.useState(() => new Set());

  React.useEffect(() => { app.setSortTab && app.setSortTab(tab); }, [tab]);

  const toggle = (id) => setOpenIds((prev) => {
    const n = new Set(prev);
    n.has(id) ? n.delete(id) : n.add(id);
    return n;
  });

  const pending = app.clips.filter((c) => c.status === "pending");
  const trashed = app.clips.filter((c) => c.status === "trashed");
  const confirmedN = app.clips.filter((c) => c.status === "confirmed").length;

  return (
    <div className="screen" data-screen-label="归置">
      <div className="screen-head">
        <h2>归置</h2>
        {app.showDemo && <span className="demo-tag">演示数据</span>}
      </div>
      <p className="screen-sub">
        录完的每段对话都会在本机判定「是不是正事」：不是的进最近删除，疑似正事的等你确认，肯定的直接参与总结。宁可慢一步，也不误删。
      </p>

      <div className="tabs">
        <button className={tab === "pending" ? "on" : ""} onClick={() => setTab("pending")}>
          待确认<span className="tnum">{pending.length}</span>
        </button>
        <button className={tab === "trash" ? "on" : ""} onClick={() => setTab("trash")}>
          最近删除<span className="tnum">{trashed.length}</span>
        </button>
      </div>

      {tab === "pending" && (
        <div className="timeline">
          {pending.length === 0 && (
            <div className="empty">
              <div className="glyph"><Ic name="check" size={26} /></div>
              没有待确认的片段了{confirmedN > 0 ? ` · 今天已有 ${confirmedN} 段正事等待总结` : ""}
            </div>
          )}
          {pending.map((c) => (
            <div key={c.id}>
              <ClipCard clip={c} expanded={openIds.has(c.id)} onToggle={() => toggle(c.id)} withActions={true} />
            </div>
          ))}
          <p className="count-line">
            未确认的片段不会参与总结 · 判定请求只发送文字，不含音频
          </p>
        </div>
      )}

      {tab === "trash" && (
        <div className="timeline">
          {trashed.length === 0 && (
            <div className="empty">
              <div className="glyph"><Ic name="trash" size={26} /></div>
              最近删除是空的
            </div>
          )}
          {trashed.map((c) => {
            const pct = Math.max(2, Math.round((c.trashLeft / c.trashTotal) * 100));
            return (
              <div key={c.id} className="clip is-trashed" style={{ background: "var(--surface)", border: "1px solid var(--line-soft)", borderRadius: 14, overflow: "hidden" }}>
                <div style={{ padding: "13px 17px 11px" }}>
                  <div className="clip-r1">
                    <span className="time mono">{c.start} – {c.end}</span>
                    <span className="grow"></span>
                    <StatusChip status="trashed" />
                  </div>
                  <div className="clip-title">{c.title}</div>
                  <div className="trash-meter" style={{ maxWidth: 220 }}>
                    <i style={{ width: pct + "%" }}></i>
                  </div>
                  <div className="clip-meta" style={{ marginTop: 6 }}>
                    <span style={{ color: "var(--red)" }}>{c.trashLeft} 天后连文字带音频彻底删除</span>
                  </div>
                  <div className="peek" style={{ marginTop: 6 }}>
                    {c.transcript[0] ? c.transcript[0].text : ""}
                  </div>
                  <div className="clip-actions">
                    <button className="btn sm" onClick={() => app.recoverClip(c.id)}>
                      <Ic name="restore" size={12} /> 恢复
                    </button>
                    <button className="btn sm danger" onClick={() => app.deleteClipNow(c.id)}>
                      <Ic name="x" size={12} /> 立即彻底删除
                    </button>
                    <button className="btn sm quiet" onClick={() => toggle(c.id)}>
                      {openIds.has(c.id) ? "收起文字稿" : "查看文字稿"}
                    </button>
                  </div>
                </div>
                {openIds.has(c.id) && (
                  <div className="clip-body">
                    {c.transcript.map((l, i) => <TLine key={i} line={l} />)}
                  </div>
                )}
              </div>
            );
          })}
          <p className="count-line">到期后无法恢复 · 恢复的片段会回到「待确认」</p>
        </div>
      )}
    </div>
  );
}

Object.assign(window, { SortScreen });
