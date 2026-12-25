(() => {
  'use strict';

  const STORAGE_KEY = 'dystudio.liquidGlassPrototype.v3';

  const DEFAULT_THEME = {
    lightMode: false,
    accentColor: '#10B981',
    bgColor: '#0D0F16',
    textPrimary: '#F8FAFC',
    textSecondary: '#94A3B8',
    glassAlpha: 0.075,
    glassBlur: 18,
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'PingFang SC', 'Helvetica Neue', sans-serif",
    primaryFontSize: 15,
    secondaryFontSize: 11.8,
    insetMargin: 14,
    cardRadius: 22,
    cellPadY: 12,
    dockRadius: 30,
  };

  const DEFAULT_STATE = {
    activeTab: 'common', // common | beauty | video | social | system
    glassOn: false,
    glassPreset: 0, // 0露珠清透 1曜影电影 2棱镜透镜 3空间云
    glassClarity: 78,
    topBarAlpha: 1.0,
    hasWallpaper: false,

    profileMimicEnabled: false,
    profileMimicShowClone: true,
    profileMimicPullReset: true,
    profileMimic: {
      nickname: '', uniqueId: '', signature: '', ipLocation: '',
      totalFavorited: '', followingCount: '', followerCount: '', awemeCount: '',
      customVerify: '', verificationType: 0, fansClubName: '', fansClubLevel: 0,
    },

    localGiftEnabled: false,
    localGiftBalance: 9999999,
    localGiftWealthOn: false,
    localGiftWealthLevel: 75,

    filterAds: true,
    filterLive: false,
    filterShop: false,
    pureMode: false,
    hidePlusTab: false,
    hideRightRail: false,
    blockUpdate: true,

    autoNext: false,
    alwaysProgress: true,
    pauseOnComment: false,
    defaultSpeed: 1.0,
    longPressSpeed: 2.0,
    confirmLike: false,
    confirmFollow: false,

    noWatermark: true,
    oneTapVideo: true,

    antiRecall: true,
    commentImgSave: true,
    hideTyping: false,
    blockReadReceipt: false,

    powerSave: false,
    showFloatingBall: false,
    threeFingerTap: true,
    updaterAutoCheck: false,
    updaterURL: 'https://YOUR_SERVER_DOMAIN/dystudio/version.json',
  };

  const GLASS_PRESETS = [
    { name: '露珠清透', alpha: 0.075, blur: 18 },
    { name: '曜影电影', alpha: 0.05, blur: 26 },
    { name: '棱镜透镜', alpha: 0.12, blur: 14 },
    { name: '空间云', alpha: 0.095, blur: 22 },
  ];

  let theme = { ...DEFAULT_THEME };
  let state = structuredClone(DEFAULT_STATE);
  let subRoute = null; // null 表示在 5-Tab 根控制台
  let searchQuery = '';
  let toastTimer = null;

  // ---- SVG 图标库 ----
  const ICONS = {
    drop: '<path d="M12 2.5C12 2.5 5.5 10 5.5 14.5a6.5 6.5 0 0 0 13 0C18.5 10 12 2.5 12 2.5z"/>',
    person: '<rect x="3" y="4" width="18" height="16" rx="3"/><circle cx="12" cy="10" r="2.5"/><path d="M7 17c1-2.5 3-3.5 5-3.5s4 1 5 3.5"/>',
    gift: '<rect x="3" y="8" width="18" height="5" rx="1"/><path d="M5 13v7h14v-7M12 8v12M12 8c-2 0-4-1-4-3a2 2 0 0 1 4 0 2 2 0 0 1 4 0c0 2-2 3-4 3z"/>',
    shield: '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"/>',
    frame: '<path d="M4 9V6a2 2 0 0 1 2-2h3M20 9V6a2 2 0 0 0-2-2h-3M4 15v3a2 2 0 0 0 2 2h3M20 15v3a2 2 0 0 1-2 2h-3"/>',
    download: '<circle cx="12" cy="12" r="9"/><path d="M12 7v8m-3.5-3.5L12 15l3.5-3.5"/>',
    check: '<circle cx="12" cy="12" r="9"/><path d="M8.5 12.5l2.3 2.3 4.7-5"/>',
    battery: '<rect x="2.5" y="7" width="17" height="10" rx="2"/><path d="M21 10v4M10 10l-1.5 2h3L10 14"/>',
    reset: '<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/>',
    palette: '<path d="M12 3a9 9 0 1 0 0 18c1.5 0 2-1 1.5-2s-.5-2 1-2H17a4 4 0 0 0 4-4c0-5-4-10-9-10z"/>',
    image: '<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="8.5" cy="9" r="1.5"/><path d="M21 16l-5-5-6 6-3-3-4 4"/>',
    sliders: '<path d="M4 7h16M4 12h16M4 17h16"/><circle cx="9" cy="7" r="2" fill="currentColor"/><circle cx="15" cy="12" r="2" fill="currentColor"/>',
    layout: '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M3 9h18M9 9v11"/>',
    bolt: '<circle cx="12" cy="12" r="9"/><path d="M13 6l-4 7h4l-1 5 4-7h-4z"/>',
    crown: '<path d="M3 8l4 4 5-7 5 7 4-4-2 11H5z"/>',
    mask: '<path d="M4 6h16v6a8 8 0 0 1-16 0V6z"/><circle cx="9" cy="11" r="1"/><circle cx="15" cy="11" r="1"/>',
    hand: '<path d="M9 11V5a1.5 1.5 0 0 1 3 0v5m0-1a1.5 1.5 0 0 1 3 0v2m0-1a1.5 1.5 0 0 1 3 0v4a6 6 0 0 1-6 6h-1a6 6 0 0 1-5-3l-2-3a1.5 1.5 0 0 1 2-2l2 2"/>',
    grid: '<circle cx="8" cy="8" r="1.3"/><circle cx="12" cy="8" r="1.3"/><circle cx="16" cy="8" r="1.3"/><circle cx="8" cy="12" r="1.3"/><circle cx="12" cy="12" r="1.3"/><circle cx="16" cy="12" r="1.3"/><circle cx="8" cy="16" r="1.3"/><circle cx="12" cy="16" r="1.3"/><circle cx="16" cy="16" r="1.3"/>',
    stethoscope: '<path d="M6 3v6a4 4 0 0 0 8 0V3M10 13v2a4 4 0 0 0 8 0v-1"/><circle cx="18" cy="12" r="2"/>',
    refresh: '<path d="M20 12a8 8 0 1 1-2.3-5.7M20 4v5h-5"/>',
    drive: '<path d="M7 18a4 4 0 0 1-.5-7.97A5.5 5.5 0 0 1 17 9.5a4 4 0 0 1 0 8.5z"/><path d="M12 12v5m-2-2l2 2 2-2"/>',
    user: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="10" r="3"/><path d="M6.5 18c1.2-2.4 3.2-3.5 5.5-3.5s4.3 1.1 5.5 3.5"/>',
    film: '<rect x="3" y="4" width="18" height="16" rx="2"/><path d="M7 4v16M17 4v16M3 10h4M17 10h4"/>',
    chat: '<path d="M4 6a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H9l-5 4V6z"/>',
  };

  function svg(name, size = 18) {
    const p = ICONS[name] || ICONS.sliders;
    return `<svg viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round">${p}</svg>`;
  }

  // ---- 存储 ----
  function loadSaved() {
    try {
      const raw = localStorage.getItem(STORAGE_KEY);
      if (!raw) return;
      const obj = JSON.parse(raw);
      if (obj.theme) theme = { ...DEFAULT_THEME, ...obj.theme };
      if (obj.state) {
        state = {
          ...structuredClone(DEFAULT_STATE),
          ...obj.state,
          profileMimic: { ...DEFAULT_STATE.profileMimic, ...(obj.state.profileMimic || {}) },
        };
      }
    } catch (_) {}
  }

  function persist(msg = '已自动保存') {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify({ theme, state }, null, 2));
      document.getElementById('saveStatus').textContent = msg;
    } catch (_) {}
  }

  function activeFeatureCount() {
    let c = 0;
    if (state.glassOn) c++;
    if (state.profileMimicEnabled) c++;
    if (state.localGiftEnabled) c++;
    if (state.localGiftWealthOn) c++;
    if (state.filterAds) c++;
    if (state.pureMode) c++;
    if (state.noWatermark) c++;
    if (state.antiRecall) c++;
    return c;
  }

  function fmtCount(n) {
    const num = Number(n);
    if (!Number.isFinite(num) || num < 0) return '0';
    if (num >= 1e8) return (num / 1e8).toFixed(1) + '亿';
    if (num >= 1e4) return (num / 1e4).toFixed(1) + '万';
    return String(Math.floor(num));
  }

  function showToast(text) {
    const el = document.getElementById('iosToast');
    el.textContent = text;
    el.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('show'), 2100);
  }

  // ---- Modal (Alert / ActionSheet) ----
  function closeModal() {
    const ov = document.getElementById('iosModalOverlay');
    ov.classList.add('hidden');
    ov.classList.remove('alert-mode', 'sheet-mode');
    document.getElementById('iosModalContainer').innerHTML = '';
  }

  function showAlert({ title, message = '', input = null, actions = [{ title: '好', style: 'bold' }] }) {
    const ov = document.getElementById('iosModalOverlay');
    const ct = document.getElementById('iosModalContainer');
    ov.className = 'ios-modal-overlay alert-mode';
    const box = document.createElement('div');
    box.className = 'ios-alert-box';
    const body = document.createElement('div');
    body.className = 'ios-alert-body';
    body.innerHTML = `<div class="ios-alert-title">${title}</div>${message ? `<div class="ios-alert-message">${message}</div>` : ''}`;
    let inp = null;
    if (input) {
      inp = document.createElement('input');
      inp.className = 'ios-alert-input';
      inp.type = input.type || 'text';
      inp.placeholder = input.placeholder || '';
      inp.value = input.value || '';
      body.appendChild(inp);
    }
    box.appendChild(body);
    const aw = document.createElement('div');
    aw.className = 'ios-alert-actions' + (actions.length > 2 ? ' vertical' : '');
    actions.forEach((a) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'ios-alert-btn' + (a.style === 'destructive' ? ' destructive' : a.style === 'bold' ? ' bold' : '');
      b.textContent = a.title;
      b.onclick = () => {
        const v = inp ? inp.value : undefined;
        closeModal();
        if (a.onClick) a.onClick(v);
      };
      aw.appendChild(b);
    });
    box.appendChild(aw);
    ct.innerHTML = '';
    ct.appendChild(box);
    if (inp) setTimeout(() => inp.focus(), 40);
  }

  function showActionSheet({ title, message = '', actions = [] }) {
    const ov = document.getElementById('iosModalOverlay');
    const ct = document.getElementById('iosModalContainer');
    ov.className = 'ios-modal-overlay sheet-mode';
    const g = document.createElement('div');
    g.className = 'ios-sheet-group';
    if (title || message) {
      g.innerHTML = `<div class="ios-sheet-header">${title ? `<div class="ios-sheet-title">${title}</div>` : ''}${message ? `<div class="ios-sheet-msg">${message}</div>` : ''}</div>`;
    }
    actions.forEach((a) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'ios-sheet-btn' + (a.style === 'destructive' ? ' destructive' : '');
      b.textContent = a.title;
      b.onclick = () => { closeModal(); if (a.onClick) a.onClick(); };
      g.appendChild(b);
    });
    const c = document.createElement('button');
    c.type = 'button';
    c.className = 'ios-sheet-cancel';
    c.textContent = '取消';
    c.onclick = closeModal;
    ct.innerHTML = '';
    ct.appendChild(g);
    ct.appendChild(c);
  }

  // ---- 组件构建 ----
  function makeSwitch(checked, onChange) {
    const lb = document.createElement('label');
    lb.className = 'ios-switch';
    const inp = document.createElement('input');
    inp.type = 'checkbox';
    inp.checked = Boolean(checked);
    inp.onchange = () => { onChange(inp.checked); persist(); render(); };
    const sl = document.createElement('span');
    sl.className = 'ios-switch-slider';
    lb.appendChild(inp);
    lb.appendChild(sl);
    return lb;
  }

  function makeSecTitle(text) {
    const d = document.createElement('div');
    d.className = 'lg-sec-title';
    d.textContent = text;
    return d;
  }

  function makeGroup(rows) {
    const card = document.createElement('div');
    card.className = 'lg-card';
    rows.forEach((r) => card.appendChild(r));
    return card;
  }

  function makeNavRow({ icon, title, subtitle = '', status = '', statusTone = '', danger = false, onClick }) {
    const row = document.createElement('div');
    row.className = 'lg-row' + (onClick ? ' clickable' : '');
    row.innerHTML = `
      <span class="lg-row-icon">${svg(icon, 19)}</span>
      <div class="lg-row-body">
        <div class="lg-row-title${danger ? ' danger' : ''}">${title}</div>
        ${subtitle ? `<div class="lg-row-sub">${subtitle}</div>` : ''}
      </div>
      <div class="lg-row-right">
        ${status ? `<span class="lg-status${statusTone ? ' ' + statusTone : ''}">${status}</span>` : ''}
        ${onClick ? '<span class="lg-chev">›</span>' : ''}
      </div>
    `;
    if (onClick) row.onclick = onClick;
    return row;
  }

  function makeSwitchRow({ icon, title, subtitle = '', value, onChange }) {
    const row = document.createElement('div');
    row.className = 'lg-row';
    row.innerHTML = `
      <span class="lg-row-icon">${svg(icon, 19)}</span>
      <div class="lg-row-body">
        <div class="lg-row-title">${title}</div>
        ${subtitle ? `<div class="lg-row-sub">${subtitle}</div>` : ''}
      </div>
    `;
    row.appendChild(makeSwitch(value, onChange));
    return row;
  }

  // ---- 5 个独立 Tab 视图（对应用户发来的 4 张截图 + 视频页） ----
  function renderCommonTab(root) {
    // 1) 液态玻璃与评论透明大卡片
    const hero = document.createElement('div');
    hero.className = 'lg-card glass-hero-card';

    const top = document.createElement('div');
    top.className = 'glass-hero-top';
    const left = document.createElement('div');
    left.className = 'glass-hero-left';
    left.innerHTML = `<span class="lg-row-icon">${svg('drop', 20)}</span><div><div class="glass-hero-title">液态玻璃与评论透明 ›</div><div class="glass-hero-sub">${state.glassOn ? '已开启 · 底栏与控制台液态玻璃生效' : '未开启 · 点此进入底栏与视觉细调'}</div></div>`;
    left.onclick = () => switchTab('beauty');
    top.appendChild(left);
    top.appendChild(makeSwitch(state.glassOn, (v) => { state.glassOn = v; }));
    hero.appendChild(top);

    const pRow = document.createElement('div');
    pRow.className = 'glass-preset-row';
    GLASS_PRESETS.forEach((p, idx) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'glass-preset-pill' + (state.glassPreset === idx ? ' active' : '');
      b.textContent = p.name;
      b.onclick = () => {
        state.glassPreset = idx;
        theme.glassAlpha = p.alpha;
        theme.glassBlur = p.blur;
        applyTheme();
        syncInspector();
        persist();
        render();
        showToast(`已切换材质：${p.name}`);
      };
      pRow.appendChild(b);
    });
    hero.appendChild(pRow);

    const cHead = document.createElement('div');
    cHead.className = 'clarity-head';
    cHead.innerHTML = `<span>雾透 ↔ 清透</span><strong id="clarityPct">${state.glassClarity}%</strong>`;
    hero.appendChild(cHead);

    const sl = document.createElement('input');
    sl.type = 'range';
    sl.className = 'ios-slider';
    sl.min = '10';
    sl.max = '100';
    sl.value = String(state.glassClarity);
    sl.oninput = () => {
      state.glassClarity = Number(sl.value);
      document.getElementById('clarityPct').textContent = `${state.glassClarity}%`;
      theme.glassBlur = Math.round(30 - (state.glassClarity / 100) * 20);
      applyTheme();
      syncInspector();
      persist();
    };
    hero.appendChild(sl);
    root.appendChild(hero);

    // 2) 2x2 快捷磁贴网格
    const grid = document.createElement('div');
    grid.className = 'tile-grid';
    const tiles = [
      { icon: 'mask', title: '主页模仿', sub: state.profileMimicEnabled ? '模仿生效中' : '克隆他人与手动编辑', active: state.profileMimicEnabled, onClick: () => openSub('profileMimic') },
      { icon: 'gift', title: '本地礼物', sub: state.localGiftEnabled ? '零扣真钻生效中' : '虚拟余额全屏特效', active: state.localGiftEnabled, onClick: () => openSub('localGift') },
      { icon: 'shield', title: '广告拦截', sub: '一键跳过开屏与投流', active: state.filterAds, onClick: () => { state.filterAds = !state.filterAds; persist(); render(); showToast(state.filterAds ? '已开启广告拦截' : '已关闭广告拦截'); } },
      { icon: 'frame', title: '全图清屏', sub: '纯净沉浸全屏刷视频', active: state.pureMode, onClick: () => { state.pureMode = !state.pureMode; persist(); render(); showToast(state.pureMode ? '已开启全图清屏' : '已关闭全图清屏'); } },
    ];
    tiles.forEach((t) => {
      const card = document.createElement('div');
      card.className = 'lg-tile' + (t.active ? ' active' : '');
      card.innerHTML = `<div class="tile-top"><span class="lg-row-icon">${svg(t.icon, 20)}</span><span class="tile-dot"></span></div><div class="tile-title">${t.title}</div><div class="tile-sub">${t.sub}</div>`;
      card.onclick = t.onClick;
      grid.appendChild(card);
    });
    root.appendChild(grid);

    // 3) 3 个横向药丸按钮
    const pills = document.createElement('div');
    pills.className = 'pill-row';
    [
      { icon: 'download', text: '无水印保存', onClick: () => { state.noWatermark = !state.noWatermark; persist(); render(); showToast(state.noWatermark ? '无水印保存已开启' : '无水印保存已关闭'); } },
      { icon: 'stethoscope', text: '41.6 自检', onClick: openDiagnostics },
      { icon: 'drive', text: '备份配置', onClick: openBackupSheet },
    ].forEach((p) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'lg-pill-btn';
      b.innerHTML = `${svg(p.icon, 15)}<span>${p.text}</span>`;
      b.onclick = p.onClick;
      pills.appendChild(b);
    });
    root.appendChild(pills);

    // 4) 状态管理与快捷维护
    root.appendChild(makeSecTitle('状态管理与快捷维护'));
    root.appendChild(makeGroup([
      makeNavRow({
        icon: 'check',
        title: '已开启的功能',
        subtitle: '主页模仿 · 本地礼物 · 广告拦截 · 防撤回总览',
        status: `${activeFeatureCount()} 项`,
        statusTone: 'on',
        onClick: openDiagnostics,
      }),
      makeNavRow({
        icon: 'battery',
        title: '省电流畅模式',
        subtitle: '卡顿/发热/耗电高时一键减负提速',
        status: state.powerSave ? '已开启' : '未开启',
        statusTone: state.powerSave ? 'on' : '',
        onClick: () => { state.powerSave = !state.powerSave; persist(); render(); showToast(state.powerSave ? '已开启省电流畅模式' : '已关闭省电流畅模式'); },
      }),
      makeNavRow({
        icon: 'reset',
        title: '一键恢复默认设置',
        subtitle: '全部美化、开关与配置一键重置为初始状态',
        status: '一键还原',
        statusTone: 'danger',
        onClick: openBackupSheet,
      }),
    ]));
  }

  function renderBeautyTab(root) {
    root.appendChild(makeSecTitle('主题、壁纸与全局材质'));
    root.appendChild(makeGroup([
      makeNavRow({
        icon: 'palette', title: '主题强调色库', subtitle: '翡翠青绿 · 琥珀金橙 · 海蓝冰晶 · 樱花粉 · 极光紫',
        status: '自定义', onClick: () => openAccentSheet(),
      }),
      makeNavRow({
        icon: 'image', title: '自定义背景壁纸', subtitle: '个人主页 · 消息页 · 相册选图自定义背景',
        status: state.hasWallpaper ? '已设置' : '默认', statusTone: state.hasWallpaper ? 'on' : '',
        onClick: () => { state.hasWallpaper = !state.hasWallpaper; persist(); render(); showToast(state.hasWallpaper ? '模拟已设置自定义壁纸' : '已清除自定义壁纸'); },
      }),
      makeNavRow({
        icon: 'drop', title: '液态玻璃与评论透明', subtitle: '全局玻璃预设 · 底栏透镜 · 雾透清透细调',
        status: state.glassOn ? '已开启' : '未开启', statusTone: state.glassOn ? 'on' : '',
        onClick: () => switchTab('common'),
      }),
      makeNavRow({
        icon: 'sliders', title: '全局液态玻璃调试', subtitle: '直接拖拽右侧编辑器实时调节模糊与透明度',
        status: `${Math.round(theme.glassBlur)}px`, onClick: () => showToast('可在右侧工作台实时微调模糊度与卡片透光度'),
      }),
    ]));

    root.appendChild(makeSecTitle('首页顶栏、布局与底栏'));
    root.appendChild(makeGroup([
      makeNavRow({
        icon: 'layout', title: '首页顶栏透明度', subtitle: '调节推荐/关注顶栏视觉通透度',
        status: `${Math.round(state.topBarAlpha * 100)}%`,
        onClick: () => showActionSheet({
          title: '首页顶栏透明度',
          actions: [1, 0.85, 0.65, 0.45].map((a) => ({
            title: `${Math.round(a * 100)}%`,
            onClick: () => { state.topBarAlpha = a; persist(); render(); },
          })),
        }),
      }),
      makeSwitchRow({ icon: 'drop', title: '底栏液态玻璃质感', subtitle: '底部导航栏改为半透明毛玻璃圆角', value: state.glassOn, onChange: (v) => { state.glassOn = v; } }),
      makeSwitchRow({ icon: 'frame', title: '隐藏底栏拍摄（+）按钮', subtitle: '精简底部导航栏，避免误触打开相机', value: state.hidePlusTab, onChange: (v) => { state.hidePlusTab = v; } }),
      makeSwitchRow({ icon: 'sliders', title: '隐藏右侧交互按钮栏', subtitle: '纯净观看视频，隐藏右侧头像点赞列', value: state.hideRightRail, onChange: (v) => { state.hideRightRail = v; } }),
    ]));
  }

  function renderVideoTab(root) {
    root.appendChild(makeSecTitle('播放控制与倍速'));
    root.appendChild(makeGroup([
      makeNavRow({
        icon: 'bolt', title: '默认播放倍速', subtitle: '自动应用到新刷到的视频',
        status: `${state.defaultSpeed}x`, statusTone: state.defaultSpeed > 1 ? 'on' : '',
        onClick: () => showActionSheet({
          title: '选择默认播放倍速',
          actions: [1.0, 1.25, 1.5, 1.75, 2.0].map((v) => ({
            title: `${v}x`, onClick: () => { state.defaultSpeed = v; persist(); render(); },
          })),
        }),
      }),
      makeNavRow({
        icon: 'bolt', title: '长按快进倍速', subtitle: '长按屏幕左右两侧快进倍率',
        status: `${state.longPressSpeed}x`, statusTone: 'on',
        onClick: () => showActionSheet({
          title: '选择长按快进倍速',
          actions: [1.5, 2.0, 2.5, 3.0].map((v) => ({
            title: `${v}x`, onClick: () => { state.longPressSpeed = v; persist(); render(); },
          })),
        }),
      }),
      makeSwitchRow({ icon: 'refresh', title: '自动连播下一条', subtitle: '视频播完自动滑动切换下一条', value: state.autoNext, onChange: (v) => { state.autoNext = v; } }),
      makeSwitchRow({ icon: 'sliders', title: '进度条常驻显示', subtitle: '播放时始终显示底部进度条方便拖动', value: state.alwaysProgress, onChange: (v) => { state.alwaysProgress = v; } }),
      makeSwitchRow({ icon: 'chat', title: '打开评论区暂停视频', subtitle: '展开评论列表时自动暂停当前画面', value: state.pauseOnComment, onChange: (v) => { state.pauseOnComment = v; } }),
    ]));

    root.appendChild(makeSecTitle('信息流过滤与防误触'));
    root.appendChild(makeGroup([
      makeSwitchRow({ icon: 'shield', title: '过滤广告与推广视频', value: state.filterAds, onChange: (v) => { state.filterAds = v; } }),
      makeSwitchRow({ icon: 'film', title: '过滤信息流直播间推送', value: state.filterLive, onChange: (v) => { state.filterLive = v; } }),
      makeSwitchRow({ icon: 'shield', title: '点赞 / 关注防误触二次确认', value: state.confirmLike, onChange: (v) => { state.confirmLike = v; state.confirmFollow = v; } }),
      makeSwitchRow({ icon: 'download', title: '无水印保存（视频 / 图集 / 头像）', subtitle: '分享面板注入「无水印保存」按钮', value: state.noWatermark, onChange: (v) => { state.noWatermark = v; } }),
    ]));
  }

  function renderSocialTab(root) {
    root.appendChild(makeSecTitle('私信隐私与消息工具'));
    root.appendChild(makeGroup([
      makeNavRow({
        icon: 'shield', title: '隐私保护与防撤回', subtitle: '消息防撤回 · 撤回存档 · 隐身输入 · 拦截已读',
        status: state.antiRecall ? '已开启' : '未开启', statusTone: state.antiRecall ? 'on' : '',
        onClick: () => openSub('socialPrivacy'),
      }),
      makeSwitchRow({ icon: 'image', title: '评论区图片无水印保存', subtitle: '长按评论区配图无水印保存至相册', value: state.commentImgSave, onChange: (v) => { state.commentImgSave = v; } }),
    ]));

    root.appendChild(makeSecTitle('主页监控与模拟娱乐'));
    root.appendChild(makeGroup([
      makeNavRow({
        icon: 'mask', title: '主页数据与伪装模拟', subtitle: '本地自定义获赞/粉丝/灯牌等级 · 一键克隆任意账号主页',
        status: state.profileMimicEnabled ? '生效中' : '未开启', statusTone: state.profileMimicEnabled ? 'on' : '',
        onClick: () => openSub('profileMimic'),
      }),
    ]));

    root.appendChild(makeSecTitle('直播间全能助手'));
    root.appendChild(makeGroup([
      makeNavRow({
        icon: 'gift', title: '直播本地礼物特效', subtitle: '本地模拟刷礼 · 虚拟余额零扣真钻 · 稀有礼物捕获库',
        status: state.localGiftEnabled ? '已开启' : '未开启', statusTone: state.localGiftEnabled ? 'on' : '',
        onClick: () => openSub('localGift'),
      }),
      makeNavRow({
        icon: 'crown', title: '神豪进房与神秘人横幅', subtitle: `财富等级 Lv.${state.localGiftWealthLevel} · 左上角高价值送礼横幅`,
        status: state.localGiftWealthOn ? '已开启' : '未开启', statusTone: state.localGiftWealthOn ? 'on' : '',
        onClick: () => openSub('wealthBanner'),
      }),
    ]));
  }

  function renderSystemTab(root) {
    root.appendChild(makeSecTitle('常用系统开关'));
    root.appendChild(makeGroup([
      makeSwitchRow({ icon: 'battery', title: '省电流畅模式', value: state.powerSave, onChange: (v) => { state.powerSave = v; } }),
      makeSwitchRow({ icon: 'hand', title: '屏蔽抖音官方强制更新', value: state.blockUpdate, onChange: (v) => { state.blockUpdate = v; } }),
      makeSwitchRow({ icon: 'grid', title: '快捷悬浮球', value: state.showFloatingBall, onChange: (v) => { state.showFloatingBall = v; syncFloatingBall(); } }),
    ]));

    root.appendChild(makeSecTitle('插件入口与面板设置'));
    root.appendChild(makeGroup([
      makeSwitchRow({ icon: 'hand', title: '三指轻点呼出面板', subtitle: '任意页面三指轻点屏幕快速打开控制台', value: state.threeFingerTap, onChange: (v) => { state.threeFingerTap = v; } }),
      makeNavRow({ icon: 'layout', title: '切换插件界面风格', subtitle: '5-Tab 液态玻璃控制台 · 支持深浅切换与强调色', status: '液态控制台', statusTone: 'on', onClick: openAccentSheet }),
      makeNavRow({ icon: 'stethoscope', title: '系统诊断与 41.6 自检', subtitle: '一键探测抖音 41.6.0 核心 Hook 命中报告', status: '自检', onClick: openDiagnostics }),
    ]));

    root.appendChild(makeSecTitle('更新、备份与关于'));
    root.appendChild(makeGroup([
      makeNavRow({ icon: 'refresh', title: '版本检测与发布更新', subtitle: '国内服务器 version.json 自动/手动检查更新', status: 'v2.0.0', onClick: () => openSub('updater') }),
      makeNavRow({ icon: 'drive', title: '备份与恢复配置', subtitle: '导出/导入配置口令 · 撤销上次导入', status: '备份', onClick: openBackupSheet }),
      makeNavRow({ icon: 'user', title: '关于作者与口令锁', subtitle: '作者抖音主页链接 · 重新锁定本地授权口令', status: '关于', onClick: () => openSub('about') }),
    ]));
  }

  // ---- 二级子页渲染 ----
  function renderSubPage(root, route) {
    const rightBtn = document.getElementById('subRightBtn');
    rightBtn.style.visibility = 'hidden';
    rightBtn.onclick = null;

    if (route === 'profileMimic') {
      document.getElementById('subNavTitle').textContent = '主页数据与伪装模拟';
      rightBtn.textContent = '应用';
      rightBtn.style.visibility = 'visible';
      rightBtn.onclick = () => { state.profileMimicEnabled = true; persist(); render(); showToast('主页模仿已更新，切回「我」主页生效'); };

      const pm = state.profileMimic;
      root.appendChild(makeSecTitle('总控开关'));
      root.appendChild(makeGroup([
        makeSwitchRow({ icon: 'mask', title: '启用主页模仿', subtitle: '仅修改本机「我」主页展示层，不改服务器数据', value: state.profileMimicEnabled, onChange: (v) => { state.profileMimicEnabled = v; } }),
        makeSwitchRow({ icon: 'person', title: '他人主页显示「模仿主页」按钮', subtitle: '一键克隆他人资料到本地', value: state.profileMimicShowClone, onChange: (v) => { state.profileMimicShowClone = v; } }),
        makeSwitchRow({ icon: 'refresh', title: '「我」主页下拉刷新自动恢复', value: state.profileMimicPullReset, onChange: (v) => { state.profileMimicPullReset = v; } }),
      ]));

      root.appendChild(makeSecTitle('自定义资料与粉丝团灯牌'));
      const fields = [
        ['nickname', '昵称', false], ['uniqueId', '抖音号', false], ['ipLocation', 'IP 属地', false],
        ['totalFavorited', '获赞数', true], ['followerCount', '粉丝数', true], ['followingCount', '关注数', true],
        ['fansClubName', '粉丝团灯牌名称', false],
      ];
      root.appendChild(makeGroup([
        ...fields.map(([k, title, isNum]) => makeNavRow({
          icon: 'person', title,
          status: pm[k] ? (isNum ? fmtCount(pm[k]) : pm[k]) : '默认',
          onClick: () => showAlert({
            title, input: { value: pm[k] || '', type: isNum ? 'number' : 'text', placeholder: `输入${title}` },
            actions: [{ title: '取消' }, { title: '保存', style: 'bold', onClick: (v) => { pm[k] = (v || '').trim(); persist(); render(); } }],
          }),
        })),
        makeNavRow({
          icon: 'crown', title: '粉丝团等级（1~20 级）',
          status: pm.fansClubLevel > 0 ? `Lv.${pm.fansClubLevel}` : '默认',
          onClick: () => showActionSheet({
            title: '选择粉丝团等级',
            actions: [1, 5, 10, 15, 20].map((lv) => ({ title: `Lv.${lv}`, onClick: () => { pm.fansClubLevel = lv; persist(); render(); } })),
          }),
        }),
      ]));

      root.appendChild(makeSecTitle('快捷模板'));
      root.appendChild(makeGroup([
        makeNavRow({ icon: 'bolt', title: '套用模板：百万粉丝创作者', status: '套用', statusTone: 'on', onClick: () => { pm.totalFavorited = '18600000'; pm.followerCount = '1285000'; pm.followingCount = '86'; state.profileMimicEnabled = true; persist(); render(); showToast('已套用百万粉丝模板'); } }),
        makeNavRow({ icon: 'reset', title: '清空模仿数据并恢复真实主页', danger: true, onClick: () => { state.profileMimic = { ...DEFAULT_STATE.profileMimic }; state.profileMimicEnabled = false; persist(); render(); showToast('已恢复真实主页'); } }),
      ]));
      return;
    }

    if (route === 'localGift') {
      document.getElementById('subNavTitle').textContent = '直播本地礼物特效';
      root.appendChild(makeSecTitle('核心控制（零扣真钻）'));
      root.appendChild(makeGroup([
        makeSwitchRow({ icon: 'gift', title: '开启直播间本地刷礼物', subtitle: '拦截原生送礼，走本地特效管线播放', value: state.localGiftEnabled, onChange: (v) => { state.localGiftEnabled = v; } }),
        makeNavRow({
          icon: 'bolt', title: '当前虚拟余额', subtitle: '点击可自定义虚拟钻石数量',
          status: `${state.localGiftBalance.toLocaleString()} 钻`, statusTone: 'on',
          onClick: () => showAlert({
            title: '设置虚拟余额', input: { type: 'number', value: String(state.localGiftBalance) },
            actions: [{ title: '取消' }, { title: '保存', style: 'bold', onClick: (v) => { state.localGiftBalance = Math.max(0, parseInt(v, 10) || 0); persist(); render(); } }],
          }),
        }),
        makeNavRow({ icon: 'refresh', title: '一键回满 9,999,999 钻', status: '回满', statusTone: 'on', onClick: () => { state.localGiftBalance = 9999999; persist(); render(); showToast('虚拟余额已回满'); } }),
      ]));
      return;
    }

    if (route === 'wealthBanner') {
      document.getElementById('subNavTitle').textContent = '神豪进房与神秘人横幅';
      root.appendChild(makeGroup([
        makeSwitchRow({ icon: 'crown', title: '启用神豪进房与送礼横幅', subtitle: '进入直播间与本地送礼触发豪华横幅', value: state.localGiftWealthOn, onChange: (v) => { state.localGiftWealthOn = v; } }),
        makeNavRow({
          icon: 'crown', title: '模拟财富等级', status: `Lv.${state.localGiftWealthLevel}`, statusTone: 'on',
          onClick: () => showActionSheet({
            title: '选择财富等级',
            actions: [30, 50, 60, 70, 75].map((lv) => ({ title: `Lv.${lv}`, onClick: () => { state.localGiftWealthLevel = lv; persist(); render(); } })),
          }),
        }),
      ]));
      return;
    }

    if (route === 'socialPrivacy') {
      document.getElementById('subNavTitle').textContent = '隐私保护与防撤回';
      root.appendChild(makeGroup([
        makeSwitchRow({ icon: 'shield', title: '私信消息防撤回', subtitle: '保留对方撤回内容并存入本地档案', value: state.antiRecall, onChange: (v) => { state.antiRecall = v; } }),
        makeSwitchRow({ icon: 'chat', title: '隐藏「正在输入」状态', value: state.hideTyping, onChange: (v) => { state.hideTyping = v; } }),
        makeSwitchRow({ icon: 'check', title: '拦截消息已读回执', value: state.blockReadReceipt, onChange: (v) => { state.blockReadReceipt = v; } }),
        makeNavRow({ icon: 'drive', title: '查看本地撤回存档', status: '2 条', onClick: () => showAlert({ title: '防撤回记录', message: '[22:18:04] 拦截撤回：测试一下防撤回\n[22:21:19] 拦截撤回：[图片消息]' }) }),
      ]));
      return;
    }

    if (route === 'updater') {
      document.getElementById('subNavTitle').textContent = '版本检测与发布更新';
      root.appendChild(makeGroup([
        makeSwitchRow({ icon: 'refresh', title: '启动时自动检查更新', value: state.updaterAutoCheck, onChange: (v) => { state.updaterAutoCheck = v; } }),
        makeNavRow({
          icon: 'drive', title: '国内服务器 version.json', subtitle: state.updaterURL, status: '修改',
          onClick: () => showAlert({
            title: '更新接口 URL', input: { value: state.updaterURL },
            actions: [{ title: '取消' }, { title: '保存', style: 'bold', onClick: (v) => { state.updaterURL = (v || '').trim() || DEFAULT_STATE.updaterURL; persist(); render(); } }],
          }),
        }),
        makeNavRow({
          icon: 'download', title: '立即检查更新', subtitle: '当前版本 v2.0.0', status: '检查', statusTone: 'on',
          onClick: () => showAlert({
            title: '发现新版本 v2.0.1', message: '1. 优化抖音 41.6.0 主页模仿兼容性\n2. 液态玻璃控制台细节优化',
            actions: [{ title: '稍后' }, { title: '前往下载', style: 'bold', onClick: () => showToast('模拟跳转自建服务器下载链接') }],
          }),
        }),
      ]));
      return;
    }

    if (route === 'about') {
      document.getElementById('subNavTitle').textContent = '关于作者与口令锁';
      root.appendChild(makeGroup([
        makeNavRow({ icon: 'user', title: '打开作者抖音主页', subtitle: 'https://v.douyin.com/47sg8uVAz8I/', status: '跳转', onClick: () => showToast('模拟打开作者抖音主页') }),
        makeNavRow({ icon: 'shield', title: '测试本地授权口令锁', subtitle: '默认测试口令：DYStudio2026', status: '验证', onClick: openAccessGate }),
      ]));
    }
  }

  function renderSearchResults(root, q) {
    const low = q.toLowerCase();
    const items = [
      { icon: 'mask', title: '主页数据与伪装模拟', subtitle: '克隆他人主页 / 自定义粉丝获赞灯牌', onClick: () => openSub('profileMimic') },
      { icon: 'gift', title: '直播本地礼物特效', subtitle: '虚拟余额零扣真钻 / 全屏特效', onClick: () => openSub('localGift') },
      { icon: 'crown', title: '神豪进房与神秘人横幅', subtitle: 'Lv.1~75 财富等级横幅', onClick: () => openSub('wealthBanner') },
      { icon: 'drop', title: '液态玻璃与评论透明', subtitle: '材质预设 / 雾透清透滑块', onClick: () => { searchQuery = ''; document.getElementById('consoleSearchInput').value = ''; switchTab('common'); } },
      { icon: 'shield', title: '广告拦截与界面净化', subtitle: '去广告 / 直播过滤 / 全图清屏', onClick: () => { searchQuery = ''; document.getElementById('consoleSearchInput').value = ''; switchTab('video'); } },
      { icon: 'shield', title: '私信消息防撤回', subtitle: '保留撤回内容与本地存档', onClick: () => openSub('socialPrivacy') },
      { icon: 'refresh', title: '版本检测与国内服务器更新', subtitle: 'version.json 检查更新', onClick: () => openSub('updater') },
      { icon: 'stethoscope', title: '41.6 运行时自检', subtitle: '检测核心类与方法命中报告', onClick: openDiagnostics },
    ].filter((it) => (it.title + ' ' + it.subtitle).toLowerCase().includes(low));

    root.appendChild(makeSecTitle(`搜索结果（${items.length} 项）`));
    if (items.length) {
      root.appendChild(makeGroup(items.map((it) => makeNavRow({ ...it, status: '进入', statusTone: 'on' }))));
    } else {
      root.appendChild(makeSecTitle('未找到匹配项，试试搜索「主页」「礼物」「广告」「防撤回」'));
    }
  }

  // ---- 弹窗快捷动作 ----
  function openDiagnostics() {
    showAlert({
      title: '41.6 运行时自检（原型示意）',
      message: '宿主：com.ss.iphone.ugc.Aweme (41.6.0)\n✓ AWEUserModel :: nickname\n✓ AWEUserHomeViewControllerV2\n✓ AWEProfilePullRefreshComponent\n✓ HTSLiveGiftMessage :: giftID\n✓ AWESettingsViewModel :: sectionDataArray\n\n总命中：22 / 22',
      actions: [{ title: '复制报告', onClick: () => showToast('已复制自检报告') }, { title: '关闭', style: 'bold' }],
    });
  }

  function openBackupSheet() {
    showActionSheet({
      title: '配置备份与恢复',
      message: '仅操作 DYStudio 自身配置，不影响抖音账号数据',
      actions: [
        { title: '一键备份（复制配置到剪贴板）', onClick: () => showToast('已复制配置口令') },
        { title: '导入配置（从剪贴板读取）', onClick: () => showToast('配置导入成功') },
        {
          title: '一键恢复默认设置', style: 'destructive',
          onClick: () => { state = structuredClone(DEFAULT_STATE); persist(); render(); syncFloatingBall(); showToast('已恢复全部默认设置'); },
        },
      ],
    });
  }

  function openAccessGate() {
    showAlert({
      title: 'DYStudio 本地授权验证',
      message: '请输入插件授权口令（默认测试口令：DYStudio2026）',
      input: { type: 'password', placeholder: '请输入授权口令' },
      actions: [
        { title: '取消' },
        { title: '验证解锁', style: 'bold', onClick: (v) => showToast((v || '').trim() === 'DYStudio2026' ? '口令验证通过，已解锁' : '口令错误，请重试') },
      ],
    });
  }

  function openAccentSheet() {
    const opts = [
      ['翡翠青绿（默认）', '#10B981'], ['琥珀金橙', '#F59E0B'],
      ['海蓝冰晶', '#38BDF8'], ['樱花粉红', '#F43F5E'], ['极光紫蓝', '#818CF8'],
    ];
    showActionSheet({
      title: '选择强调色',
      actions: opts.map(([name, hex]) => ({
        title: name,
        onClick: () => { theme.accentColor = hex; applyTheme(); syncInspector(); persist(); },
      })),
    });
  }

  // ---- 导航与总渲染 ----
  function switchTab(tab) {
    subRoute = null;
    state.activeTab = tab;
    persist();
    render();
    document.getElementById('consoleScroll').scrollTop = 0;
  }

  function openSub(route) {
    subRoute = route;
    render();
    document.getElementById('consoleScroll').scrollTop = 0;
  }

  function render() {
    const rootHeader = document.getElementById('rootHeader');
    const subHeader = document.getElementById('subHeader');
    const dock = document.getElementById('floatingDock');
    const content = document.getElementById('consoleContent');
    content.innerHTML = '';

    if (subRoute) {
      rootHeader.classList.add('hidden');
      subHeader.classList.remove('hidden');
      dock.classList.add('hidden');
      renderSubPage(content, subRoute);
      document.getElementById('mappedClassName').textContent = `子页面：${subRoute} (UIKit Push ViewController)`;
      return;
    }

    rootHeader.classList.remove('hidden');
    subHeader.classList.add('hidden');
    dock.classList.remove('hidden');

    document.querySelectorAll('.dock-item').forEach((b) => {
      b.classList.toggle('active', b.dataset.tab === state.activeTab);
    });

    const tabNames = { common: '常用', beauty: '美化', video: '视频', social: '社交', system: '系统' };
    document.getElementById('mappedClassName').textContent = `DYSSettingsViewController · Tab: ${tabNames[state.activeTab]} (src/UI/DYSSettingsPanel.m)`;

    if (searchQuery) {
      renderSearchResults(content, searchQuery);
      return;
    }

    if (state.activeTab === 'common') renderCommonTab(content);
    else if (state.activeTab === 'beauty') renderBeautyTab(content);
    else if (state.activeTab === 'video') renderVideoTab(content);
    else if (state.activeTab === 'social') renderSocialTab(content);
    else renderSystemTab(content);
  }

  // ---- 样式同步 & 右侧调参 ----
  function applyTheme() {
    const s = document.documentElement.style;
    const frame = document.getElementById('iphoneFrame');
    frame.classList.toggle('light-mode', theme.lightMode);
    s.setProperty('--lg-accent', theme.accentColor);
    s.setProperty('--lg-bg', theme.lightMode ? '#E5E9F2' : theme.bgColor);
    s.setProperty('--lg-text-primary', theme.lightMode ? '#0F172A' : theme.textPrimary);
    s.setProperty('--lg-text-secondary', theme.lightMode ? '#64748B' : theme.textSecondary);
    s.setProperty('--lg-glass-alpha', String(theme.glassAlpha));
    s.setProperty('--lg-glass-blur', `${theme.glassBlur}px`);
    s.setProperty('--lg-font', theme.fontFamily);
    s.setProperty('--lg-font-primary', `${theme.primaryFontSize}px`);
    s.setProperty('--lg-font-secondary', `${theme.secondaryFontSize}px`);
    s.setProperty('--lg-inset', `${theme.insetMargin}px`);
    s.setProperty('--lg-card-radius', `${theme.cardRadius}px`);
    s.setProperty('--lg-cell-pad-y', `${theme.cellPadY}px`);
    s.setProperty('--lg-dock-radius', `${theme.dockRadius}px`);
    document.getElementById('btnToggleMode').textContent = theme.lightMode ? '外观：浅色液态玻璃' : '外观：暗夜液态玻璃';
  }

  function syncFloatingBall() {
    document.getElementById('iosFloatingBall').classList.toggle('hidden', !state.showFloatingBall);
  }

  function syncInspector() {
    const set = (id, v, lbl, suf = '') => {
      const el = document.getElementById(id);
      if (el) el.value = v;
      const l = document.getElementById(lbl);
      if (l) l.textContent = `${v}${suf}`;
    };
    set('ctrlAccentColor', theme.accentColor, 'valAccentColor');
    set('ctrlBgColor', theme.bgColor, 'valBgColor');
    set('ctrlTextPrimary', theme.textPrimary, 'valTextPrimary');
    set('ctrlTextSecondary', theme.textSecondary, 'valTextSecondary');
    set('ctrlGlassAlpha', theme.glassAlpha, 'valGlassAlpha');
    set('ctrlGlassBlur', theme.glassBlur, 'valGlassBlur', ' px');
    document.getElementById('ctrlFontFamily').value = theme.fontFamily;
    set('ctrlPrimaryFontSize', theme.primaryFontSize, 'valPrimaryFontSize', ' pt');
    set('ctrlSecondaryFontSize', theme.secondaryFontSize, 'valSecondaryFontSize', ' pt');
    set('ctrlInsetMargin', theme.insetMargin, 'valInsetMargin', ' pt');
    set('ctrlCardRadius', theme.cardRadius, 'valCardRadius', ' pt');
    set('ctrlCellPadY', theme.cellPadY, 'valCellPadY', ' pt');
    set('ctrlDockRadius', theme.dockRadius, 'valDockRadius', ' pt');
  }

  function hexToObjC(hex) {
    const c = hex.replace('#', '');
    const r = (parseInt(c.slice(0, 2), 16) || 0) / 255;
    const g = (parseInt(c.slice(2, 4), 16) || 0) / 255;
    const b = (parseInt(c.slice(4, 6), 16) || 0) / 255;
    return `[UIColor colorWithRed:${r.toFixed(3)} green:${g.toFixed(3)} blue:${b.toFixed(3)} alpha:1.0]`;
  }

  function wireEvents() {
    document.querySelectorAll('.dock-item').forEach((b) => {
      b.onclick = () => switchTab(b.dataset.tab);
    });
    document.getElementById('subBackBtn').onclick = () => { subRoute = null; render(); };
    document.getElementById('consoleSearchInput').oninput = (e) => {
      searchQuery = e.target.value.trim();
      render();
    };

    document.getElementById('topBtnLayout').onclick = openAccentSheet;
    document.getElementById('topBtnAbout').onclick = () => openSub('about');
    document.getElementById('topBtnTheme').onclick = () => { theme.lightMode = !theme.lightMode; applyTheme(); persist(); };
    document.getElementById('topBtnClose').onclick = () => showToast('模拟关闭液态控制台');

    document.getElementById('btnToggleMode').onclick = () => { theme.lightMode = !theme.lightMode; applyTheme(); persist(); };
    document.getElementById('btnPreviewGate').onclick = openAccessGate;
    document.getElementById('btnToggleBall').onclick = () => { state.showFloatingBall = !state.showFloatingBall; syncFloatingBall(); persist(); render(); };
    document.getElementById('iosFloatingBall').onclick = () => { subRoute = null; switchTab('common'); showToast('通过悬浮球回到常用页'); };
    document.getElementById('iosModalOverlay').onclick = (e) => { if (e.target.id === 'iosModalOverlay') closeModal(); };

    document.querySelectorAll('#accentPresets .preset-chip').forEach((b) => {
      b.onclick = () => { theme.accentColor = b.dataset.accent; applyTheme(); syncInspector(); persist(); };
    });

    [['ctrlAccentColor', 'accentColor', 'valAccentColor'], ['ctrlBgColor', 'bgColor', 'valBgColor'],
     ['ctrlTextPrimary', 'textPrimary', 'valTextPrimary'], ['ctrlTextSecondary', 'textSecondary', 'valTextSecondary']].forEach(([id, k, l]) => {
      document.getElementById(id).oninput = (e) => {
        theme[k] = e.target.value.toUpperCase();
        document.getElementById(l).textContent = theme[k];
        applyTheme(); persist();
      };
    });

    document.getElementById('ctrlFontFamily').onchange = (e) => { theme.fontFamily = e.target.value; applyTheme(); persist(); };

    [['ctrlGlassAlpha', 'glassAlpha', 'valGlassAlpha', ''], ['ctrlGlassBlur', 'glassBlur', 'valGlassBlur', ' px'],
     ['ctrlPrimaryFontSize', 'primaryFontSize', 'valPrimaryFontSize', ' pt'], ['ctrlSecondaryFontSize', 'secondaryFontSize', 'valSecondaryFontSize', ' pt'],
     ['ctrlInsetMargin', 'insetMargin', 'valInsetMargin', ' pt'], ['ctrlCardRadius', 'cardRadius', 'valCardRadius', ' pt'],
     ['ctrlCellPadY', 'cellPadY', 'valCellPadY', ' pt'], ['ctrlDockRadius', 'dockRadius', 'valDockRadius', ' pt']].forEach(([id, k, l, suf]) => {
      document.getElementById(id).oninput = (e) => {
        theme[k] = parseFloat(e.target.value);
        document.getElementById(l).textContent = `${theme[k]}${suf}`;
        applyTheme(); persist();
      };
    });

    document.getElementById('btnSaveLocal').onclick = () => { persist('已手动保存 ' + new Date().toLocaleTimeString()); showToast('样式与状态已保存到本地'); };
    document.getElementById('btnExportJSON').onclick = () => {
      const blob = new Blob([JSON.stringify({ schema: 'DYStudio.LiquidGlass.v3', theme, state }, null, 2)], { type: 'application/json' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a'); a.href = url; a.download = 'dystudio-liquid-glass-config.json'; a.click();
      URL.revokeObjectURL(url);
      showToast('已导出 JSON 配置文件');
    };
    const fi = document.getElementById('fileImportInput');
    document.getElementById('btnImportJSON').onclick = () => fi.click();
    fi.onchange = (e) => {
      const f = e.target.files?.[0]; if (!f) return;
      const rd = new FileReader();
      rd.onload = () => {
        try {
          const obj = JSON.parse(String(rd.result));
          if (obj.theme) theme = { ...DEFAULT_THEME, ...obj.theme };
          if (obj.state) state = { ...structuredClone(DEFAULT_STATE), ...obj.state };
          applyTheme(); syncInspector(); syncFloatingBall(); render(); persist('已导入配置');
          showToast('配置导入成功');
        } catch (_) { showToast('JSON 格式无效'); }
      };
      rd.readAsText(f); fi.value = '';
    };
    document.getElementById('btnExportObjC').onclick = () => {
      const code =
        `// DYStudio 液态玻璃控制台 UIKit 常量\n` +
        `#define DYS_LG_ACCENT_COLOR     ${hexToObjC(theme.accentColor)}\n` +
        `#define DYS_LG_BG_COLOR         ${hexToObjC(theme.bgColor)}\n` +
        `static const CGFloat kDYSGlassAlpha   = ${theme.glassAlpha};\n` +
        `static const CGFloat kDYSCardRadius   = ${theme.cardRadius}.0;\n` +
        `static const CGFloat kDYSDockRadius   = ${theme.dockRadius}.0;\n` +
        `static const CGFloat kDYSCellPadY     = ${theme.cellPadY}.0;\n` +
        `static const CGFloat kDYSPrimaryFont  = ${theme.primaryFontSize};\n`;
      document.getElementById('objcPreviewCode').textContent = code;
      document.getElementById('objcPreviewWrap').classList.remove('hidden');
    };
    document.getElementById('btnCopyObjC').onclick = async () => {
      try { await navigator.clipboard.writeText(document.getElementById('objcPreviewCode').textContent); showToast('已复制 Objective-C 常量'); }
      catch (_) { showToast('请手动复制上方代码'); }
    };
    document.getElementById('btnResetDefaults').onclick = () => {
      theme = { ...DEFAULT_THEME };
      applyTheme(); syncInspector(); persist('已重置默认');
      showToast('已恢复默认液态玻璃样式');
    };
  }

  function tickClock() {
    const d = new Date();
    document.getElementById('iosClock').textContent = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
  }

  loadSaved();
  applyTheme();
  syncInspector();
  syncFloatingBall();
  wireEvents();
  render();
  tickClock();
  setInterval(tickClock, 30000);
})();
