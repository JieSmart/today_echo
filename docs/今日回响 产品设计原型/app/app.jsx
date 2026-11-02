// ============================================================
// 应用根：全局状态 / 实时转写 / 总结流程 / 场景演练 / Tweaks
// ============================================================

const SCENARIOS = { "常规": "normal", "降噪未就绪": "denoise", "磁盘空间不足": "disk", "无可总结片段": "empty" };
const THEMES = { "灯下誊写": "lamp", "月浸靛青": "moon" };

function Toasts({ toasts }) {
  return (
    <div className="toasts">
      {toasts.map((t) => (
        <div className="toast" key={t.id}>
          <span className="ti"><Wave variant="live" bars={4} /></span>
          <div>
            <b>{t.title}</b>
            <span>{t.body}</span>
          </div>
        </div>
      ))}
    </div>
  );
}

function Root() {
  const [t, setTweak] = useTweaks(window.TWEAK_DEFAULTS);

  const appName = t.appName || "今日回响";
  const scenario = SCENARIOS[t.scenario] || "normal";
  const showDemo = t.showDemoTag !== false;

  // 主题换肤：金「灯下誊写」为默认，可在风格面板切换「月浸靛青」
  React.useEffect(() => {
    document.documentElement.setAttribute("data-theme", THEMES[t.theme] || "lamp");
  }, [t.theme]);

  const [onboarded, setOnboarded] = React.useState(true);
  const [screen, goScreen] = React.useState("today");
  const [clips, setClips] = React.useState(() => DATA.CLIPS.map((c) => ({ ...c })));
  const [listening, setListening] = React.useState(true);
  const [macHidden, setMacHidden] = React.useState(false);
  const [sortTab, setSortTab] = React.useState("pending");
  const [summary, setSummary] = React.useState({ state: "idle", step: 0 });
  const [feishu, setFeishu] = React.useState({ state: "idle" });
  const [toasts, setToasts] = React.useState([]);
  const [form, setForm] = React.useState(() => (window.innerWidth < 1080 ? "phone" : "mac"));
  const [settings, setSettingsRaw] = React.useState({
    tier: "mid",
    llm: { endpoint: "https://llm.example.com/v1", model: "your-model" },
    feishuOn: true,
    glossary: DATA.GLOSSARY0.map((g) => ({ ...g })),
    retention: { raw: 30, denoised: 90, trash: 30 },
    diskGB: 2,
    chargeOnly: false,
    autoStart: true,
    closeAction: "hide",
  });

  // 实时转写：逐字出现（live.line / live.chars）；整段结束后自动收尾进入处理链路
  const [live, setLive] = React.useState({ line: 0, chars: 0, hold: 0 });
  const [liveActive, setLiveActive] = React.useState(true);
  const [liveSecs, setLiveSecs] = React.useState(47);

  React.useEffect(() => {
    const id = setInterval(() => setLiveSecs((s) => s + 1), 1000);
    return () => clearInterval(id);
  }, []);

  React.useEffect(() => {
    if (scenario !== "normal" || !listening || !liveActive) return;
    const id = setInterval(() => {
      setLive((p) => {
        const lines = DATA.LIVE.lines;
        const cur = lines[p.line];
        if (!cur) return { line: 0, chars: 0, hold: 0 };
        if (p.chars < cur.text.length) return { ...p, chars: p.chars + 1 };
        if (p.line === lines.length - 1) {
          // 最后一句说完后持续静音 → 结束本段（裁掉尾部静音）
          if (p.hold < 34) return { ...p, hold: p.hold + 1 };
          return { ...p, hold: -1 }; // 信号：结束
        }
        if (p.hold < 10) return { ...p, hold: p.hold + 1 };
        return { line: p.line + 1, chars: 0, hold: 0 };
      });
    }, 150);
    return () => clearInterval(id);
  }, [scenario, listening, liveActive]);

  // 收尾：hold=-1 时把这段转入处理链路，回到监听
  React.useEffect(() => {
    if (live.hold !== -1 || !liveActive) return;
    const mm = Math.max(1, Math.round(liveSecs / 60));
    const hh = 18, mi = 42 + Math.floor(liveSecs / 60);
    const p2 = (n) => String(n).padStart(2, "0");
    setClips((cs) => [{
      id: "c-live" + liveSecs,
      start: "18:42", end: p2(hh + Math.floor(mi / 60)) + ":" + p2(mi % 60),
      dur: mm + " 分钟", speakers: DATA.LIVE.speakers,
      title: DATA.LIVE.title, status: "processing",
      transcript: DATA.LIVE.lines.map((l) => ({ ...l })),
    }, ...cs]);
    setLiveActive(false);
  }, [live.hold]);

  // 静默一段时间后，新的对话开始（演示循环）
  React.useEffect(() => {
    if (liveActive || scenario !== "normal" || !listening) return;
    const id = setTimeout(() => {
      setLive({ line: 0, chars: 0, hold: 0 });
      setLiveActive(true);
    }, 15000);
    return () => clearTimeout(id);
  }, [liveActive, scenario, listening]);

  const setSettings = (patch) => setSettingsRaw((s) => ({ ...s, ...patch }));

  const toast = React.useCallback((title, body) => {
    const id = Date.now() + Math.random();
    setToasts((ts) => [...ts, { id, title, body }]);
    setTimeout(() => setToasts((ts) => ts.filter((x) => x.id !== id)), 4800);
  }, []);

  // —— 片段动作 ——
  const confirmClip = (id) => {
    setClips((cs) => cs.map((c) => (c.id === id ? { ...c, status: "confirmed", note: null } : c)));
    toast("已确认为正事", "这段对话将参与今天的总结");
  };
  const rejectClip = (id) => {
    setClips((cs) => cs.map((c) => (c.id === id
      ? { ...c, status: "trashed", trashLeft: settings.retention.trash, trashTotal: settings.retention.trash, note: null }
      : c)));
    toast("已移入最近删除", `${settings.retention.trash} 天内可恢复，到期彻底删除`);
  };
  const recoverClip = (id) => {
    setClips((cs) => cs.map((c) => (c.id === id ? { ...c, status: "pending" } : c)));
    toast("已恢复", "片段已回到「待确认」，等待你判定");
  };
  const deleteClipNow = (id) => {
    setClips((cs) => cs.filter((c) => c.id !== id));
    toast("已彻底删除", "这段的文字与音频都已删除");
  };

  // —— 总结流程（只发文字）——
  const startSummary = () => {
    const ok = clips.filter((c) => c.status === "confirmed").length;
    if (scenario === "empty" || ok === 0) {
      toast("今天没有录到对话", "没有可参与总结的文字稿，未调用模型");
      return;
    }
    setSummary({ state: "run", step: 0 });
    setTimeout(() => setSummary((s) => (s.state === "run" ? { ...s, step: 1 } : s)), 1500);
    setTimeout(() => setSummary((s) => (s.state === "run" ? { ...s, step: 2 } : s)), 3300);
    setTimeout(() => {
      setSummary((s) => (s.state === "run" ? { ...s, state: "done", step: 3 } : s));
      toast("今日总结已生成", "已保存到本机 · summaries/2026-10-13.md");
    }, 5400);
  };

  const publishFeishu = () => {
    setFeishu({ state: "run" });
    setTimeout(() => {
      setFeishu({ state: "done" });
      toast("已发布到飞书云文档", "《2026-10-13 今日回响》· 已通知 张敏（演示）");
    }, 2200);
  };

  const go = (s) => { goScreen(s); setMacHidden(false); };
  const restartOnboarding = () => { setOnboarded(false); setSummary({ state: "idle", step: 0 }); };
  const finishOnboarding = () => { setOnboarded(true); goScreen("today"); toast("一切就绪", "已在后台安静监听 · 检测到人声才会开始录"); };

  const app = {
    appName, scenario, showDemo,
    screen, go, sortTab, setSortTab,
    clips, confirmClip, rejectClip, recoverClip, deleteClipNow,
    listening, toggleListening: () => setListening((v) => !v),
    live, liveSecs, liveActive,
    onboarded, restartOnboarding, finishOnboarding,
    summary, setSummary, startSummary,
    feishu, publishFeishu,
    settings, setSettings,
    toasts, toast,
    macHidden, setMacHidden,
    platform: "mac",
  };

  return (
    <AppCtx.Provider value={app}>
    <div className="page">
      <header className="demobar">
        <span className="brand">
          <span className="glyph"><Wave bars={5} /></span>
          <span>
            <b>{appName}</b><br />
            <span>全天录音 · 可交互设计原型</span>
          </span>
        </span>
        <span className="demo-badge">演示数据 · 对话与数值均为虚构</span>
        <span className="spacer"></span>
        <span className="seg">
          {[["mac", "macOS 桌面"], ["phone", "Android 手机"], ["both", "并排对比"]].map(([k, label]) => (
            <button key={k} className={form === k ? "on" : ""} onClick={() => setForm(k)}>{label}</button>
          ))}
        </span>
        <button className="btn sm" onClick={restartOnboarding}>
          <Ic name="restore" size={12} /> 首启引导
        </button>
        <span className="hint">右上「风格」可切换主题、应用名与场景演练</span>
      </header>

      <main className="stage">
        {form !== "phone" && (
          <div>
            <div className="stage-label">macOS · 菜单栏 + 主窗口</div>
            <MacDesk />
          </div>
        )}
        {form !== "mac" && (
          <div>
            <div className="stage-label">Android · 前台服务常驻</div>
            <PhoneShell />
          </div>
        )}
      </main>

      <footer className="pagefoot">
        今日回响（候选名「闻声」）· 设计原型 · 音频不出本机，只有文字发给大模型 · 演示数据
      </footer>

      <Toasts toasts={toasts} />

      <TweaksPanel>
        <TweakSection label="主题" />
        <TweakRadio label="主色调" value={t.theme || "灯下誊写"} options={["灯下誊写", "月浸靛青"]}
          onChange={(v) => setTweak("theme", v)} />
        <TweakSection label="应用身份" />
        <TweakRadio label="产品名" value={t.appName} options={["今日回响", "闻声"]}
          onChange={(v) => setTweak("appName", v)} />
        <TweakSection label="场景演练" />
        <TweakSelect label="演示场景" value={t.scenario}
          options={["常规", "降噪未就绪", "磁盘空间不足", "无可总结片段"]}
          onChange={(v) => setTweak("scenario", v)} />
        <TweakSection label="标注" />
        <TweakToggle label="演示数据标注" value={t.showDemoTag !== false}
          onChange={(v) => setTweak("showDemoTag", v)} />
      </TweaksPanel>
    </div>
    </AppCtx.Provider>
  );
}

ReactDOM.createRoot(document.getElementById("root")).render(<Root />);
Object.assign(window, { Root });
