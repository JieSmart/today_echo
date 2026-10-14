// ============================================================
// 设备外壳：macOS（菜单栏 + 主窗口） / Android（前台服务 + 底部导航）
// ============================================================

const NAV = [
  { key: "today", label: "今天", icon: "mic" },
  { key: "sort", label: "归置", icon: "layers" },
  { key: "search", label: "搜索", icon: "search" },
  { key: "summary", label: "总结", icon: "feather" },
  { key: "settings", label: "设置", icon: "gear" },
];

function StatusBarIcon() {
  return (
    <React.Fragment>
      <svg width="15" height="15" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.3" strokeLinecap="round">
        <path d="M2 5.5C3.3 4.2 5 3.5 6.8 3.5M2 8.2c1.2-1.1 2.6-1.8 4.1-2M10 5.5c1.5.5 2.8 1.4 3.8 2.7" />
        <circle cx="8" cy="10.5" r="1.4" fill="currentColor" stroke="none" />
        <path d="M6.2 8.9c1-.9 2.5-.9 3.6 0M5 7.6c1.7-1.5 4.3-1.5 6 0" />
      </svg>
      <svg width="24" height="12" viewBox="0 0 26 13" fill="none">
        <rect x="0.7" y="0.7" width="21" height="11.6" rx="3" stroke="currentColor" strokeOpacity="0.5" strokeWidth="1.1" />
        <rect x="2.4" y="2.4" width="14.5" height="8.2" rx="1.8" fill="currentColor" />
        <path d="M23.6 4.4v4.2c1.1-.4 1.7-1.1 1.7-2.1s-.6-1.7-1.7-2.1Z" fill="currentColor" fillOpacity="0.5" />
      </svg>
    </React.Fragment>
  );
}

function currentScreen(app) {
  switch (app.screen) {
    case "sort": return <SortScreen platform={app.platform} />;
    case "search": return <SearchScreen platform={app.platform} />;
    case "summary": return <SummaryScreen platform={app.platform} />;
    case "settings": return <SettingsScreen platform={app.platform} />;
    default: return <TodayScreen platform={app.platform} />;
  }
}

// —— macOS ——
function MacDesk() {
  const app = useApp();
  app.platform = "mac";
  const [menuOpen, setMenuOpen] = React.useState(false);
  const liveOn = app.scenario === "normal" && app.listening;
  const recording = liveOn && app.liveActive;

  const mbStatus =
    app.scenario === "denoise" ? { text: "降噪就绪中", cls: "pill prep", icon: <Spinner /> } :
    app.scenario === "disk" ? { text: "已暂停", cls: "pill paused", icon: <Ic name="pause" size={11} /> } :
    recording ? { text: "录制中", cls: "pill rec", icon: <Wave variant="live" bars={4} /> } :
    liveOn ? { text: "监听中", cls: "pill listen", icon: <Wave bars={4} /> } :
    { text: "已暂停", cls: "pill paused", icon: <Ic name="pause" size={11} /> };

  const pendingN = app.clips.filter((c) => c.status === "pending").length;
  const okN = app.clips.filter((c) => c.status === "confirmed").length;

  return (
    <div className={"desk " + (app.macHidden ? "hidden-win" : "")}>
      {/* 菜单栏 */}
      <div className="menubar">
        <span className="mb-item mb-app">
          <span style={{ color: "var(--accent)", display: "flex" }}><Wave variant={liveOn ? "live" : "idle"} bars={4} /></span>
          {app.appName}
        </span>
        {["文件", "编辑", "显示", "窗口", "帮助"].map((m) => <span key={m} className="mb-item">{m}</span>)}
        <span className="mb-status" style={{ color: "var(--ink2)" }} onClick={() => setMenuOpen(!menuOpen)}>
          <Ic name="mic" size={13} /> {mbStatus.text}
          <Ic name="chevron" size={11} />
        </span>
        <span className="mb-item" style={{ display: "flex", gap: 7, alignItems: "center", marginLeft: 2 }}>
          <StatusBarIcon />
        </span>
        <span className="mb-item mono" style={{ fontSize: 12 }}>20:47</span>

        {menuOpen && (
          <div className="mb-drop" onMouseLeave={() => setMenuOpen(false)}>
            <div className="dim" style={{ fontSize: 10.5, padding: "5px 12px 3px", letterSpacing: "0.08em" }}>
              {recording ? "录制中 · 实时转写" : mbStatus.text} · 音频只保存在本机
            </div>
            <button onClick={() => { if (app.scenario === "normal") app.toggleListening(); setMenuOpen(false); }}
              disabled={app.scenario !== "normal"}>
              <Ic name={app.listening ? "pause" : "play"} size={13} />
              {app.listening ? "暂停监听" : "恢复监听"}
            </button>
            <button onClick={() => { app.go("summary"); app.setMacHidden(false); setMenuOpen(false); }}>
              <Ic name="feather" size={13} /> 总结今天{okN ? `（${okN} 段正事）` : ""}
            </button>
            <button onClick={() => { app.setMacHidden(false); setMenuOpen(false); }}>
              <Ic name="mic" size={13} /> 打开主窗口
            </button>
            <button onClick={() => { app.setMacHidden(true); setMenuOpen(false); }}>
              <Ic name="x" size={13} /> 隐藏主窗口（录音继续）
            </button>
            <div className="sep"></div>
            <button className="dim" onClick={() => { app.toast("演示环境（演示）", "这里只是设计原型，不能真的退出"); setMenuOpen(false); }}>
              <Ic name="x" size={13} /> 退出{app.appName}
            </button>
          </div>
        )}
      </div>

      {/* 主窗口 */}
      <div className="macwin" data-screen-label="macOS 主窗口">
        {!app.onboarded ? (
          <div className="macwin-main">
            <div className="macwin-body" style={{ overflowY: "auto" }}>
              <OnboardingScreen platform="mac" />
            </div>
          </div>
        ) : (
          <React.Fragment>
            <div className="macwin-side">
              <div className="tl-row">
                <MacTrafficLights />
                <span style={{ marginLeft: "auto", color: "var(--ink3)", fontSize: 11 }}>
                  {app.listening ? "监听中" : "已暂停"}
                </span>
              </div>
              <div className="side-nav">
                {NAV.map((n) => (
                  <button key={n.key} className={app.screen === n.key ? "on" : ""} onClick={() => app.go(n.key)}>
                    <Ic name={n.icon} size={15} />
                    {n.label}
                    {n.key === "sort" && pendingN > 0 && <span className="nbadge">{pendingN}</span>}
                    {n.key === "summary" && okN > 0 && app.summary.state === "idle" && <span className="nbadge">{okN}</span>}
                  </button>
                ))}
              </div>
              <div className="side-foot">
                <div className="pf">
                  <Ic name="lock" size={13} />
                  <span>录音与转写都在本机完成，音频永不离开这台设备。</span>
                </div>
              </div>
            </div>
            <div className="macwin-main">
              <div className="macwin-body">{currentScreen(app)}</div>
            </div>
          </React.Fragment>
        )}
      </div>

      {/* 关窗 → 隐藏到菜单栏 */}
      <div className="desk-closed">
        主窗口已隐藏到菜单栏，录音在后台继续。
        <br />
        <button className="reopen" onClick={() => app.setMacHidden(false)}>
          <Ic name="mic" size={12} style={{ marginRight: 6, verticalAlign: -2 }} />从菜单栏打开主窗口
        </button>
      </div>
    </div>
  );
}

