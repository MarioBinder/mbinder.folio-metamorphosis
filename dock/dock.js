/* Metamorphosis v1.3.0 — Wayland drop dock. */
(() => {
  // Load the theme using the dock document's existing same-origin policy.
  const theme = document.createElement('link');
  theme.rel = 'stylesheet';
  theme.href = 'omarchy-dock.css';
  installOpacityControl(theme);
  document.head.append(theme);

  const T = window.__TAURI__, invoke = T.core.invoke;
  const L = window.MorphLook;
  const NAMES = ['convert', 'tools', 'actions'];
  const PAGE_DWELL = 400;
  const PAGE_EXIT_DISTANCE = 12;
  const tabs = document.getElementById('tabs');
  let kind = 'convert', paths = [], expanded = false, busy = false, loaded = false;
  let hoverTab = null, hoverAt = 0, leaveTimer, loadRequest = 0;
  let moreTimer, moreBlocked = false, overPoint, pagedAt, awaitingClick = false;
  const ring = createHudRing(document.getElementById('host'), {
    items: [],
    boot: false,
    onSelect(item) {
      if (awaitingClick && loaded && !busy) void apply(item);
    },
  });
  NAMES.forEach((n) => { const s = document.createElement('span'); s.textContent = L.t(`ring.${n}`, n.toUpperCase()); s.dataset.k = n; tabs.append(s); });
  L.onChange((look) => {
    ring.setReduced(look.reduced);
    tabs.querySelectorAll('span').forEach((t) => { t.textContent = L.t(`ring.${t.dataset.k}`, t.dataset.k.toUpperCase()); });
  });
  const markTabs = () => tabs.querySelectorAll('span').forEach((s) => s.classList.toggle('on', s.dataset.k === kind));
  const base = (p) => String(p).split(/[\\/]/).pop();
  const esc = (s) => String(s).replace(/[&<>"]/g, (c) => `&#${c.charCodeAt(0)};`);
  const toClient = (p) => ({ x: p.x / devicePixelRatio, y: p.y / devicePixelRatio });

  function installOpacityControl(stylesheet) {
    const root = document.documentElement;
    const preference = 'omarchy-dock-opacity';
    const controls = document.createElement('div');
    controls.className = 'dock-opacity';
    const label = document.createElement('label');
    label.htmlFor = 'dock-opacity';
    label.textContent = 'Opacity';
    const percentage = document.createElement('span');
    percentage.setAttribute('aria-hidden', 'true');
    const range = document.createElement('input');
    range.type = 'range';
    range.id = label.htmlFor;
    range.min = '0';
    range.max = '100';
    range.step = '1';
    controls.append(label, percentage, range);
    document.getElementById('idle').append(controls);

    let selected;
    try {
      const saved = window.localStorage.getItem(preference);
      if (saved !== null && /^(?:100|[1-9]?\d)$/.test(saved)) selected = Number(saved);
    } catch { /* The slider also works without persistent storage. */ }

    let baseCore = 78, baseBackdrop = 74;
    function update() {
      const core = selected ?? baseCore;
      const displayed = `${core} %`;
      range.value = String(core);
      range.setAttribute('aria-valuetext', displayed);
      percentage.textContent = displayed;
      if (selected === undefined) return;
      const backdrop = Math.min(100, Math.max(0, core + baseBackdrop - baseCore));
      root.style.setProperty('--dock-core-opacity', `${core}%`);
      root.style.setProperty('--dock-backdrop-opacity', `${backdrop}%`);
    }

    stylesheet.addEventListener('load', () => {
      const style = getComputedStyle(root);
      const language = style.getPropertyValue('--dock-ui-language').trim();
      const labels = { en: 'Opacity', de: 'Deckkraft', fr: 'Opacité' };
      label.textContent = labels[language] ?? labels.en;
      const core = Number.parseFloat(style.getPropertyValue('--dock-base-core-opacity'));
      const backdrop = Number.parseFloat(style.getPropertyValue('--dock-base-backdrop-opacity'));
      if (Number.isFinite(core)) baseCore = core;
      if (Number.isFinite(backdrop)) baseBackdrop = backdrop;
      update();
    });
    range.addEventListener('input', () => {
      selected = range.valueAsNumber;
      update();
      try {
        window.localStorage.setItem(preference, String(selected));
      } catch { /* Keep the current opacity for this session. */ }
    });
    update();
  }

  async function load() {
    const request = ++loadRequest;
    loaded = false;
    ring.setItems([], { animate: 'none' });
    markTabs();
    try {
      const r = await invoke('ring_items', { paths, ring: kind });
      if (request !== loadRequest || !expanded) return;
      ring.setItems(r.items.map((it) => ({ ...it, label: L.label(it.label) })), { ringName: L.t(`ring.${kind}`, kind.toUpperCase()), file: { size: r.file.size, type: r.file.type }, animate: 'switch' });
      loaded = true;
    } catch (error) {
      if (request !== loadRequest || !expanded) return;
      busy = true;
      showFailure('Metamorphosis', String(error));
    }
  }

  async function expand(on) {
    if (on === expanded) return;
    expanded = on;
    try {
      await invoke('dock_expand', { expand: on });
    } catch (error) {
      console.warn('Metamorphosis dock resize failed', error);
    }
    if (expanded !== on) return;
    document.body.classList.toggle('expanded', on);
    if (on) ring.boot();
  }

  function cancelMoreTimer() {
    clearTimeout(moreTimer);
    moreTimer = undefined;
  }

  function resetMore() {
    cancelMoreTimer();
    moreBlocked = false;
    overPoint = pagedAt = undefined;
  }

  function nearPage(point) {
    return pagedAt && Math.hypot(point.x - pagedAt.x, point.y - pagedAt.y) < PAGE_EXIT_DISTANCE;
  }

  function checkMore(i, point) {
    overPoint = point;
    if (!ring.item(i)?.more) {
      cancelMoreTimer();
      if (!nearPage(point)) moreBlocked = false;
      return;
    }
    if (moreBlocked || moreTimer !== undefined) return;
    moreTimer = setTimeout(() => {
      moreTimer = undefined;
      const next = ring.hitTest(overPoint.x, overPoint.y);
      if (!ring.item(next)?.more) return;
      moreBlocked = true;
      pagedAt = overPoint;
      ring.select(next);
    }, PAGE_DWELL);
  }

  function close() {
    awaitingClick = loaded = false;
    hoverTab = null;
    clearTimeout(leaveTimer);
    resetMore();
    return expand(false);
  }

  function finishJob() {
    void close().finally(() => { busy = false; });
  }

  function showFailure(label, text) {
    const [head, ...more] = text.split('\n');
    const actions = more.length ? [{ label: L.t('toast.details', 'DETAILS'), run: () => invoke('show_error', { title: label, text }) }] : [];
    ring.toast(`<b>${L.t('toast.failed', '✗ FAILED')}</b> · ${esc(head)}`, { error: true, ms: more.length ? 6000 : 2600, actions, onHide: finishJob });
  }

  async function apply(item) {
    if (busy || !item || item.more || item.id === '__more' || !paths.length) return;
    busy = true;
    awaitingClick = false;
    if (item.disabled || (item.editor && !item.quick)) {
      try {
        if (item.disabled) await invoke('open_components', { focus: item.component || null });
        else await invoke('open_editor', { op: item.id, paths });
        finishJob();
      } catch (error) {
        showFailure(item.label, String(error));
      }
      return;
    }

    ring.collapse();
    const saved = [], errors = [], buffered = [];
    let id, stopListening, finished = false;
    function receive(event) {
      if (finished || event.job !== id) return;
      if (event.event === 'saved') saved.push(event.path);
      if (event.event === 'failed') errors.push(event.error);
      if (event.event !== 'finished') return;
      finished = true;
      stopListening();
      if (errors.length && !saved.length) showFailure(item.label, errors.join('\n\n'));
      else if (event.cancelled) ring.toast(`<b>${L.t('toast.cancelled', 'CANCELLED')}</b>`, { ms: 1200, onHide: finishJob });
      else ring.saved(saved.length === 1 ? base(saved[0]) : `${saved.length || 'DONE'} · ${item.label}`, { delay: 380, ms: 1800, onHide: finishJob });
    }

    try {
      // A quick action may finish before run_op returns its assigned job ID.
      stopListening = await T.event.listen('job://event', ({ payload }) => {
        if (id === undefined) buffered.push(payload);
        else receive(payload);
      });
      id = await invoke('run_op', { op: item.id, paths });
      buffered.forEach(receive);
    } catch (error) {
      finished = true;
      if (stopListening) stopListening();
      showFailure(item.label, String(error));
    }
  }

  document.addEventListener('keydown', (event) => {
    if (awaitingClick && event.key === 'Escape') void close();
  });

  T.webview.getCurrentWebview().onDragDropEvent(async ({ payload: e }) => {
    if (busy) return;
    if (e.type === 'enter') {
      if (!e.paths || !e.paths.length) return;
      clearTimeout(leaveTimer);
      resetMore();
      awaitingClick = loaded = false;
      paths = e.paths;
      await expand(true);
      if (expanded) void load();
    } else if (e.type === 'over') {
      if (!loaded) return;
      const point = toClient(e.position);
      const tab = document.elementFromPoint(point.x, point.y)?.closest?.('#tabs span');
      if (tab && tab.dataset.k !== kind) {
        resetMore();
        if (hoverTab !== tab) { hoverTab = tab; hoverAt = performance.now(); }
        else if (performance.now() - hoverAt > 350) { kind = tab.dataset.k; hoverTab = null; void load(); }
        return;
      }
      hoverTab = null;
      const i = ring.hitTest(point.x, point.y);
      if (i >= 0) ring.setHot(i);
      checkMore(i, point);
    } else if (e.type === 'leave') {
      hoverTab = null;
      cancelMoreTimer();
      clearTimeout(leaveTimer);
      leaveTimer = setTimeout(() => { if (!busy && !awaitingClick) void close(); }, 600);
    } else if (e.type === 'drop') {
      clearTimeout(leaveTimer);
      cancelMoreTimer();
      if (e.paths?.length) paths = e.paths;
      const point = toClient(e.position);
      const i = ring.hitTest(point.x, point.y);
      const item = loaded && i >= 0 ? ring.item(i) : null;
      if (loaded && (item?.more || nearPage(point))) {
        if (item?.more && !moreBlocked) ring.select(i);
        awaitingClick = true;
        resetMore();
        return;
      }
      if (!item) { void close(); return; }
      void apply(item);
    }
  });
})();
