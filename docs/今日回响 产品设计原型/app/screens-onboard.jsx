// ============================================================
// 首次启动引导：隐私说明 → 授权 → 模型下载
// ============================================================

function OnboardingScreen({ platform }) {
  const app = useApp();
  const [step, setStep] = React.useState(0); // 0 / 1 / 2
  const [perm, setPerm] = React.useState({ mic: false, notif: false });
  const [tierKey, setTierKey] = React.useState("mid");
  const [dl, setDl] = React.useState(null); // {pct} | {done:true}
  const phone = platform === "phone";
  const tier = DATA.TIERS.find((t) => t.key === tierKey);

  const tierSizeMB = { low: 82, mid: 420, high: 1024 }[tierKey];

  // 下载模拟：真实呈现数值（已下载 / 总量 / 速度），演示数据
  React.useEffect(() => {
    if (!dl || dl.done) return;
    const id = setInterval(() => {
      setDl((p) => {
        if (!p) return p;
        const pct = Math.min(100, p.pct + Math.random() * 7 + 2);
        return pct >= 100 ? { pct: 100, done: true } : { pct };
      });
    }, 260);
    return () => clearInterval(id);
  }, [dl && !dl.done]);

  const startDl = () => setDl({ pct: 0 });

  const STEPS = ["隐私说明", "授权", "模型下载"];

  return (
    <div className="onboard" data-screen-label="首启引导">
      {/* 步骤指示 */}
      <div className="ob-steps">
        {STEPS.map((s, i) => (
          <React.Fragment key={s}>
            {i > 0 && <span className="bar"></span>}
            <span className={"s " + (i === step ? "on" : i < step ? "done" : "")}>
              <b>{i < step ? "✓" : i + 1}</b>
              {s}
            </span>
          </React.Fragment>
        ))}
        <span className="bar" style={{ flex: 0.4 }}></span>
        <span className="demo-tag">演示数据</span>
      </div>

      <div className="ob-body" key={step}>
        {step === 0 && (
          <React.Fragment>
            <h1>{app.appName}</h1>
            <p className="lead">一天的声音，在夜里回响成文字。它安安静静地听，只把正事留给你。</p>
            <PrivacyFlow compact={phone} />
            <p className="lead" style={{ marginTop: 16 }}>
              被判定「不是正事」的片段不会凭空消失——先进「最近删除」，30 天内随时可反悔。
              文字稿与总结永久保留，音频按你的保留策略到期自动清理。
            </p>
            <div className="ob-foot">
              <span className="skip" style={{ color: "var(--ink3)" }}>接下来需要 2 分钟</span>
              <span className="spacer"></span>
              <button className="btn primary" onClick={() => setStep(1)}>
                我知道了，继续 <Ic name="arrow" size={13} />
              </button>
            </div>
          </React.Fragment>
        )}

        {step === 1 && (
          <React.Fragment>
            <h1>两项授权</h1>
            <p className="lead">只申请必要的权限，随时可以在系统设置里收回。</p>
            <div style={{ marginTop: 18 }}>
              <div className="perm-row">
                <span className="pi"><Ic name="mic" size={16} /></span>
                <div className="pl">
                  <b>麦克风</b>
                  <span>用于监听人声。检测到说话才开始录，之前 5 秒也会补上</span>
                </div>
                <button
                  className={"btn sm " + (perm.mic ? "jade" : "primary")}
                  onClick={() => setPerm((p) => ({ ...p, mic: true }))}>
                  {perm.mic ? <React.Fragment><Ic name="check" size={12} /> 已授权</React.Fragment> : "授权"}
                </button>
              </div>
              <div className="perm-row">
                <span className="pi"><Ic name="bell" size={16} /></span>
                <div className="pl">
                  <b>通知</b>
                  <span>只在总结生成、需要授权或空间不足时提醒你</span>
                </div>
                <button
                  className={"btn sm " + (perm.notif ? "jade" : "")}
                  onClick={() => setPerm((p) => ({ ...p, notif: true }))}>
                  {perm.notif ? <React.Fragment><Ic name="check" size={12} /> 已授权</React.Fragment> : "授权"}
                </button>
              </div>
            </div>
            <p className="lead" style={{ marginTop: 14, fontSize: 12 }}>
              关闭主窗口只会隐藏到菜单栏{phone ? "或通知栏" : ""}，录音不会中断；录音时只阻止系统空闲休眠，屏幕照常熄灭。
            </p>
            <div className="ob-foot">
              <button className="btn quiet" onClick={() => setStep(0)}>上一步</button>
              <span className="spacer"></span>
              <button className="btn primary" disabled={!perm.mic} onClick={() => setStep(2)}>
                继续 <Ic name="arrow" size={13} />
              </button>
            </div>
          </React.Fragment>
        )}

        {step === 2 && (
          <React.Fragment>
            <h1>下载转写模型</h1>
            <p className="lead">转写在本机完成，需要先把模型下载到这台设备。环境检查已完成，为你推荐了合适的档位。</p>
            <div className="envline">
              <span className="e"><Ic name="check" size={12} /> 内存 16 GB · 充足</span>
              <span className="e"><Ic name="check" size={12} /> 剩余空间 312 GB · 充足</span>
              <span className="e"><Ic name="check" size={12} /> 已自动选择更快的下载源 hf-mirror</span>
            </div>

            <div className="tiers" style={{ marginTop: 10 }}>
              {DATA.TIERS.map((t) => (
                <button key={t.key}
                  className={"tier " + (tierKey === t.key ? "current" : "")}
                  onClick={() => { setTierKey(t.key); setDl(null); }}>
                  <span className="tname">
                    {t.name}
                    {t.rec && <span className="tmark rec-tag">推荐</span>}
                  </span>
                  <span className="tsize">{t.size}</span>
                  <ul>
                    {t.points.map((p, i) => <li key={i}><Ic name="check" size={11} />{p}</li>)}
                  </ul>
                </button>
              ))}
            </div>
            <p className="lead" style={{ marginTop: 10, fontSize: 11.5, color: "var(--ink3)" }}>
              体积与速度为演示数值；能力描述引用上游公开说法，不做自行评测。
            </p>

            {dl && !dl.done && (
              <div className="dl-wrap" style={{ marginTop: 12 }}>
                <div className="dl-line">
                  <span>正在下载 {tier.name}（支持断点续传）</span>
                  <span className="mono">{Math.round(tierSizeMB * dl.pct / 100)} / {tierSizeMB} MB</span>
                </div>
                <div className="dl-bar"><i style={{ width: dl.pct + "%" }}></i></div>
                <div className="dl-line" style={{ marginTop: 6 }}>
                  <span>12.4 MB/s · 剩余 {Math.max(1, Math.round((100 - dl.pct) / 8))} 秒</span>
                  <span>{Math.round(dl.pct)}%</span>
                </div>
              </div>
            )}
            {dl && dl.done && (
              <div className="dl-wrap" style={{ marginTop: 12 }}>
                <div className="dl-line" style={{ marginBottom: 0 }}>
                  <span style={{ color: "var(--jade)" }}><Ic name="check" size={12} /> 下载完成 · sha256 校验通过 · 已原子落盘</span>
                  <span className="mono">{tierSizeMB} MB</span>
                </div>
              </div>
            )}

            <div className="ob-foot">
              <button className="btn quiet" onClick={() => setStep(1)}>上一步</button>
              <span className="spacer"></span>
              {!dl || !dl.done ? (
                <button className="btn primary" onClick={startDl} disabled={!!dl}>
                  {dl ? <React.Fragment><Spinner /> 正在下载…</React.Fragment> : <React.Fragment><Ic name="download" size={13} /> 下载并安装</React.Fragment>}
                </button>
              ) : (
                <button className="btn primary" onClick={app.finishOnboarding}>
                  进入「今天」 <Ic name="arrow" size={13} />
                </button>
              )}
            </div>
          </React.Fragment>
        )}
      </div>
    </div>
  );
}

Object.assign(window, { OnboardingScreen });