// —— Android ——
function PhoneShell() {
  const app = useApp();
  app.platform = "phone";
  const liveOn = app.scenario === "normal" && app.listening;
  const recording = liveOn && app.liveActive;

  const svc =
    app.scenario === "denoise" ? { title: "降噪引擎就绪中", body: "就绪前不会开始录音" } :
    app.scenario === "disk" ? { title: "监听已暂停", body: "剩余空间低于阈值 · 点击查看" } :
    recording ? { title: "正在录制", body: "实时转写中 · 静音 3 分钟自动结束" } :
    liveOn ? { title: "正在监听", body: "检测到人声自动开始录音" } :
    { title: "监听已暂停", body: "点击恢复" };

  const pill =
    app.scenario === "denoise" ? { cls: "prep", icon: <Spinner />, text: "降噪就绪中" } :
    app.scenario === "disk" ? { cls: "paused off", icon: <Ic name="pause" size={10} />, text: "已暂停" } :
    recording ? { cls: "rec", icon: <Wave variant="live" bars={4} />, text: "录制中" } :
    app.listening ? { cls: "listen", icon: <Wave bars={4} />, text: "监听中" } :
    { cls: "paused off", icon: <Ic name="pause" size={10} />, text: "已暂停" };

  return (
    <div className="phone" data-screen-label="Android 手机">
      <div className="phone-screen">
        <div className="p-sbar">
          <span className="mono">20:47</span>
          <span className="p-punch"></span>
          <span className="right" style={{ color: "var(--ink2)" }}>
            {liveOn && <span className="rec-dot" title="录音中"></span>}
            <StatusBarIcon />
          </span>
        </div>

        {!app.onboarded ? (
          <div className="p-body" style={{ overflowY: "auto" }}>
            <OnboardingScreen platform="phone" />
          </div>
        ) : (
          <React.Fragment>
            <div className="p-appbar">
              <span className="ttl">{app.appName}</span>
              <span className={"sub pill " + pill.cls} style={{ fontSize: 10.5, padding: "2px 9px" }}>
                {pill.icon}{pill.text}
              </span>
            </div>
            <div className="svc-note" style={{ marginTop: 4 }}>
              <span className="nicon"><Ic name="mic" size={15} /></span>
              <div className="ntxt">
                <b>{svc.title}</b>
                <span>{svc.body}</span>
                <span className="cap">{app.appName} · 前台服务常驻通知（演示）</span>
              </div>
            </div>
            <div className="p-body">{currentScreen(app)}</div>
            <div className="p-nav">
              {NAV.filter((n) => n.key !== "summary").map((n) => (
                <button key={n.key} className={app.screen === n.key ? "on" : ""} onClick={() => app.go(n.key)}>
                  <Ic name={n.icon} size={19} />
                  {n.label}
                </button>
              ))}
            </div>
          </React.Fragment>
        )}
      </div>
    </div>
  );
}

Object.assign(window, { MacDesk, PhoneShell });
