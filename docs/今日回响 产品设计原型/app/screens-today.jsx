// ============================================================
// 「今天」：监听状态 + 录制中实时转写 + 片段时间线
// ============================================================

function ClipCard({ clip, expanded, onToggle, withActions }) {
  const app = useApp();
  const st = clip.status;
  return (
    <article className={"clip" + (st === "trashed" ? " is-trashed" : "")}>
      <button className="clip-h" onClick={onToggle} style={{ width: "100%" }}>
        <span className="clip-r1">
          <span className="time mono">{clip.start} – {clip.end}</span>
          <span className="grow"></span>
          {st === "pending" && clip.note && <span className="chip st-processing" style={{ fontSize: 10.5 }}><Spinner /> 重试中</span>}
          <StatusChip status={st} />
          <Ic name="chevron" size={14} style={{
            color: "var(--ink3)", transform: expanded ? "rotate(180deg)" : "none",
            transition: "transform .18s", flexShrink: 0,
          }} />
        </span>
        <div className="clip-title">{clip.title}</div>
        <div className="clip-meta">
          <span className="m mono"><Ic name="clock" size={12} />{clip.dur}</span>
          <span className="m"><Ic name="users" size={12} />{clip.speakers} 位说话人</span>
          {st === "trashed" && (
            <span className="m" style={{ color: "var(--red)" }}>
              <Ic name="trash" size={12} />{clip.trashLeft} 天后彻底删除
            </span>
          )}
        </div>
      </button>

      {expanded && (
        <div className="clip-body">
          {st === "processing" ? (
            <React.Fragment>
              <div className="clip-note"><Spinner tone="jade" /> 转写已完成（实时 + 整段兜底），正在本机区分说话人……</div>
              <div className="clip-note" style={{ paddingLeft: 21 }}>区分完成后会自动判定这段是否正事；判定失败会自动重试，未定论前按「疑似」暂存。</div>
            </React.Fragment>
          ) : (
            <React.Fragment>
              {clip.note && st === "pending" && (
                <div className="clip-note"><Ic name="alert" size={13} /> {clip.note}</div>
              )}
              {clip.transcript.map((l, i) => <TLine key={i} line={l} />)}
              {withActions && st === "pending" && (
                <div className="clip-actions">
                  <button className="btn sm jade" onClick={() => app.confirmClip(clip.id)}>
                    <Ic name="check" size={12} /> 是正事，参与总结
                  </button>
                  <button className="btn sm danger" onClick={() => app.rejectClip(clip.id)}>
                    <Ic name="trash" size={12} /> 不是正事
                  </button>
                </div>
              )}
              {withActions && st === "trashed" && (
                <div className="clip-actions">
                  <button className="btn sm" onClick={() => app.recoverClip(clip.id)}>
                    <Ic name="restore" size={12} /> 恢复到「待确认」
                  </button>
                  <button className="btn sm danger" onClick={() => app.deleteClipNow(clip.id)}>
                    <Ic name="x" size={12} /> 立即彻底删除
                  </button>
                </div>
              )}
            </React.Fragment>
          )}
        </div>
      )}
    </article>
  );
}

// 正在录制的片段：实时转写逐字出现
function LiveClip() {
  const app = useApp();
  const [open, setOpen] = React.useState(true);
  const live = app.live; // {line, chars}
  const lines = DATA.LIVE.lines;
  const done = lines.slice(0, live.line);
  const cur = lines[live.line];

  const elapsed = React.useMemo(() => {
    const base = 18 * 3600 + 42 * 60 + 7;
    const s = base + app.liveSecs;
    const hh = Math.floor(s / 3600), mm = Math.floor((s % 3600) / 60), ss = s % 60;
    const p = (n) => String(n).padStart(2, "0");
    return p(hh) + ":" + p(mm) + ":" + p(ss);
  }, [app.liveSecs]);

  return (
    <article className="clip is-live">
      <button className="clip-h" onClick={() => setOpen(!open)} style={{ width: "100%" }}>
        <span className="clip-r1">
          <span className="time mono" style={{ color: "var(--accent)" }}>
            {DATA.LIVE.startLabel} – 进行中
          </span>
          <span className="grow"></span>
          <span style={{ color: "var(--accent)", display: "flex" }}><Wave variant="live" bars={5} /></span>
          <StatusChip status="live" />
          <Ic name="chevron" size={14} style={{
            color: "var(--ink3)", transform: open ? "rotate(180deg)" : "none",
            transition: "transform .18s", flexShrink: 0,
          }} />
        </span>
        <div className="clip-title">{DATA.LIVE.title}</div>
        <div className="clip-meta">
          <span className="m mono"><Ic name="clock" size={12} />
            {app.liveSecs < 60 ? app.liveSecs + " 秒" : Math.floor(app.liveSecs / 60) + " 分钟"} · 进行中
          </span>
          <span className="m"><Ic name="users" size={12} />{DATA.LIVE.speakers} 位说话人</span>
        </div>
      </button>
      {open && (
        <div className="clip-body">
          {done.map((l, i) => <TLine key={i} line={l} />)}
          {cur && (
            <TLine line={{ ...cur, text: cur.text.slice(0, live.chars) }} partial caret={live.chars < cur.text.length} />
          )}
          <div className="clip-note" style={{ marginTop: 8 }}>
            <Ic name="mic" size={13} /> 实时转写中 · 连续 3 分钟无人说话将自动结束本段，并裁掉尾部静音
          </div>
        </div>
      )}
    </article>
  );
}

