// ============================================================
// 设置：模型档位 / 大模型接口 / 飞书 / 术语表 / 保留策略 / 磁盘 / 隐私
// ============================================================

function SettingsScreen({ platform }) {
  const app = useApp();
  const s = app.settings;
  const [dl, setDl] = React.useState(null); // {key, pct, done}
  const [newTerm, setNewTerm] = React.useState("");

  // 档位切换下载模拟
  React.useEffect(() => {
    if (!dl || dl.done) return;
    const id = setInterval(() => {
      setDl((p) => {
        if (!p) return p;
        const pct = Math.min(100, p.pct + Math.random() * 6 + 2);
        return pct >= 100 ? { ...p, pct: 100, done: true } : { ...p, pct };
      });
    }, 280);
    return () => clearInterval(id);
  }, [dl && !dl.done]);

  React.useEffect(() => {
    if (dl && dl.done) {
      const t = DATA.TIERS.find((x) => x.key === dl.key);
      app.setSettings({ tier: dl.key });
      app.toast("模型档位已切换", `${t.name} 已就绪 · 旧档已自动删除（演示）`);
      const tid = setTimeout(() => setDl(null), 1800);
      return () => clearTimeout(tid);
    }
  }, [dl && dl.done]);

  const tierMB = { low: 82, mid: 420, high: 1024 };
  const set = (patch) => app.setSettings(patch);

  return (
    <div className="screen" data-screen-label="设置">
      <div className="screen-head">
        <h2>设置</h2>
        {app.showDemo && <span className="demo-tag">演示数据</span>}
      </div>

      {/* —— 模型档位 —— */}
      <div className="set-sec">
        <h3><Ic name="cpu" size={14} /> 转写模型 · 本机运行</h3>
        <div className="set-card">
          <div className="set-stack">
            <div className="envline" style={{ margin: 0 }}>
              <span className="e"><Ic name="check" size={12} /> 内存 16 GB · 充足</span>
              <span className="e"><Ic name="check" size={12} /> 剩余空间 312 GB · 足够安装任意档位</span>
            </div>
          </div>
          <div className="set-stack">
            <div className="tiers" style={{ margin: 0 }}>
              {DATA.TIERS.map((t) => {
                const current = s.tier === t.key;
                const busy = dl && dl.key === t.key && !dl.done;
                return (
                  <div key={t.key} className={"tier " + (current ? "current" : "")} style={{ cursor: "default" }}>
                    <span className="tname">
                      {t.name}
                      {current && <span className="tmark">当前</span>}
                      {t.rec && !current && <span className="tmark rec-tag">推荐</span>}
                    </span>
                    <span className="tsize">{t.size}</span>
                    <ul>{t.points.map((p, i) => <li key={i}><Ic name="check" size={11} />{p}</li>)}</ul>
                    {!current && !dl && (
                      <button className="btn sm" style={{ marginTop: 10 }} onClick={() => setDl({ key: t.key, pct: 0 })}>
                        <Ic name="download" size={12} /> 下载并切换
                      </button>
                    )}
                    {busy && (
                      <div style={{ marginTop: 10 }}>
                        <div className="dl-line" style={{ marginBottom: 5 }}>
                          <span>下载中 · 新档就绪前继续用当前档转写</span>
                          <span className="mono">{Math.round(tierMB[t.key] * dl.pct / 100)}/{tierMB[t.key]} MB</span>
                        </div>
                        <div className="dl-bar"><i style={{ width: dl.pct + "%" }}></i></div>
                      </div>
                    )}
                    {dl && dl.done && dl.key === t.key && (
                      <div style={{ marginTop: 10, color: "var(--jade)", fontSize: 11.5 }}>
                        <Ic name="check" size={12} /> 已就绪 · 旧档已删除
                      </div>
                    )}
                  </div>
                );
              })}
            </div>
            <p style={{ color: "var(--ink3)", fontSize: 11, margin: "10px 0 0" }}>
              体积与速度为演示数值；能力描述仅引用上游公开说法。下载自动选择更快的源（GitHub / hf-mirror），支持断点续传与 sha256 校验。
            </p>
          </div>
        </div>
      </div>

      {/* —— 大模型接口 —— */}
      <div className="set-sec">
        <h3><Ic name="cloud" size={14} /> 大模型接口 · 仅总结时使用</h3>
        <div className="set-card">
          <div className="set-row">
            <div className="lab">接口地址<span className="d">Anthropic Messages 协议兼容端点</span></div>
            <input type="text" value={s.llm.endpoint} style={{ width: 240 }}
              onChange={(e) => set({ llm: { ...s.llm, endpoint: e.target.value } })} />
          </div>
          <div className="set-row">
            <div className="lab">模型<span className="d">总结请求将使用此模型</span></div>
            <input type="text" value={s.llm.model} style={{ width: 240 }}
              onChange={(e) => set({ llm: { ...s.llm, model: e.target.value } })} />
          </div>
          <div className="set-row">
            <div className="lab">API 密钥<span className="d">存放在系统安全存储（{platform === "phone" ? "Android Keystore" : "macOS 钥匙串"}），不进数据库</span></div>
            <span className="val mono">sk-••••••••••••••</span>
            <button className="btn sm" onClick={() => app.toast("密钥已更新（演示）", "新密钥已写入系统安全存储")}>更换</button>
          </div>
          <div className="set-row">
            <div className="lab">连接测试<span className="d">发送一条最小请求验证连通性</span></div>
            <button className="btn sm" onClick={() => app.toast("连接成功（演示）", `${s.llm.model} @ ${s.llm.endpoint.replace(/^https?:\/\//, "")}`)}>
              测试连接
            </button>
          </div>
        </div>
      </div>

      {/* —— 飞书 —— */}
      <div className="set-sec">
        <h3><Ic name="send" size={14} /> 飞书云文档 · 可选</h3>
        <div className="set-card">
          <div className="set-row">
            <div className="lab">发布总结到飞书<span className="d">总结生成后可一键写入云文档并通知接收人</span></div>
            <Toggle on={s.feishuOn} onChange={(v) => set({ feishuOn: v })} />
          </div>
          {s.feishuOn && (
            <React.Fragment>
              <div className="set-row">
                <div className="lab">应用凭据<span className="d">App ID / Secret 存放在系统安全存储</span></div>
                <span className="val mono">cli_••••••••••</span>
              </div>
              <div className="set-row">
                <div className="lab">通知接收人<span className="d">发布后向此人发送消息附文档链接</span></div>
                <span className="val">张敏（演示）</span>
              </div>
              <div className="set-row">
                <div className="lab" style={{ color: "var(--ink3)", fontSize: 12 }}>飞书真实联调尚未完成，以上为演示状态。</div>
              </div>
            </React.Fragment>
          )}
        </div>
      </div>

      {/* —— 术语表 —— */}
      <div className="set-sec">
        <h3><Ic name="book" size={14} /> 术语表 · 随文字稿一并发送</h3>
        <div className="set-card">
          <div className="set-stack">
            <div className="gloss">
              {s.glossary.map((g, i) => (
                <span key={g.term + i} className="gterm">
                  <b>{g.term}</b>
                  {g.note && <span className="note">{g.note}</span>}
                  <button onClick={() => set({ glossary: s.glossary.filter((_, j) => j !== i) })} aria-label={"删除 " + g.term}>
                    <Ic name="x" size={11} />
                  </button>
                </span>
              ))}
            </div>
            <div className="gloss-add">
              <input value={newTerm} placeholder="添加术语，如：晋中文旅" onChange={(e) => setNewTerm(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === "Enter" && newTerm.trim()) {
                    set({ glossary: [...s.glossary, { term: newTerm.trim(), note: "" }] });
                    setNewTerm("");
                  }
                }} />
              <button className="btn sm" disabled={!newTerm.trim()} onClick={() => {
                set({ glossary: [...s.glossary, { term: newTerm.trim(), note: "" }] });
                setNewTerm("");
              }}><Ic name="plus" size={12} /> 添加</button>
            </div>
            <p style={{ color: "var(--ink3)", fontSize: 11, margin: "8px 0 0" }}>
              用于纠正专有名词的转写与总结；高档模型还会在转写时直接把术语作为热词。
            </p>
          </div>
        </div>
      </div>

      {/* —— 保留策略 —— */}
      <div className="set-sec">
        <h3><Ic name="clock" size={14} /> 保留策略</h3>
        <div className="set-card">
          <div className="set-row">
            <div className="lab">原始音频<span className="d">到期自动清理，不影响文字稿</span></div>
            <Stepper value={s.retention.raw} unit="天" step={15} min={7} max={365}
              onChange={(v) => set({ retention: { ...s.retention, raw: v } })} />
          </div>
          <div className="set-row">
            <div className="lab">降噪音频<span className="d">供回放使用，占空间较大</span></div>
            <Stepper value={s.retention.denoised} unit="天" step={15} min={7} max={365}
              onChange={(v) => set({ retention: { ...s.retention, denoised: v } })} />
          </div>
          <div className="set-row">
            <div className="lab">最近删除保留<span className="d">到期后连文字带音频彻底删除</span></div>
            <Stepper value={s.retention.trash} unit="天" step={5} min={1} max={90}
              onChange={(v) => set({ retention: { ...s.retention, trash: v } })} />
          </div>
          <div className="set-row">
            <div className="lab" style={{ color: "var(--jade)", fontSize: 12 }}>
              <Ic name="check" size={13} /> 文字稿与总结永久保留——长期价值在可检索的文字，不在音频。
            </div>
          </div>
        </div>
      </div>

      {/* —— 磁盘空间 —— */}
      <div className="set-sec">
        <h3><Ic name="disk" size={14} /> 磁盘空间保护</h3>
        <div className="set-card">
          <div className="set-row">
            <div className="lab">暂停监听阈值<span className="d">剩余空间低于该值时暂停监听并说明原因</span></div>
            <Stepper value={s.diskGB} unit="GB" step={0.5} min={1} max={10}
              onChange={(v) => set({ diskGB: v })} />
          </div>
          <div className="set-row">
            <div className="lab">当前剩余<span className="d">每次开始监听与开新片段前都会检查</span></div>
            <span className="val mono">{DATA.MISC.diskFree}</span>
          </div>
        </div>
      </div>

      {/* —— 自动后处理 —— */}
      <div className="set-sec">
        <h3><Ic name="layers" size={14} /> 自动后处理</h3>
        <div className="set-card">
          <div className="set-row">
            <div className="lab">仅充电时执行<span className="d">说话人区分与意义判定延后到充电时进行，默认关闭</span></div>
            <Toggle on={s.chargeOnly} onChange={(v) => set({ chargeOnly: v })} />
          </div>
          <div className="set-row">
            <div className="lab" style={{ color: "var(--ink3)", fontSize: 12 }}>
              实时转写属于录制本身，不受此限制；「立即处理」也不受此限制。
            </div>
          </div>
          {platform === "phone" && (
            <div className="set-row">
              <div className="lab">电池优化<span className="d">部分系统需要手动把应用加入白名单，录音才不会被冻结</span></div>
              <span className="val" style={{ color: "var(--jade)" }}><Ic name="check" size={13} /> 已在白名单</span>
            </div>
          )}
        </div>
      </div>

      {/* —— 隐私 —— */}
      <div className="set-sec">
        <h3><Ic name="shield" size={14} /> 隐私 · 一直在你眼前</h3>
        <div className="set-card">
          <div className="set-stack">
            <PrivacyFlow compact={platform === "phone"} />
            <div style={{ display: "flex", alignItems: "center", gap: 10, marginTop: 6, flexWrap: "wrap" }}>
              <button className="btn sm quiet" onClick={app.restartOnboarding}>
                <Ic name="restore" size={12} /> 重看首启隐私说明
              </button>
              <span style={{ color: "var(--ink3)", fontSize: 11.5 }}>判定是否正事时，同样只发送文字。</span>
            </div>
          </div>
        </div>
      </div>

      {/* —— 通用 —— */}
      <div className="set-sec">
        <h3><Ic name="gear" size={14} /> 通用</h3>
        <div className="set-card">
          <div className="set-row">
            <div className="lab">语言<span className="d">界面中英双语，中文为主</span></div>
            <span className="val">中文
              <button className="btn sm quiet" onClick={() => app.toast("English 界面（演示）", "正式版提供完整英文界面")}>切换</button>
            </span>
          </div>
          <div className="set-row">
            <div className="lab">开机自启<span className="d">启动后常驻{platform === "phone" ? "通知栏" : "菜单栏"}，安静运行</span></div>
            <Toggle on={s.autoStart} onChange={(v) => set({ autoStart: v })} />
          </div>
          {platform !== "phone" && (
            <div className="set-row">
              <div className="lab">关闭主窗口时<span className="d">录音都在后台继续，不会中断</span></div>
              <span className="val">
                <button className={"btn sm " + (s.closeAction === "hide" ? "" : "quiet")} onClick={() => set({ closeAction: "hide" })}>隐藏到菜单栏</button>
                <button className={"btn sm " + (s.closeAction === "quit" ? "" : "quiet")} onClick={() => set({ closeAction: "quit" })}>退出应用</button>
              </span>
            </div>
          )}
          <div className="set-row">
            <div className="lab">应用名称<span className="d">产品名尚未最终确定，可在右上「风格」面板切换预览</span></div>
            <span className="val serif">{app.appName}</span>
          </div>
        </div>
      </div>
    </div>
  );
}

Object.assign(window, { SettingsScreen });
