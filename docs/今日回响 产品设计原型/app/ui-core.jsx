// ============================================================
// 共享 UI 核心：图标 / 呼吸声纹 / 状态胶囊 / 开关 / 隐私流向图 / Markdown
// ============================================================

// 全局应用状态上下文（Provider 在 app.jsx 中挂载）
const AppCtx = React.createContext(null);
function useApp() { return React.useContext(AppCtx); }

// —— 极简线性图标（24 网格，1.6 描边） ——
const ICON_PATHS = {
  mic: 'M12 3a3 3 0 0 1 3 3v6a3 3 0 0 1-6 0V6a3 3 0 0 1 3-3Z M5.5 11.5a6.5 6.5 0 0 0 13 0 M12 18v3 M8.5 21h7',
  search: 'M10.5 4a6.5 6.5 0 1 1 0 13 6.5 6.5 0 0 1 0-13Z M15.5 15.5 20 20',
  gear: 'M12 8.8a3.2 3.2 0 1 1 0 6.4 3.2 3.2 0 0 1 0-6.4Z M12 2.8v2.4 M12 18.8v2.4 M4.9 4.9l1.7 1.7 M17.4 17.4l1.7 1.7 M2.8 12h2.4 M18.8 12h2.4 M4.9 19.1l1.7-1.7 M17.4 6.6l1.7-1.7',
  layers: 'M12 3 3.5 7.5 12 12l8.5-4.5L12 3Z M3.5 12 12 16.5 20.5 12 M3.5 16.5 12 21l8.5-4.5',
  doc: 'M6.5 3h7L18.5 8v13h-12V3Z M13 3v5.5h5.5 M9 12.5h6 M9 16h6',
  clock: 'M12 4a8 8 0 1 1 0 16 8 8 0 0 1 0-16Z M12 8v4.5l3 2',
  check: 'M5 12.5 10 17.5 19 7',
  trash: 'M4.5 6.5h15 M9 6.5V4.8A1.3 1.3 0 0 1 10.3 3.5h3.4A1.3 1.3 0 0 1 15 4.8v1.7 M6.5 6.5l.8 13a1.5 1.5 0 0 0 1.5 1.4h6.4a1.5 1.5 0 0 0 1.5-1.4l.8-13 M10 10.5v6 M14 10.5v6',
  restore: 'M4 12a8 8 0 1 0 2.4-5.7 M4 4.5V10h5.5',
  lock: 'M6.5 10.5h11V20h-11V10.5Z M8.8 10.5V7.8a3.2 3.2 0 0 1 6.4 0v2.7 M12 14.2v2.6',
  chevron: 'M7 9.5 12 14.5 17 9.5',
  plus: 'M12 5v14 M5 12h14',
  x: 'M6 6l12 12 M18 6 6 18',
  alert: 'M12 3.5 21.5 20h-19L12 3.5Z M12 10v4.5 M12 17.2v.2',
  download: 'M12 3.5v11 M7.5 10.5 12 15l4.5-4.5 M4.5 19.5h15',
  bell: 'M6 10a6 6 0 0 1 12 0c0 4 1.5 5.5 1.5 5.5h-15S6 14 6 10Z M10 19a2.2 2.2 0 0 0 4 0',
  send: 'M4 11.5 20 4l-4.5 16-4-6.5L4 11.5Z',
  book: 'M5 4.5h6a2.5 2.5 0 0 1 2.5 2.5v12a2 2 0 0 0-2-2H5V4.5Z M19 4.5h-6a2.5 2.5 0 0 0-2.5 2.5v12a2 2 0 0 1 2-2H19V4.5Z',
  cpu: 'M8 8h8v8H8V8Z M5 5h14v14H5V5Z M9.5 2.5v2.5 M14.5 2.5v2.5 M9.5 19v2.5 M14.5 19v2.5 M2.5 9.5h2.5 M2.5 14.5h2.5 M19 9.5h2.5 M19 14.5h2.5',
  disk: 'M4.5 6.5h15v11h-15v-11Z M7 3.5v3 M17 3.5v3 M8 14.5h3',
  feather: 'M20 4c-6 0-11 4-12 10l-2 6 6-2c6-1 10-6 10-12V4Z M9 15l6-6',
  pause: 'M9 5.5v13 M15 5.5v13',
  play: 'M8 5.5 18 12 8 18.5v-13Z',
  cloud: 'M7 18a4 4 0 0 1-.4-8A5.5 5.5 0 0 1 17.3 11 3.5 3.5 0 0 1 17 18H7Z',
  minus: 'M6 12h12',
  users: 'M9 11.5a3.3 3.3 0 1 1 0-6.6 3.3 3.3 0 0 1 0 6.6Z M3.5 20c0-3 2.5-5 5.5-5s5.5 2 5.5 5 M16 5.5a3.3 3.3 0 0 1 0 6.6 M17.5 15.4c2 .7 3 2.3 3 4.6',
  arrow: 'M4 12h15 M14 7l5 5-5 5',
  shield: 'M12 3.5 19.5 6v5.5c0 4.5-3 7.6-7.5 9-4.5-1.4-7.5-4.5-7.5-9V6L12 3.5Z M9 12l2.2 2.2L15.5 10',
};

