/* Дерево мотиваций и поведения гоблинов (v3): рендер статического описания + динамики выборки. */
(function () {
  const STATUS_RU = { active: 'работает', v3: 'v3' };
  const TYPE_COLORS = {
    safety: '#a84a4a', loyalty: '#b89a4a', social: '#4a8ab8', sustenance: '#b8a04a',
    provision: '#4fa35a', dominance: '#c07a3a', service: '#8a7ad0'
  };
  const DRIVE_RU = {
    hunger: 'Голод', safety: 'Безопасность', greed: 'Жадность', loyalty: 'Лояльность',
    pack: 'Стая', bravado: 'Бравада', fatigue: 'Усталость', fear: 'Страх',
    thrift: 'Бережливость', comfort: 'Комфорт', ambition: 'Амбиции', duty: 'Долг'
  };
  const COUNTER_LABELS = [
    ['potion_bought', 'Куплено зелий'],
    ['potion_used', 'Выпито зелий'],
    ['gear_bought', 'Куплено снаряжения'],
    ['gear_upgraded', 'Улучшено снаряжения'],
    ['personal_gold_spent_shop', 'Личное золото в лавке'],
    ['personal_gold_spent_forge', 'Личное золото в кузне'],
    ['camp_shop_opened', 'Лавок открыто'],
    ['camp_tent_heal', 'Лечений в палатке'],
    ['caravan_spawned', 'Караванов прошло'],
    ['caravan_raided', 'Караванов ограблено'],
    ['mini_poi_found', 'Мини-POI найдено'],
    ['village_looted', 'Деревень ограблено'],
    ['enemy_passive_xp_tick', 'Тиков пассивного XP врагов'],
    ['enemy_level_up_passive', 'Уровней врагов (пассивно)']
  ];
  const state = { data: null, stats: null, error: '' };

  function esc(s) {
    return String(s == null ? '' : s).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
  }
  function fmt(v, digits) {
    const n = Number(v);
    if (!Number.isFinite(n)) return '—';
    return digits ? n.toFixed(digits) : String(Math.round(n));
  }
  function statusBadge(st) {
    if (!st) return '';
    return `<span class="mstatus mstatus-${esc(st)}">${esc(STATUS_RU[st] || st)}</span>`;
  }
  function chips(list, cls) {
    return (list || []).map(x => `<span class="mchip ${cls || ''}">${esc(x)}</span>`).join('');
  }

  function actionCountsFromStats(stats) {
    const out = {};
    if (!stats) return out;
    if (stats.actions) {
      for (const a of stats.actions) {
        const k = String(a.action || '');
        if (!k) continue;
        out[k] = (out[k] || 0) + Number(a.n || 0);
      }
    }
    if (stats.actionCounts) {
      for (const [k, v] of Object.entries(stats.actionCounts)) out[k] = Number(v || 0);
    }
    return out;
  }

  function renderRules(rules, actionCounts) {
    if (!rules || !rules.length) return '';
    return `<div class="mrules">${rules.map(r => {
      const n = r.action && actionCounts ? actionCounts[String(r.action).split(/[ /]/)[0]] : 0;
      return `<div class="mrule">
        <div class="mrule-cond">${esc(r.cond)}</div>
        <div class="mrule-arrow">→</div>
        <div class="mrule-act">
          <b>${esc(r.action_name || r.action)}</b>
          <code>${esc(r.action)}</code>
          ${statusBadge(r.status)}
          ${n ? `<span class="mcount" title="Наблюдений действия в выборке">${fmt(n)}</span>` : ''}
        </div>
        ${r.formula ? `<div class="mrule-formula">${esc(r.formula)}</div>` : ''}
      </div>`;
    }).join('')}</div>`;
  }

  function renderArchitecture(data) {
    return `<div class="march">${(data.architecture || []).map(a => `<div class="march-card">
      <b>${esc(a.title)}</b><div class="small">${esc(a.desc)}</div></div>`).join('')}</div>`;
  }

  function renderTree(data, actionCounts) {
    const branches = [...(data.branches || [])].sort((a, b) => Number(a.priority || 0) - Number(b.priority || 0));
    const root = data.root || {};
    return `<div class="mtree-wrap">
      <div class="mroot">
        <div class="mroot-kicker">КОРЕНЬ ДЕРЕВА</div>
        <div class="mroot-name">${esc(root.name || 'GoblinIntent')}</div>
        <div class="small">${esc(root.desc || '')}</div>
      </div>
      <div class="mbranches">
        ${branches.map(b => {
          const color = TYPE_COLORS[b.type] || '#4a7ab8';
          return `<div class="mbranch" style="--mcolor:${color}">
            <div class="mbranch-head">
              <span class="mprio">${esc(b.priority)}</span>
              <div><b>${esc(b.name)}</b> ${statusBadge(b.status)}<div class="small">${esc(b.summary)}</div></div>
            </div>
            <div class="mchips">${(b.drives || []).map(d => `<span class="mchip mchip-drive">${esc(DRIVE_RU[d] || d)} <small>${esc(d)}</small></span>`).join('')}</div>
            ${renderRules(b.rules, actionCounts)}
            <div class="mleaves">${(b.leaves || []).map(l => {
              const n = actionCounts ? Number(actionCounts[l] || 0) : 0;
              return `<span class="mleaf" title="${esc(l)}">${esc(l)}${n ? ` <b>${fmt(n)}</b>` : ''}</span>`;
            }).join('')}</div>
            <div class="mmech">${(b.mechanics || []).map(m => `<span class="mmech-tag">${esc(m)}</span>`).join('')}</div>
          </div>`;
        }).join('')}
      </div>
    </div>`;
  }

  function renderDrives(data, stats) {
    const avg = {};
    if (stats && stats.drives) for (const d of stats.drives) avg[String(d.name)] = Number(d.avg || 0);
    const hasAvg = Object.keys(avg).length > 0;
    return `<div class="mdrives">${(data.drives || []).map(d => {
      const v = avg[d.id];
      const known = Object.prototype.hasOwnProperty.call(avg, d.id);
      const pct = known ? Math.max(0, Math.min(100, Math.round(v * 100))) : 0;
      return `<div class="mdrive ${d.status === 'v3' ? 'mdrive-v3' : ''}">
        <div class="mdrive-head"><b>${esc(d.name)}</b> <span class="small">${esc(d.id)}</span> ${statusBadge(d.status)}</div>
        <div class="mdrive-cur">${known && hasAvg ? `${fmt(v, 2)} <span class="small">в выборке</span>` : (d.status === 'v3' ? '<span class="small">появится в v3</span>' : '<span class="small">нет снимка drives</span>')}</div>
        ${known && hasAvg ? `<div class="mdrive-track"><div class="mdrive-fill" style="width:${pct}%"></div></div>` : ''}
        <div class="small"><b>Формула:</b> ${esc(d.formula)}</div>
        <div class="small"><b>Источники:</b> ${esc(d.sources)}</div>
        <div class="small"><b>Влияет:</b> ${esc(d.affects)}</div>
      </div>`;
    }).join('')}</div>`;
  }

  function renderInfluences(data) {
    return `<div class="metrics-wrap"><table class="mtable mtable-left">
      <thead><tr><th>Механика</th><th>Статус</th><th>Драйвы</th><th>Листья/действия</th><th>Как влияет (формула / правило)</th><th>Где в коде</th></tr></thead>
      <tbody>${(data.influences || []).map(x => `<tr>
        <td><b>${esc(x.mechanic)}</b></td>
        <td>${statusBadge(x.status)}</td>
        <td>${esc(x.drives)}</td>
        <td><code>${esc(x.leaves)}</code></td>
        <td>${esc(x.formula)}</td>
        <td class="small"><code>${esc(x.where || '')}</code></td>
      </tr>`).join('')}</tbody></table></div>`;
  }

  function renderThresholds(data) {
    return `<div class="metrics-wrap"><table class="mtable mtable-left">
      <thead><tr><th>Порог / параметр</th><th>Значение</th><th>Что делает</th></tr></thead>
      <tbody>${(data.thresholds || []).map(t => `<tr><td><b>${esc(t.name)}</b></td><td><code>${esc(t.value)}</code></td><td>${esc(t.meaning)}</td></tr>`).join('')}</tbody></table></div>`;
  }

  function renderStats(stats) {
    if (!stats) return `<div class="small muted">Динамика выборки появится после загрузки данных дашборда. Само дерево и формулы статичны и не зависят от фильтров.</div>`;
    const blocks = [];
    if (stats.runs !== undefined) blocks.push(`<span class="mstat-pill">Прогонов в выборке: <b>${fmt(stats.runs)}</b></span>`);
    if (stats.counters && stats.counters.length) {
      const byName = {};
      for (const c of stats.counters) byName[String(c.name)] = c;
      const rows = COUNTER_LABELS.map(([id, label]) => {
        const c = byName[id];
        if (!c) return '';
        const avg = c.avg_value !== undefined ? Number(c.avg_value) : (Number(c.sum_value || 0) / Math.max(1, Number(stats.runs || 1)));
        const sum = c.sum_value !== undefined ? Number(c.sum_value) : undefined;
        return `<tr><td>${esc(label)}</td><td>${fmt(avg, 2)}</td><td>${sum !== undefined ? fmt(sum) : '—'}</td></tr>`;
      }).filter(Boolean).join('');
      if (rows) blocks.push(`<div class="metrics-wrap" style="margin-top:10px;"><table class="mtable"><thead><tr><th style="text-align:left;">Новые механики в выборке</th><th>Ср. на прогон</th><th>Сумма</th></tr></thead><tbody>${rows}</tbody></table></div>`);
    }
    if (stats.actions && stats.actions.length) {
      const top = [...stats.actions].sort((a, b) => Number(b.n || 0) - Number(a.n || 0)).slice(0, 16);
      const max = Math.max(1, ...top.map(x => Number(x.n || 0)));
      blocks.push(`<div style="margin-top:10px;"><div class="small" style="margin-bottom:6px;">Частота действий в выборке (decision_events, топ-16)</div>${top.map(x => {
        const w = Math.round(100 * Number(x.n || 0) / max);
        return `<div class="mstat-row"><span><code>${esc(x.action)}</code> <span class="small">${esc(x.reason || '')}</span></span><span class="mstat-track"><span class="mstat-fill" style="width:${w}%"></span></span><b>${fmt(x.n)}</b></div>`;
      }).join('')}</div>`);
    }
    if (!blocks.length) return `<div class="small muted">В переданной выборке нет счётчиков новых механик или действий.</div>`;
    return blocks.join('');
  }

  function render() {
    const containers = document.querySelectorAll('[data-motivation-tree]');
    if (!containers.length) return;
    if (state.error) {
      containers.forEach(c => { c.innerHTML = `<div class="muted">Не удалось загрузить motivation_tree.json: ${esc(state.error)}</div>`; });
      return;
    }
    const data = state.data;
    if (!data) return;
    const actionCounts = actionCountsFromStats(state.stats);
    const html = `
      <div class="mpanel-head">
        <div><b>${esc(data.title || 'Дерево мотиваций')}</b> <span class="small">v${esc(data.version || '')} · ${esc(data.updated || '')}</span></div>
        <div class="small">${esc(data.subtitle || '')}</div>
      </div>
      <div class="manswer"><b>Это гибрид?</b> ${esc(data.hybrid_answer || '')}</div>
      <h3 style="margin:14px 0 8px 0;">Как устроено решение</h3>
      ${renderArchitecture(data)}
      <h3 style="margin:16px 0 8px 0;">Дерево: от намерения к действию</h3>
      <div class="small muted" style="margin-bottom:8px;">${esc(data.v3_note || '')}</div>
      ${renderTree(data, actionCounts)}
      <h3 style="margin:16px 0 8px 0;">Драйвы: что движет гоблином</h3>
      ${renderDrives(data, state.stats)}
      <h3 style="margin:16px 0 8px 0;">Что и как влияет на логику поведения</h3>
      ${renderInfluences(data)}
      <h3 style="margin:16px 0 8px 0;">Пороги, формулы и тайминги</h3>
      ${renderThresholds(data)}
      <h3 style="margin:16px 0 8px 0;">Динамика по текущей выборке</h3>
      <div class="mstats">${renderStats(state.stats)}</div>`;
    containers.forEach(c => { c.innerHTML = html; });
  }

  async function init() {
    const containers = document.querySelectorAll('[data-motivation-tree]');
    if (!containers.length) return;
    try {
      const r = await fetch('/motivation_tree.json', { cache: 'no-store' });
      if (!r.ok) throw new Error('HTTP ' + r.status);
      state.data = await r.json();
    } catch (e) {
      state.error = String(e && e.message ? e.message : e);
    }
    render();
  }

  function setStats(stats) {
    state.stats = stats || null;
    if (state.data) render();
  }

  window.MotivationTree = { setStats, render, init, getData: () => state.data };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();
