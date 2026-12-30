/* Кривые отклика (scripts/goblin_curves.gd) и пресеты характеров (scripts/goblin_profile.gd).
   Рендер статического описания из curves.json: графики кривых, где они подключены в коде,
   таблица пресетов и честный статус «работает / не подключено». */
(function () {
  const state = { data: null, error: '', params: {} };

  function esc(s) {
    return String(s == null ? '' : s).replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
  }

  /* Точное зеркало scripts/goblin_curves.gd (те же формулы и дефолты). */
  const CURVES = {
    clamp01: (x) => Math.min(1, Math.max(0, x)),
    linear: (x, y0 = 0, y1 = 1) => { const t = CURVES.clamp01(x); return y0 + (y1 - y0) * t; },
    quadratic: (x, exponent = 2) => Math.pow(CURVES.clamp01(x), Math.max(0.05, exponent)),
    inverse: (x, exponent = 1) => Math.pow(Math.max(0, 1 - CURVES.clamp01(x)), Math.max(0.05, exponent)),
    exp_decay: (x, rate = 5) => CURVES.clamp01(Math.exp(-Math.max(0, rate) * CURVES.clamp01(x))),
    bell: (x, midpoint = 0.5, width = 0.2) => {
      const v = CURVES.clamp01(x);
      if (width <= 0.0001) return Math.abs(v - midpoint) <= 0.0001 ? 1 : 0;
      const d = (v - midpoint) / width;
      return CURVES.clamp01(Math.exp(-d * d));
    },
    threshold: (x, t = 0.5, softness = 0.05) => {
      const v = CURVES.clamp01(x);
      if (softness <= 0) return v >= t ? 1 : 0;
      const a = t - softness, b = t + softness;
      if (b <= a) return v >= t ? 1 : 0;
      const u = CURVES.clamp01((v - a) / (b - a));
      return u * u * (3 - 2 * u);
    }
  };

  const CURVE_RU = {
    clamp01: 'Ограничение 0..1', linear: 'Линейная', quadratic: 'Степенная',
    inverse: 'Обратная', exp_decay: 'Экспон. затухание', bell: 'Колокол', threshold: 'Порог'
  };

  function paramsOf(fn) {
    const saved = state.params[fn.name] || {};
    const out = {};
    (fn.params || []).forEach(p => { out[p.name] = Number.isFinite(saved[p.name]) ? saved[p.name] : p.default; });
    return out;
  }

  function evalCurve(fn, x) {
    const p = paramsOf(fn);
    const order = (fn.params || []).map(q => p[q.name]);
    return CURVES[fn.name](x, ...order);
  }

  /* График кривой: SVG-полилиния, сетка 0/0.5/1, подпись значений. */
  function curveSvg(fn) {
    const W = 260, H = 150, L = 34, R = 10, T = 10, B = 24;
    const pw = W - L - R, ph = H - T - B;
    const px = x => L + x * pw;
    const py = y => T + (1 - y) * ph;
    let path = '';
    const N = 64;
    for (let i = 0; i <= N; i++) {
      const x = i / N;
      const y = Math.min(1, Math.max(0, evalCurve(fn, x)));
      path += (i ? ' L ' : 'M ') + px(x).toFixed(1) + ' ' + py(y).toFixed(1);
    }
    let g = '';
    [0, 0.25, 0.5, 0.75, 1].forEach(v => {
      g += `<line x1="${L}" y1="${py(v)}" x2="${L + pw}" y2="${py(v)}" stroke="#2a3442" stroke-width="1"/>`;
      g += `<text x="${L - 5}" y="${py(v) + 3}" fill="#9aa7b4" font-size="9" text-anchor="end">${v}</text>`;
    });
    [0, 0.5, 1].forEach(v => {
      g += `<line x1="${px(v)}" y1="${T}" x2="${px(v)}" y2="${T + ph}" stroke="#2a3442" stroke-width="1"/>`;
      g += `<text x="${px(v)}" y="${H - 8}" fill="#9aa7b4" font-size="9" text-anchor="middle">${v}</text>`;
    });
    return `<svg viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">
      ${g}
      <path d="${path}" fill="none" stroke="#7cc36a" stroke-width="2"/>
      <text x="${L + pw}" y="${T + 10}" fill="#9aa7b4" font-size="9" text-anchor="end">x → 0..1</text>
    </svg>`;
  }

  function slidersHtml(fn) {
    const p = paramsOf(fn);
    if (!fn.params || !fn.params.length) return '<div class="small muted">Параметров нет.</div>';
    return fn.params.map(q => {
      const v = p[q.name];
      return `<label class="curve-slider">
        <span>${esc(q.name)} = <b>${v}</b></span>
        <input type="range" min="${q.min}" max="${q.max}" step="${q.step}" value="${v}"
          data-fn="${esc(fn.name)}" data-param="${esc(q.name)}" />
      </label>`;
    }).join('');
  }

  function renderFunctions(data) {
    return `<div class="curve-grid">` + data.functions.map(fn => `
      <div class="metric-block curve-card" data-curve="${esc(fn.name)}">
        <div class="metric-title">
          <span>${esc(fn.name)} <span class="muted">(${esc(CURVE_RU[fn.name] || '')})</span></span>
          <span class="badge ${fn.wired ? 'b-ok' : 'b-warn'}">${fn.wired ? 'подключено' : 'не подключено'}</span>
        </div>
        <div class="small muted" style="margin-bottom:4px;">${esc(fn.formula)}</div>
        <div class="small" style="margin-bottom:6px;">${esc(fn.desc)}</div>
        <div class="curve-plot">${curveSvg(fn)}</div>
        <div class="curve-sliders">${slidersHtml(fn)}</div>
        <div class="small" style="margin-top:6px;">
          ${fn.usage && fn.usage.length
            ? '<b>Используется в:</b> ' + fn.usage.map(u => `<code>${esc(u)}</code>`).join(', ')
            : '<span class="muted">В gameplay-коде пока не вызывается (только тесты).</span>'}
        </div>
      </div>`).join('') + `</div>`;
  }

  function renderDrives(data) {
    if (!data.drives || !data.drives.length) return '';
    return `<table class="heatmap"><thead><tr><th>Драйв / величина</th><th>Кривая</th><th>Формула</th><th>Где в коде</th></tr></thead><tbody>` +
      data.drives.map(d => `<tr>
        <td><code>${esc(d.name)}</code></td>
        <td><code>${esc(d.curve)}</code></td>
        <td class="small">${esc(d.expr)}</td>
        <td class="small muted">${esc(d.where)}</td>
      </tr>`).join('') + `</tbody></table>`;
  }

  function renderPersonalities(data) {
    const curveNames = ['fear', 'hunger', 'greed', 'work'];
    const rows = data.personalities.map(p => {
      const cells = curveNames.map(c => `<td><span class="mchip">${esc(p.curves[c])}</span></td>`).join('');
      const w = p.weights;
      const flee = p.flee;
      return `<tr>
        <td><b>${esc(p.ru)}</b> <span class="muted">${esc(p.name)}</span></td>
        ${cells}
        <td>${w.greed_base}</td><td>${w.loyalty_mult}</td>
        <td>${(flee.hp_delta >= 0 ? '+' : '') + flee.hp_delta}</td>
        <td>${(flee.morale_delta >= 0 ? '+' : '') + flee.morale_delta}</td>
        <td class="small muted">${w.carry_weight} / ${w.raid_weight} / ${w.loot_weight} / ${w.bravado_weight}</td>
      </tr>`;
    }).join('');
    return `<table class="heatmap"><thead><tr>
      <th>Характер</th>
      <th>кривая fear</th><th>кривая hunger</th><th>кривая greed</th><th>кривая work</th>
      <th>greed_base</th><th>loyalty_mult</th><th>flee HP Δ</th><th>flee morale Δ</th>
      <th>веса carry/raid/loot/bravado</th>
    </tr></thead><tbody>${rows}</tbody></table>`;
  }

  function renderWiring(data) {
    const w = data.wiring || {};
    const li = (x, ok) => `<li><span class="badge ${ok ? 'b-ok' : 'b-warn'}">${ok ? 'работает' : 'не подключено'}</span>
      <b>${esc(x.item)}</b> <span class="small muted">${esc(x.where || x.note || '')}</span></li>`;
    return `<div class="curve-wiring">
      <div><h4>Подключено к коду</h4><ul>${(w.wired || []).map(x => li(x, true)).join('')}</ul></div>
      <div><h4>Объявлено, но ещё не применяется</h4><ul>${(w.not_wired || []).map(x => li(x, false)).join('')}</ul></div>
    </div>`;
  }

  function render() {
    const containers = document.querySelectorAll('[data-curves]');
    if (!containers.length) return;
    if (state.error) {
      containers.forEach(c => { c.innerHTML = `<div class="muted">Не удалось загрузить curves.json: ${esc(state.error)}</div>`; });
      return;
    }
    const data = state.data;
    if (!data) return;
    const html = `
      <div class="mpanel-head">
        <div><b>${esc(data.title || 'Кривые отклика')}</b> <span class="small">v${esc(data.version || '')} · ${esc(data.updated || '')}</span></div>
        <div class="small">${esc((data.sources || {}).curves || '')} · ${esc((data.sources || {}).profile || '')}</div>
      </div>
      <p class="small muted">Чистые функции отклика 0..1 (здесь можно крутить параметры и смотреть форму) и пресеты характеров. Бейджи показывают, что реально влияет на gameplay, а что пока только объявлено в таблицах.</p>
      <h3 style="margin:14px 0 8px 0;">Функции кривых</h3>
      ${renderFunctions(data)}
      <h3 style="margin:16px 0 8px 0;">Где кривые подключены в драйвах</h3>
      ${renderDrives(data)}
      <h3 style="margin:16px 0 8px 0;">Пресеты характеров (goblin_profile.gd)</h3>
      ${renderPersonalities(data)}
      <h3 style="margin:16px 0 8px 0;">Статус подключения</h3>
      ${renderWiring(data)}`;
    containers.forEach(c => { c.innerHTML = html; bindSliders(c); });
  }

  function bindSliders(root) {
    root.querySelectorAll('input[type=range][data-fn]').forEach(inp => {
      inp.addEventListener('input', () => {
        const fnName = inp.getAttribute('data-fn');
        const pname = inp.getAttribute('data-param');
        if (!state.params[fnName]) state.params[fnName] = {};
        state.params[fnName][pname] = Number(inp.value);
        const fn = (state.data.functions || []).find(f => f.name === fnName);
        const card = root.querySelector(`[data-curve="${fnName}"]`);
        if (fn && card) {
          card.querySelector('.curve-plot').innerHTML = curveSvg(fn);
          const span = inp.closest('label').querySelector('b');
          if (span) span.textContent = inp.value;
        }
      });
    });
  }

  async function init() {
    const containers = document.querySelectorAll('[data-curves]');
    if (!containers.length) return;
    try {
      const r = await fetch('/curves.json', { cache: 'no-store' });
      if (!r.ok) throw new Error('HTTP ' + r.status);
      state.data = await r.json();
    } catch (e) {
      state.error = String(e && e.message ? e.message : e);
    }
    render();
  }

  window.CurvesPanel = { init, render, getData: () => state.data };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => init());
  else init();
})();