function Ic({ name, size = 15, style, className }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none"
      stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" strokeLinejoin="round"
      style={style} className={className} aria-hidden="true">
      <path d={ICON_PATHS[name] || ""} />
    </svg>
  );
}

// —— 呼吸声纹（签名元素） ——
function Wave({ variant = "idle", bars = 5 }) {
  return (
    <span className={"wave" + (variant === "live" ? " live" : "") + (variant === "off" ? " off" : "")}>
      {Array.from({ length: bars }).map((_, i) => <i key={i}></i>)}
    </span>
  );
}

// —— 状态胶囊 ——
const ST_LABEL = {
  live: "录制中 · 实时转写", processing: "处理中", pending: "待确认",
  confirmed: "已确认 · 正事", trashed: "最近删除", retry: "重试中",
};
function StatusChip({ status, small }) {
  const cls = status === "retry" ? "st-processing" : "st-" + status;
  return (
    <span className={"chip " + cls} style={small ? { fontSize: 10.5 } : null}>
      <span className="cdot"></span>{ST_LABEL[status]}
    </span>
  );
}

function Spinner({ tone }) {
  return <span className={"spinner" + (tone ? " sp-" + tone : "")}></span>;
}

// —— 说话人标签 ——
function Spk({ n }) {
  return <span className={"who spk" + n}>{"说话人 " + n}</span>;
}

// —— 转写行 ——
function TLine({ line, partial, caret }) {
  return (
    <div className={"tl-line" + (partial ? " partial" : "")}>
      <span className="t mono">{line.t}</span>
      <Spk n={line.sp} />
      <span className="txt">
        {line.text}
        {caret ? <span className="caret"></span> : null}
      </span>
    </div>
  );
}

// —— 开关 ——
function Toggle({ on, onChange }) {
  return (
    <button className={"switch" + (on ? " on" : "")} onClick={() => onChange(!on)}
      aria-pressed={on} aria-label="开关"></button>
  );
}

// —— 步进器 ——
function Stepper({ value, unit, step = 15, min = 7, max = 365, onChange }) {
  const clamp = (v) => Math.min(max, Math.max(min, v));
  return (
    <span className="stepper">
      <button onClick={() => onChange(clamp(value - step))} aria-label="减少"><Ic name="minus" size={13} /></button>
      <span className="v">{value} {unit}</span>
      <button onClick={() => onChange(clamp(value + step))} aria-label="增加"><Ic name="plus" size={13} /></button>
    </span>
  );
}

