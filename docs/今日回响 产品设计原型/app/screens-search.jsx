// ============================================================
// 搜索：跨天全文检索（演示），命中高亮
// ============================================================

function Hi({ text, q }) {
  if (!q) return <span>{text}</span>;
  const idx = [];
  const lower = text.toLowerCase(), lq = q.toLowerCase();
  let i = lower.indexOf(lq);
  while (i !== -1 && idx.length < 6) { idx.push(i); i = lower.indexOf(lq, i + lq.length); }
  if (idx.length === 0) return <span>{text}</span>;
  const parts = [];
  let last = 0;
  idx.forEach((p) => {
    if (p > last) parts.push(<span key={parts.length}>{text.slice(last, p)}</span>);
    parts.push(<mark key={parts.length}>{text.slice(p, p + q.length)}</mark>);
    last = p + q.length;
  });
  if (last < text.length) parts.push(<span key={parts.length}>{text.slice(last)}</span>);
  return <span>{parts}</span>;
}

function SearchResult({ item, q }) {
  const [open, setOpen] = React.useState(false);
  const matched = item.lines.filter((l) => l.text.toLowerCase().includes(q.toLowerCase()));
  const lines = open ? item.lines : matched.slice(0, 2);
  return (
    <div className="clip" style={{ background: "var(--surface)", border: "1px solid var(--line-soft)", borderRadius: 14 }}>
      <button className="clip-h" onClick={() => setOpen(!open)} style={{ width: "100%" }}>
        <span className="clip-r1">
          <span className="time mono">{item.time}</span>
          <span className="grow"></span>
          <span style={{ color: "var(--ink3)", fontSize: 11 }}>{matched.length} 处命中</span>
        </span>
        <div className="clip-title">{item.title}</div>
        <div className="clip-meta">
          <span className="m mono"><Ic name="clock" size={12} />{item.dur}</span>
          <span className="m"><Ic name="users" size={12} />{item.speakers} 位说话人</span>
        </div>
      </button>
      <div className="clip-body" style={{ display: "block", paddingTop: 11 }}>
        {lines.map((l, i) => (
          <div className="tl-line" key={i}>
            <span className="t mono">{l.t}</span>
            <Spk n={l.sp} />
            <span className="txt"><Hi text={l.text} q={q} /></span>
          </div>
        ))}
        {!open && item.lines.length > matched.slice(0, 2).length && (
          <button className="btn sm quiet" style={{ marginTop: 6 }} onClick={() => setOpen(true)}>
            展开全部 {item.lines.length} 句
          </button>
        )}
      </div>
    </div>
  );
}

function SearchScreen({ platform }) {
  const [q, setQ] = React.useState("");
  const [committed, setCommitted] = React.useState("");
  const app = useApp();

  // 可检索范围：今天保留文字的片段 + 历史
  const todayItems = app.clips
    .filter((c) => c.status !== "processing" && c.transcript.length)
    .map((c) => ({
      id: c.id, time: c.start + " – " + c.end, dur: c.dur,
      speakers: c.speakers, title: c.title, lines: c.transcript,
    }));
  const historyGroups = DATA.HISTORY.map((g) => ({
    day: g.day,
    items: g.items.map((it) => ({ ...it })),
  }));

  const search = (value) => { setQ(value); setCommitted(value.trim()); };
  const submit = (e) => { e.preventDefault(); setCommitted(q.trim()); };

  let groups = [];
  if (committed) {
    const hit = (it) => it.lines.some((l) => l.text.toLowerCase().includes(committed.toLowerCase()));
    const todayHits = todayItems.filter(hit);
    if (todayHits.length) groups.push({ day: DATA.DAY + " · 今天", items: todayHits });
    historyGroups.forEach((g) => {
      const hits = g.items.filter(hit);
      if (hits.length) groups.push({ day: g.day, items: hits });
    });
  }
  const totalItems = todayItems.length + historyGroups.reduce((n, g) => n + g.items.length, 0);
  const totalDays = 1 + DATA.HISTORY.length;

  return (
    <div className="screen" data-screen-label="搜索">
      <div className="screen-head">
        <h2>搜索</h2>
        {app.showDemo && <span className="demo-tag">演示数据</span>}
      </div>
      <p className="screen-sub">一个月前说过的话，凭一句话就能找回。文字稿永久保留，音频删了也能搜到。</p>

      <form className="searchbox" onSubmit={submit}>
        <Ic name="search" size={16} />
        <input
          value={q}
          onChange={(e) => search(e.target.value)}
          placeholder="试试：合同、晋中、妙搭、爬山…"
          aria-label="搜索全部文字稿"
        />
        {q && (
          <button type="button" className="btn sm quiet" style={{ padding: "2px 7px" }} onClick={() => search("")} aria-label="清空">
            <Ic name="x" size={13} />
          </button>
        )}
      </form>

      {!committed && (
        <div className="sugg">
          <span className="lbl">试一试：</span>
          {["合同", "晋中", "妙搭", "数字人", "爬山", "肖像授权"].map((s) => (
            <button key={s} className="fchip" onClick={() => search(s)}>{s}</button>
          ))}
        </div>
      )}

      {committed && (
        <React.Fragment>
          <p className="search-stat">
            在 {totalDays} 天 · {totalItems} 个片段中，找到 {groups.reduce((n, g) => n + g.items.length, 0)} 条包含「{committed}」的对话
            {committed.length <= 2 && " · 短关键词将逐句比对"}
          </p>
          {groups.length === 0 && (
            <div className="empty">
              <div className="glyph"><Ic name="search" size={26} /></div>
              没有找到包含「{committed}」的对话<br />
              <span style={{ fontSize: 12 }}>换个说法试试，比如只输入其中一两个字</span>
            </div>
          )}
          {groups.map((g) => (
            <React.Fragment key={g.day}>
              <div className="sr-day">{g.day}</div>
              <div className="timeline" style={{ marginBottom: 8 }}>
                {g.items.map((it) => <SearchResult key={it.id} item={it} q={committed} />)}
              </div>
            </React.Fragment>
          ))}
        </React.Fragment>
      )}
    </div>
  );
}

Object.assign(window, { SearchScreen });