function TodayScreen({ platform }) {
  const app = useApp();
  const [filter, setFilter] = React.useState("all");
  const [openIds, setOpenIds] = React.useState(() => new Set(["c4"]));
  const sc = app.scenario;

  const toggle = (id) => setOpenIds((prev) => {
    const n = new Set(prev);
    n.has(id) ? n.delete(id) : n.add(id);
    return n;
  });

  // 场景「无可总结」：时间线里不出现已确认/待确认片段
  const clips = sc === "empty"
    ? app.clips.filter((c) => c.status === "trashed" || c.status === "processing")
    : app.clips;

  const shown = clips.filter((c) => {
    if (filter === "all") return true;
    if (filter === "ok") return c.status === "confirmed";
    if (filter === "pending") return c.status === "pending";
    if (filter === "trash") return c.status === "trashed";
    return true;
  }).slice().sort((a, b) => {
    const old = (c) => (c.start.includes("月") ? 1 : 0);
    if (old(a) !== old(b)) return old(a) - old(b);
    return b.start.slice(-5).localeCompare(a.start.slice(-5));
  });

  const confirmed = app.clips.filter((c) => c.status === "confirmed").length;
  const pending = app.clips.filter((c) => c.status === "pending").length;

  // 状态胶囊：录制中（实时转写） / 监听中（未检测到人声） / 暂停 / 降噪就绪中
  const recording = sc === "normal" && app.listening && app.liveActive;
  const pill =
    sc === "denoise" ? { cls: "prep", icon: <Spinner />, text: "降噪引擎就绪中" } :
    sc === "disk" ? { cls: "paused off", icon: <Ic name="pause" size={11} />, text: "监听已暂停" } :
    recording ? { cls: "rec", icon: <Wave variant="live" bars={5} />, text: "录制中 · 实时转写" } :
    app.listening ? { cls: "listen", icon: <Wave bars={5} />, text: "监听中 · 未检测到人声" } :
    { cls: "paused off", icon: <Ic name="pause" size={11} />, text: "已暂停监听" };

  return (
    <div className="screen" data-screen-label="今天">
      <div className="today-head">
        <span className="date">{DATA.DAY}</span>
        <span className={"pill " + pill.cls}>{pill.icon}{pill.text}</span>
        <span className="spacer"></span>
        <button className="btn primary" onClick={() => app.go("summary")}>
          <Ic name="feather" size={14} /> 总结今天{confirmed > 0 ? `（${confirmed} 段）` : ""}
        </button>
      </div>
      <p className="today-sub">
        {sc === "empty"
          ? "今天还没有判定为正事的对话。"
          : `已确认 ${confirmed} 段正事${pending ? ` · ${pending} 段待你确认` : ""} · 点击卡片展开文字稿`}
      </p>

      {sc === "denoise" && (
        <div className="banner warn">
          <Ic name="alert" size={15} />
          <div>
            <b>降噪引擎就绪中，暂未开始录音</b>
            就绪前不会录下任何音频——不会录到未降噪的声音，通常几秒内完成。
          </div>
        </div>
      )}
      {sc === "disk" && (
        <div className="banner warn">
          <Ic name="disk" size={15} />
          <div>
            <b>剩余空间 {DATA.MISC.diskFreeLow}，低于 {app.settings.diskGB} GB 阈值，监听已暂停</b>
            已录内容不受影响，文字稿与音频都在。清理空间或调低阈值后会自动恢复监听。
            <div style={{ marginTop: 8 }}>
              <button className="btn sm" onClick={() => app.go("settings")}>去调整阈值</button>
            </div>
          </div>
        </div>
      )}

      <div className="filters">
        {[["all", "全部"], ["ok", "正事"], ["pending", "待确认"], ["trash", "最近删除"]].map(([k, label]) => (
          <button key={k} className={"fchip " + (filter === k ? "on" : "")} onClick={() => setFilter(k)}>{label}</button>
        ))}
      </div>

      <div className="timeline">
        {sc === "normal" && app.listening && app.liveActive && <LiveClip />}
        {shown.map((c) => (
          <ClipCard key={c.id} clip={c} expanded={openIds.has(c.id)}
            onToggle={() => toggle(c.id)} withActions={true} />
        ))}
        {shown.length === 0 && (
          <div className="empty">
            <div className="glyph"><Ic name="mic" size={26} /></div>
            这个分类下暂时没有片段
          </div>
        )}
      </div>

      <p className="count-line">以上对话均为演示数据（虚构内容）· 音频保存在本机</p>
    </div>
  );
}

Object.assign(window, { TodayScreen, ClipCard });
