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

  function rectPoint(node, toward) {
    const dx = toward.x - node.x, dy = toward.y - node.y;
    const len = Math.hypot(dx, dy) || 1;
    const ux = dx / len, uy = dy / len;
    const hw = (node.w || 200) / 2 + 5, hh = (node.h || 60) / 2 + 5;
    const tx = Math.abs(ux) > 1e-6 ? hw / Math.abs(ux) : 1e9;
    const ty = Math.abs(uy) > 1e-6 ? hh / Math.abs(uy) : 1e9;
    const t = Math.min(tx, ty);
    return { x: node.x + ux * t, y: node.y + uy * t };
  }

  function quadPoint(p0, c, p1, t) {
    const u = 1 - t;
    return { x: u * u * p0.x + 2 * u * t * c.x + t * t * p1.x, y: u * u * p0.y + 2 * u * t * c.y + t * t * p1.y };
  }

  function renderGraph(data) {
    const g = data.graph;
    if (!g || !Array.isArray(g.nodes) || !g.nodes.length) return '';
    const W = Number(g.width || 1200), H = Number(g.height || 760);
    const byId = {};
    g.nodes.forEach(n => { byId[n.id] = n; });
    const kinds = g.edge_kinds || {};
    const kindMeta = k => (kinds[k] || { label: k, color: '#8a97a4', dash: '' });
    const dynEdges = (g.edges || []).filter(e => e.kind !== 'priority');
    const dynNumbers = {};
    dynEdges.forEach((e, i) => { dynNumbers[e.id] = i + 1; });
    const markers = Object.keys(kinds).map(k => {
      const m = kindMeta(k);
      return `<marker id="mg-arrow-${esc(k)}" viewBox="0 0 10 10" refX="8.5" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="${esc(m.color)}"/></marker>`;
    }).join('');
    const pairCount = {};
    const edgePositions = [];
    (g.edges || []).forEach(e => {
      const a = byId[e.from], b = byId[e.to];
      if (!a || !b) return;
      const key = [e.from, e.to].sort().join('|');
      const j = pairCount[key] || 0;
      pairCount[key] = j + 1;
      let bend = 0;
      if (e.kind !== 'priority') {
        const dir = e.from < e.to ? 1 : -1;
        const mag = (j % 2 === 0 ? 1 : -1) * (0.13 + 0.06 * Math.floor(j / 2));
        bend = dir * mag;
      }
      const dx = b.x - a.x, dy = b.y - a.y;
      const dist = Math.hypot(dx, dy) || 1;
      const nx = -dy / dist, ny = dx / dist;
      const ctrl = { x: (a.x + b.x) / 2 + nx * bend * dist, y: (a.y + b.y) / 2 + ny * bend * dist };
      const s = rectPoint(a, ctrl);
      const end = rectPoint(b, ctrl);
      edgePositions.push(Object.assign({}, e, { s, c: ctrl, end }));
    });
    edgePositions.sort((x, y) => (x.kind === 'priority' ? 0 : 1) - (y.kind === 'priority' ? 0 : 1));
    const edgesSvg = edgePositions.map(ep => {
      const m = kindMeta(ep.kind);
      const pathD = `M ${ep.s.x.toFixed(1)} ${ep.s.y.toFixed(1)} Q ${ep.c.x.toFixed(1)} ${ep.c.y.toFixed(1)} ${ep.end.x.toFixed(1)} ${ep.end.y.toFixed(1)}`;
      const mid = quadPoint(ep.s, ep.c, ep.end, 0.5);
      const dash = m.dash ? ` stroke-dasharray="${esc(m.dash)}"` : '';
      if (ep.kind === 'priority') {
        return `<g class="medge k-priority" data-edge-id="${esc(ep.id)}" data-from="${esc(ep.from)}" data-to="${esc(ep.to)}" data-kind="${esc(ep.kind)}">
          <path class="mpath" d="${pathD}" stroke="${esc(m.color)}"${dash} marker-end="url(#mg-arrow-${esc(ep.kind)})"><title>${esc(ep.desc || '')}</title></path>
        </g>`;
      }
      const num = dynNumbers[ep.id];
      const label = ep.short || '';
      return `<g class="medge k-${esc(ep.kind)}" data-edge-id="${esc(ep.id)}" data-from="${esc(ep.from)}" data-to="${esc(ep.to)}" data-kind="${esc(ep.kind)}">
        <path class="mpath" d="${pathD}" stroke="${esc(m.color)}"${dash} marker-end="url(#mg-arrow-${esc(ep.kind)})"><title>${esc(ep.desc || label)}</title></path>
        <g class="medge-badge"><circle cx="${mid.x.toFixed(1)}" cy="${mid.y.toFixed(1)}" r="9" stroke="${esc(m.color)}"></circle><text x="${mid.x.toFixed(1)}" y="${mid.y.toFixed(1)}">${num}</text></g>
        <text class="medge-label" x="${mid.x.toFixed(1)}" y="${(mid.y - 14).toFixed(1)}">${esc(label)}</text>
      </g>`;
    }).join('');
    const nodesSvg = g.nodes.map(n => {
      const w = Number(n.w || 210), h = Number(n.h || 64);
      const color = n.kind === 'root' ? '#4a8ab8' : (TYPE_COLORS[n.type] || '#4a7ab8');
      const prio = n.prio
        ? `<circle class="mnode-prio-bg" cx="${-w / 2 + 17}" cy="${-h / 2 + 17}" r="10" fill="${color}"></circle><text class="mnode-prio" x="${-w / 2 + 17}" y="${-h / 2 + 17}">P${esc(n.prio)}</text>`
        : '';
      return `<g class="mnode ${n.kind === 'root' ? 'mnode-root' : 'mnode-branch'}" data-node="${esc(n.id)}" transform="translate(${n.x} ${n.y})">
        <rect x="${-w / 2}" y="${-h / 2}" width="${w}" height="${h}" rx="14" stroke="${color}"></rect>
        ${prio}
        <text class="mnode-label" x="${n.prio ? 6 : 0}" y="-5">${esc(n.label)}</text>
        <text class="mnode-sub" x="${n.prio ? 6 : 0}" y="13">${esc(n.sub || '')}</text>
      </g>`;
    }).join('');
    const legend = Object.keys(kinds).map(k => {
      const m = kindMeta(k);
      return `<span class="mlegend-item"><span class="mlegend-line" style="border-color:${esc(m.color)};border-top-style:${m.dash ? 'dashed' : 'solid'}"></span>${esc(m.label)}</span>`;
    }).join('');
    const rows = (g.edges || []).filter(e => e.kind !== 'priority').map(e => {
      const m = kindMeta(e.kind);
      return `<tr class="mgraph-tr" data-edge-id="${esc(e.id)}" data-from="${esc(e.from)}" data-to="${esc(e.to)}">
        <td><b>${dynNumbers[e.id]}</b></td>
        <td>${esc((byId[e.from] || {}).label || e.from)}</td>
        <td>${esc((byId[e.to] || {}).label || e.to)}</td>
        <td><span class="medge-kind" style="border-color:${esc(m.color)};color:${esc(m.color)}">${esc(m.label)}</span></td>
        <td><b>${esc(e.short || '')}</b><div class="small">${esc(e.desc || '')}</div></td>
      </tr>`;
    }).join('');
    return `<div class="mgraph-wrap">
      <div class="mgraph-head"><b>${esc(g.title || 'Граф переходов')}</b><span class="small">${esc(g.desc || '')}</span></div>
      <div class="mgraph-toolbar"><div class="mgraph-legend">${legend}</div><button class="secondary mgraph-reset" type="button">Сбросить фокус</button></div>
      <div class="mgraph-canvas">
        <svg class="mgraph-svg" viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(g.title || 'Граф переходов')}">
          <defs>${markers}</defs>
          <g class="medges">${edgesSvg}</g>
          <g class="mnodes">${nodesSvg}</g>
        </svg>
      </div>
      <div class="mgraph-info small">Наведите или нажмите на ветвь, стрелку или строку таблицы ниже — покажем условие перехода и подсветим связи.</div>
      <details class="mgraph-tables" open><summary>Переходы между ветвями (${dynEdges.length})</summary>
        <div class="metrics-wrap mgraph-table"><table class="mtable mtable-left mgraph-transitions">
          <thead><tr><th>#</th><th>Откуда</th><th>Куда</th><th>Тип</th><th>Условие / что происходит</th></tr></thead>
          <tbody>${rows}</tbody>
        </table></div>
      </details>
    </div>`;
  }

  function bindGraph(container) {
    const g = state.data && state.data.graph;
    const svg = container.querySelector('.mgraph-svg');
    if (!g || !svg) return;
    const byId = {};
    (g.nodes || []).forEach(n => { byId[n.id] = n; });
    const kinds = g.edge_kinds || {};
    const kindLabel = k => ((kinds[k] || {}).label || k);
    const kindColor = k => ((kinds[k] || {}).color || '#9aa7b4');
    const info = container.querySelector('.mgraph-info');
    const resetBtn = container.querySelector('.mgraph-reset');
    const edges = Array.from(svg.querySelectorAll('.medge'));
    const nodes = Array.from(svg.querySelectorAll('.mnode'));
    const rows = Array.from(container.querySelectorAll('.mgraph-tr'));
    const help = info ? info.innerHTML : '';
    let focus = null;
    const rowNum = id => {
      const b = container.querySelector(`.mgraph-tr[data-edge-id="${id}"] td b`);
      return b ? b.textContent : '';
    };
    function apply() {
      const activeEdges = new Set();
      const activeNodes = new Set();
      if (focus && focus.type === 'node') {
        activeNodes.add(focus.id);
        edges.forEach(el => {
          if (el.dataset.from === focus.id || el.dataset.to === focus.id) activeEdges.add(el.dataset.edgeId);
        });
        edges.forEach(el => {
          if (activeEdges.has(el.dataset.edgeId)) {
            activeNodes.add(el.dataset.from);
            activeNodes.add(el.dataset.to);
          }
        });
      } else if (focus && focus.type === 'edge') {
        const e = edges.find(el => el.dataset.edgeId === focus.id);
        if (e) {
          activeEdges.add(e.dataset.edgeId);
          activeNodes.add(e.dataset.from);
          activeNodes.add(e.dataset.to);
        }
      }
      svg.classList.toggle('has-focus', activeEdges.size > 0 || activeNodes.size > 0);
      edges.forEach(el => el.classList.toggle('active', activeEdges.has(el.dataset.edgeId)));
      nodes.forEach(el => el.classList.toggle('active', activeNodes.has(el.dataset.node)));
      rows.forEach(r => r.classList.toggle('active', activeEdges.has(r.dataset.edgeId)));
      if (!info) return;
      if (!focus) { info.innerHTML = help; return; }
      if (focus.type === 'node') {
        const n = byId[focus.id] || { label: focus.id };
        const rel = (g.edges || []).filter(e => e.kind !== 'priority' && (e.from === focus.id || e.to === focus.id));
        const items = rel.map(e => {
          const dir = e.from === focus.id ? '→' : '←';
          return `<div class="medge-line"><span class="medge-num" style="border-color:${kindColor(e.kind)}">${esc(rowNum(e.id))}</span><span class="medge-dir" style="color:${kindColor(e.kind)}">${dir}</span><span><b>${esc((byId[e.from] || {}).label || e.from)} → ${esc((byId[e.to] || {}).label || e.to)}</b> <span class="medge-kind" style="border-color:${kindColor(e.kind)};color:${kindColor(e.kind)}">${esc(kindLabel(e.kind))}</span><div class="small">${esc(e.short || '')}: ${esc(e.desc || '')}</div></span></div>`;
        }).join('') || '<div class="small muted">У этой ветви нет переходов в графе.</div>';
        info.innerHTML = `<div class="mgraph-info-title"><b>${esc(n.label || focus.id)}</b>${n.sub ? ` <span class="small">${esc(n.sub)}</span>` : ''} <span class="small">· переходов: ${rel.length}</span></div>${items}`;
      } else {
        const e = (g.edges || []).find(x => x.id === focus.id);
        if (e) {
          info.innerHTML = `<div class="mgraph-info-title"><span class="medge-num" style="border-color:${kindColor(e.kind)}">${esc(rowNum(e.id))}</span> <b>${esc((byId[e.from] || {}).label || e.from)} → ${esc((byId[e.to] || {}).label || e.to)}</b> <span class="medge-kind" style="border-color:${kindColor(e.kind)};color:${kindColor(e.kind)}">${esc(kindLabel(e.kind))}</span></div><div class="small"><b>${esc(e.short || '')}</b> — ${esc(e.desc || '')}</div>`;
        }
      }
    }
    nodes.forEach(el => el.addEventListener('click', ev => {
      ev.stopPropagation();
      const id = el.dataset.node;
      focus = (focus && focus.type === 'node' && focus.id === id) ? null : { type: 'node', id };
      apply();
    }));
    edges.forEach(el => el.addEventListener('click', ev => {
      ev.stopPropagation();
      if (el.dataset.kind === 'priority') return;
      const id = el.dataset.edgeId;
      focus = (focus && focus.type === 'edge' && focus.id === id) ? null : { type: 'edge', id };
      apply();
    }));
    rows.forEach(r => r.addEventListener('click', () => {
      const id = r.dataset.edgeId;
      focus = (focus && focus.type === 'edge' && focus.id === id) ? null : { type: 'edge', id };
      apply();
    }));
    if (resetBtn) resetBtn.addEventListener('click', ev => { ev.stopPropagation(); focus = null; apply(); });
    svg.addEventListener('click', () => { if (focus) { focus = null; apply(); } });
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
      ${renderGraph(data)}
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
    containers.forEach(c => { c.innerHTML = html; bindGraph(c); });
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