// —— 隐私流向图：音频不出本机，只有文字出门 ——
function PrivacyFlow({ compact }) {
  return (
    <div className="pflow">
      <div className="pf-node">
        <div className="nt"><Ic name="mic" size={15} /> 麦克风</div>
        <div className="nd">监听环境音，检测到人声才开始录，触发前 5 秒已预录</div>
      </div>
      <div className="pf-arrow">
        <Ic name="arrow" size={13} />
        <span>降噪后音频</span>
      </div>
      <div className="pf-node local">
        <div className="nt"><Ic name="lock" size={15} /> 本机 <span className="tmark" style={{ marginLeft: "auto" }}>音频只到这里</span></div>
        <div className="nd">
          {compact
            ? "降噪 · 转写 · 区分说话人 · 判断是否正事，全部在这台设备上完成"
            : "实时降噪 → 实时转写 → 区分说话人 → 判断是否正事。音频文件永远保存在本机，到期自动清理。"}
        </div>
      </div>
      <div className="pf-arrow">
        <Ic name="arrow" size={13} />
        <span className="what only-text">仅文字</span>
        <span>你点击「总结」时</span>
      </div>
      <div className="pf-node remote">
        <div className="nt"><Ic name="cloud" size={15} /> 你配置的大模型</div>
        <div className="nd">只收到文字稿和术语表——不含音频，也不含任何文件路径</div>
      </div>
    </div>
  );
}

// —— 轻量 Markdown 渲染（标题 / 引用 / 列表 / 待办 / 加粗） ——
function inline(text, keyBase) {
  // **bold** 拆分
  const parts = String(text).split(/(\*\*[^*]+\*\*)/g);
  return parts.map((p, i) =>
    p.startsWith("**") && p.endsWith("**")
      ? <strong key={keyBase + "-" + i}>{p.slice(2, -2)}</strong>
      : <span key={keyBase + "-" + i}>{p}</span>
  );
}

function Md({ text }) {
  const lines = String(text).split("\n");
  const out = [];
  let list = null; // {type:'ul'|'task', items:[]}
  const flush = () => {
    if (list) {
      out.push(
        <ul key={"ul" + out.length}>
          {list.items.map((it, i) =>
            <li key={i} className={list.type === "task" ? "task" : ""}>
              {list.type === "task" ? it.replace(/^\[ \]\s*/, "") : it}
              {list.type === "task" ? null : null}
            </li>
          )}
        </ul>
      );
      list = null;
    }
  };
  lines.forEach((raw, idx) => {
    const line = raw.trimEnd();
    if (line.startsWith("## ")) {
      flush();
      const body = line.slice(3);
      out.push(<h2 key={idx}>{inline(body, "h" + idx)}</h2>);
    } else if (line.startsWith("# ")) {
      flush();
      out.push(<h1 key={idx}>{inline(line.slice(2), "h" + idx)}</h1>);
    } else if (line.startsWith("> ")) {
      flush();
      out.push(<blockquote key={idx}>{inline(line.slice(2), "q" + idx)}</blockquote>);
    } else if (line.startsWith("- [ ]")) {
      if (!list || list.type !== "task") { flush(); list = { type: "task", items: [] }; }
      list.items.push(line.slice(5).trim());
    } else if (line.startsWith("- ")) {
      if (!list || list.type !== "ul") { flush(); list = { type: "ul", items: [] }; }
      list.items.push(line.slice(2));
    } else if (line === "") {
      flush();
    } else if (line.startsWith("·")) {
      flush();
      out.push(<p key={idx} className="foot">{line}</p>);
    } else {
      flush();
      out.push(<p key={idx}>{inline(line, "p" + idx)}</p>);
    }
  });
  flush();
  return <div className="md">{out}</div>;
}

Object.assign(window, { Ic, Wave, StatusChip, Spinner, Spk, TLine, Toggle, Stepper, PrivacyFlow, Md, ST_LABEL, AppCtx, useApp });
