/* Аналитическая сводка по прогонам Goblin King (dashboard /api/analytics). */
const PALETTE = ['#7cc36a', '#4aa3df', '#e0a84a', '#d96a8f', '#9b7ede', '#4dc7b5', '#e07a5f', '#b8d15a', '#c56cf0', '#66c2a5', '#e6c84f', '#7f9cf5'];
const SCENARIO_RU = {
  mixed: 'Смешанный (mixed)', escort: 'Сопровождение (escort)', idle: 'Простой (idle)', combat: 'Бой (combat)',
  peaceful_300: 'Мирная жизнь (peaceful_300)', lair: 'Штурм логова (lair)', camp: 'Стоянка (camp)',
  long_run: 'Длинный прогон (long_run)', village_raid: 'Грабёж деревни (village_raid)',
  punitive_expedition: 'Каратели (punitive_expedition)',
  bot_aggressive: 'Бот: агрессивный', bot_balanced: 'Бот: сбалансированный', bot_stealth: 'Бот: скрытный',
  live_play: 'Живой прогон'
};
const UPGRADE_RU = {
  padded_litter: 'Мягкие подушки', royal_coin_purse: 'Королевский кошель', hearty_stew_pot: 'Сытная похлёбка',
  reinforced_straps: 'Усиленные ремни', war_drum_skin: 'Кожа барабана', iron_frame: 'Железный каркас',
  repair_kit: 'Походный ремкомплект', royal_banner: 'Королевское знамя', watchtower: 'Страж короны',
  guardian_plate: 'Латы стража', guardian_arrows: 'Королевские стрелы'
};
const CLASS_COLORS = ['#7cc36a','#4aa3df','#e0a84a','#d96a8f','#9b7ede','#4dc7b5','#e07a5f','#b8d15a','#c56cf0','#66c2a5'];
const OUTCOME_COLORS = { win: '#5aa35a', loss: '#c0504d', time_limit: '#c9a44a', other: '#6b7280' };
const state = { data: null, source: '', scenario: '', fromTs: null, toTs: null, compare: false, active: new Set(), colors: {}, selectedRunId: null, view: null, batchNotes: {} };

function el(id) { return document.getElementById(id); }
function esc(s) { return String(s ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;'); }
function num(v) { const n = Number(v); return Number.isFinite(n) ? n : 0; }
function avg(arr) { if (!arr.length) return 0; return arr.reduce((a, b) => a + b, 0) / arr.length; }
function median(arr) { if (!arr.length) return 0; const a = [...arr].sort((x, y) => x - y); const m = Math.floor(a.length / 2); return a.length % 2 ? a[m] : (a[m - 1] + a[m]) / 2; }
function fmt0(v) { if (v === null || v === undefined || !Number.isFinite(Number(v))) return '—'; return Math.round(Number(v)).toLocaleString('ru-RU'); }
function fmt1(v) { if (v === null || v === undefined || !Number.isFinite(Number(v))) return '—'; return Number(v).toLocaleString('ru-RU', { maximumFractionDigits: 1, minimumFractionDigits: 0 }); }
function fmtPct(v) { if (v === null || v === undefined || !Number.isFinite(Number(v))) return '—'; return Number(v).toFixed(1) + '%'; }

function groupTitle(g) {
  if (g === 'A') return 'Пачка A';
  if (g === 'B') return 'Пачка B';
  if (g === 'live_play') return 'Живой прогон';
  const m = String(g).match(/^(bot_[a-z]+)@(\d+)$/);
  if (m) return (SCENARIO_RU[m[1]] || m[1]) + ' · ' + m[2] + 'с';
  const m2 = String(g).match(/^(.+)@(\d+)$/);
  if (m2) return (SCENARIO_RU[m2[1]] || m2[1]) + ' · ' + m2[2] + 'с';
  return SCENARIO_RU[g] || g;
}
function shortGroup(g) {
  if (g === 'A') return 'Пачка A';
  if (g === 'B') return 'Пачка B';
  const m = String(g).match(/^(bot_[a-z]+)@(\d+)$/);
  if (m) return (SCENARIO_RU[m[1]] || m[1]).replace('Бот: ', '') + ' ' + m[2] + 'с';
  if (g === 'live_play') return 'Живой';
  return groupTitle(g);
}
function groupColor(g) { if (g === 'A') return '#4aa3df'; if (g === 'B') return '#e0a84a'; return state.colors[g] || PALETTE[0]; }

async function api(path) {
  const r = await fetch(path, { headers: { 'Content-Type': 'application/json' } });
  return await r.json();
}

function presentGroups(runs) {
  const counts = {};
  runs.forEach(r => { counts[r.group] = (counts[r.group] || 0) + 1; });
  return Object.keys(counts).sort((a, b) => counts[b] - counts[a] || a.localeCompare(b)).map(g => ({ key: g, n: counts[g] }));
}

function defaultActive(groups) {
  const s = new Set();
  const pick = groups.filter(g => g.n >= 3 || g.key === 'live_play').slice(0, 8);
  (pick.length ? pick : groups.slice(0, 1)).forEach(g => s.add(g.key));
  return s;
}

function runTsMs(r) { return num(r.ts) * 1000; }
function parseInputTs(v) {
  if (!v) return null;
  const t = new Date(v).getTime();
  return Number.isFinite(t) ? t : null;
}
function fmtLocalInput(ms) {
  const d = new Date(ms);
  const pad = n => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`;
}
function fmtRunTime(r) {
  if (!num(r.ts)) return '—';
  const d = new Date(num(r.ts) * 1000);
  return d.toLocaleString('ru-RU', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
}
function periodText(fromTs, toTs) {
  const f = v => v === null || v === undefined ? '…' : new Date(v).toLocaleString('ru-RU', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
  if (fromTs === null && toTs === null) return 'всё время';
  return `${f(fromTs)} — ${f(toTs)}`;
}
function dateShort(ms) {
  return new Date(ms).toLocaleDateString('ru-RU', { day: '2-digit', month: '2-digit' });
}
function dateTimeShort(ms) {
  const d = new Date(ms);
  const pad = n => String(n).padStart(2, '0');
  return `${pad(d.getDate())}.${pad(d.getMonth() + 1)} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}
function runsRange(runs) {
  const ts = runs.map(r => runTsMs(r)).filter(t => t > 0);
  if (!ts.length) return null;
  return { min: Math.min(...ts), max: Math.max(...ts), n: runs.length };
}
function formatRange(r, short) {
  if (!r) return 'нет даты';
  const sameDay = dateShort(r.min) === dateShort(r.max);
  if (short) return sameDay ? dateShort(r.min) : `${dateShort(r.min)}–${dateShort(r.max)}`;
  if (sameDay) return `${dateTimeShort(r.min)}–${dateTimeShort(r.max).slice(6)}`;
  return `${dateTimeShort(r.min)} — ${dateTimeShort(r.max)}`;
}
function groupDateRange(g) {
  return formatRange(runsRange(state.data.runs.filter(r => r.group === g)), false);
}
function groupDateRangeShort(g) {
  return formatRange(runsRange(state.data.runs.filter(r => r.group === g)), true);
}
function scenarioDateRange(sc) {
  return formatRange(runsRange(state.data.runs.filter(r => r.scenario === sc)), false);
}
function groupLastTs(g) {
  const r = runsRange(state.data.runs.filter(x => x.group === g));
  return r ? r.max : 0;
}
function sortGroupsByDate(list) {
  return [...list].sort((a, b) => {
    const ka = a.key !== undefined ? a.key : a;
    const kb = b.key !== undefined ? b.key : b;
    const na = a.n !== undefined ? a.n : 0;
    const nb = b.n !== undefined ? b.n : 0;
    return groupLastTs(kb) - groupLastTs(ka) || nb - na || String(ka).localeCompare(String(kb));
  });
}
function inPeriod(r, fromTs, toTs) {
  const t = runTsMs(r);
  if (fromTs !== null && t < fromTs) return false;
  if (toTs !== null && t > toTs) return false;
  return true;
}
function filteredBaseRuns() {
  let runs = state.data.runs.filter(r => (!state.source || r.source === state.source) && (!state.scenario || r.scenario === state.scenario));
  if (!state.compare) runs = runs.filter(r => inPeriod(r, state.fromTs, state.toTs));
  return runs;
}
function batchFilter(prefix) {
  const grp = el(prefix + 'Group').value;
  const tag = el(prefix + 'Tag').value;
  const src = el(prefix + 'Source').value;
  const from = parseInputTs(el(prefix + 'From').value);
  const to = parseInputTs(el(prefix + 'To').value);
  return state.data.runs.filter(r =>
    (!grp || r.group === grp) &&
    (!tag || (r.tags || []).includes(tag)) &&
    (!src || r.source === src) &&
    inPeriod(r, from, to)
  );
}
function batchFilterNoPeriod(prefix) {
  const grp = el(prefix + 'Group').value;
  const tag = el(prefix + 'Tag').value;
  const src = el(prefix + 'Source').value;
  return state.data.runs.filter(r =>
    (!grp || r.group === grp) &&
    (!tag || (r.tags || []).includes(tag)) &&
    (!src || r.source === src)
  );
}
function batchRangeText(runs) {
  const ts = runs.map(r => runTsMs(r)).filter(t => t > 0);
  if (!ts.length) return 'нет данных о времени';
  const f = v => new Date(v).toLocaleString('ru-RU', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
  return `${f(Math.min(...ts))} — ${f(Math.max(...ts))}`;
}
function fitBatchToRuns(prefix, runs) {
  const ts = runs.map(r => runTsMs(r)).filter(t => t > 0);
  if (!ts.length) return false;
  const from = Math.floor(Math.min(...ts) / 60000) * 60000;
  const to = Math.ceil(Math.max(...ts) / 60000) * 60000;
  el(prefix + 'From').value = fmtLocalInput(from);
  el(prefix + 'To').value = fmtLocalInput(to);
  return true;
}
function resetBatchPeriod(prefix) {
  el(prefix + 'From').value = '';
  el(prefix + 'To').value = '';
  state.batchNotes[prefix] = '';
}
function autoFitBatch(prefix) {
  const hasPeriod = el(prefix + 'From').value || el(prefix + 'To').value;
  if (!hasPeriod) { state.batchNotes[prefix] = ''; return; }
  if (batchFilter(prefix).length > 0) { state.batchNotes[prefix] = ''; return; }
  const all = batchFilterNoPeriod(prefix);
  if (all.length > 0) {
    fitBatchToRuns(prefix, all);
    state.batchNotes[prefix] = `Период пачки подстроен под доступные прогоны: ${batchRangeText(all)}`;
  } else {
    state.batchNotes[prefix] = '';
  }
}
function buildView() {
  if (state.compare) {
    const a = batchFilter('batchA').map(r => Object.assign({}, r, { group: 'A', _origGroup: r.group }));
    const b = batchFilter('batchB').map(r => Object.assign({}, r, { group: 'B', _origGroup: r.group }));
    return { groups: ['A', 'B'], allRuns: [...a, ...b], groupRuns: { A: a, B: b } };
  }
  const base = filteredBaseRuns();
  const groups = presentGroups(base).map(g => g.key).filter(g => state.active.has(g));
  const groupRuns = {};
  const all = [];
  groups.forEach(g => { const rs = base.filter(r => r.group === g); groupRuns[g] = rs; all.push(...rs); });
  return { groups, allRuns: all, groupRuns };
}
function updateStatus() {
  const st = el('filterStatus');
  if (!state.data) return;
  if (state.compare) {
    const a = batchFilter('batchA').length;
    const b = batchFilter('batchB').length;
    st.textContent = `Режим сравнения пачек: A — ${a} прогонов, B — ${b} прогонов · периоды задаются в карточках пачек`;
  } else {
    const shown = presentGroups(filteredBaseRuns()).filter(g => state.active.has(g.key)).reduce((acc, g) => acc + g.n, 0);
    st.textContent = `Показано прогонов: ${shown} из ${state.data.runs.length} · активных групп: ${state.active.size} · период: ${periodText(state.fromTs, state.toTs)}`;
  }
  ['batchACount', 'batchBCount'].forEach((id, i) => {
    const p = i === 0 ? 'batchA' : 'batchB';
    const c = el(id);
    if (c) {
      const rs = batchFilter(p);
      const all = batchFilterNoPeriod(p);
      const wins = rs.filter(r => r.outcome === 'win').length;
      const grp = el(p + 'Group').value;
      const grpDates = grp ? ` · даты группы: ${groupDateRange(grp)}` : (all.length ? ` · даты: ${formatRange(runsRange(all), false)}` : '');
      c.textContent = `Прогонов: ${rs.length}${rs.length ? ` · побед: ${wins} (${Math.round(wins / rs.length * 100)}%)` : ''}${grpDates}`;
      const noteEl = el(p + 'Note');
      if (noteEl) {
        const hasPeriod = el(p + 'From').value || el(p + 'To').value;
        if (rs.length === 0 && all.length > 0 && hasPeriod) {
          noteEl.textContent = `В выбранном периоде прогонов нет. Всего у пачки ${all.length} (${batchRangeText(all)}) — нажмите «Период по пачке» или «Сбросить период».`;
        } else {
          noteEl.textContent = state.batchNotes[p] || '';
        }
      }
    }
  });
}

function buildScenarioFilter() {
  const sel = el('fScenario');
  const counts = {};
  state.data.runs.forEach(r => { counts[r.scenario] = (counts[r.scenario] || 0) + 1; });
  const latest = k => {
    const r = runsRange(state.data.runs.filter(x => x.scenario === k));
    return r ? r.max : 0;
  };
  const keys = Object.keys(counts).sort((a, b) => latest(b) - latest(a) || counts[b] - counts[a]);
  sel.innerHTML = '<option value="">Все сценарии</option>' + keys.map(k => `<option value="${esc(k)}">${esc(SCENARIO_RU[k] || k)} (${counts[k]}) · ${esc(scenarioDateRange(k))}</option>`).join('');
  sel.value = state.scenario;
}

function refreshGroupChips() {
  const base = filteredBaseRuns();
  const groups = sortGroupsByDate(presentGroups(base));
  const wrap = el('groupChips');
  wrap.innerHTML = groups.map(g => {
    const on = state.active.has(g.key);
    return `<button class="chip ${on ? 'active' : 'off'}" data-group="${esc(g.key)}" title="Клик — показать/скрыть группу · даты: ${esc(groupDateRange(g.key))}">
      <i class="dot" style="background:${groupColor(g.key)}"></i><span>${esc(groupTitle(g.key))}</span><span class="cnt">${g.n} · ${esc(groupDateRangeShort(g.key))}</span>
    </button>`;
  }).join('') || '<span class="muted small">Нет прогонов</span>';
  wrap.querySelectorAll('.chip').forEach(btn => {
    btn.addEventListener('click', () => {
      const g = btn.dataset.group;
      if (state.active.has(g)) state.active.delete(g); else state.active.add(g);
      refreshGroupChips();
      renderAll();
    });
  });
  updateStatus();
}

function computeAgg(runs) {
  const n = runs.length;
  const cvals = (k) => runs.map(r => num((r.counters || {})[k]));
  const avgC = (k) => avg(cvals(k));
  const wins = runs.filter(r => r.outcome === 'win').length;
  const losses = runs.filter(r => r.outcome === 'loss').length;
  const tls = runs.filter(r => r.outcome === 'time_limit').length;
  const others = n - wins - losses - tls;
  const secs = runs.map(r => num(r.seconds));
  const khp = runs.map(r => r.king_hp_min).filter(v => v !== null && v !== undefined);
  const upgradeShare = {};
  const upgradeCounts = {};
  (state.data.upgrade_order || []).forEach(u => { upgradeCounts[u] = 0; });
  runs.forEach(r => (r.upgrades || []).forEach(u => { upgradeCounts[u] = (upgradeCounts[u] || 0) + 1; }));
  (state.data.upgrade_order || []).forEach(u => { upgradeShare[u] = n ? (upgradeCounts[u] || 0) / n : 0; });
  const types = {};
  let levelSum = 0, levelN = 0, treeSum = 0, treeN = 0, maxedSum = 0, pgSum = 0, pgN = 0;
  runs.forEach(r => {
    const gs = r.goblins_summary || {};
    Object.entries(gs.types || {}).forEach(([t, c]) => { types[t] = (types[t] || 0) + num(c); });
    if (gs.avg_level) { levelSum += num(gs.avg_level); levelN++; }
    if (gs.tree_learned_avg) { treeSum += num(gs.tree_learned_avg); treeN++; }
    maxedSum += num(gs.maxed);
    if (gs.personal_gold_avg) { pgSum += num(gs.personal_gold_avg); pgN++; }
  });
  const polDec = runs.reduce((a, r) => a + num(r.osc && r.osc.decisions), 0);
  const polMis = runs.reduce((a, r) => a + num(r.osc && r.osc.mismatch), 0);
  const revives = avgC('goblin_revived');
  const reviveSpent = avg(runs.map(r => num(r.revive_spent)));
  const tlBins = { e_alive: [], g_alive: [], khp: [], p: [] };
  Object.keys(tlBins).forEach(k => { for (let i = 0; i < 20; i++) tlBins[k].push({ sum: 0, cnt: 0 }); });
  runs.forEach(r => {
    const pts = (r.timeline && r.timeline.pts) || [];
    pts.forEach(pt => {
      const frac = num(pt[0]);
      const bin = Math.max(0, Math.min(19, Math.floor(frac * 20)));
      const vals = { khp: pt[1], e_alive: pt[2], g_alive: pt[3], p: pt[4] };
      Object.keys(vals).forEach(k => {
        if (vals[k] !== null && vals[k] !== undefined && Number.isFinite(Number(vals[k]))) {
          tlBins[k][bin].sum += Number(vals[k]); tlBins[k][bin].cnt++;
        }
      });
    });
  });
  const timeline = {};
  Object.keys(tlBins).forEach(k => { timeline[k] = tlBins[k].map(b => b.cnt ? b.sum / b.cnt : null); });
  const upgradeSpent = avg(runs.map(r => num(r.upgrade_spent)));
  return {
    n, wins, losses, tls, others,
    winrate: n ? wins / n * 100 : 0,
    avgSeconds: avg(secs), medSeconds: median(secs),
    avgGoldEnd: avg(runs.map(r => num(r.gold))),
    avgGoblinsAlive: avg(runs.map(r => num(r.goblins_alive))),
    avgEnemiesAlive: avg(runs.map(r => num(r.enemies_alive))),
    avgKingMin: khp.length ? avg(khp) : null, minKingMin: khp.length ? Math.min(...khp) : null, hasKingMin: khp.length > 0,
    avgKingDmg: avgC('king_damage_taken'), avgKingHits: avgC('king_hit_count'),
    avgUnderPressure: avgC('king_under_pressure'), avgKingDefended: avgC('king_defended'),
    avgPressure: avg(runs.map(r => num(r.pressure_end))), avgMaxPressure: avg(runs.map(r => num(r.max_pressure))),
    avgWaveEnemies: avgC('pressure_wave_enemies'), avgWaveEngaged: avgC('pressure_wave_engaged'),
    avgEnemySpawned: avgC('enemy_spawned'), avgEnemyDied: avgC('enemy_died'),
    avgEnemyStuck: avgC('enemy_stuck_detected'),
    avgLairDestroyed: avgC('lair_destroyed'), avgLairHit: avgC('lair_hit'), avgSally: avgC('lair_sally'),
    avgRetreat: avgC('lair_retreat'), avgLairAlarm: avgC('lair_alarm'),
    avgReinforce: avgC('lair_reinforcement_up'), avgBountyLair: avgC('bounty_lair_claimed'),
    avgKillGold: avgC('kill_gold_earned'), avgGoldPicks: avgC('gold_picked'), avgExplore: avgC('explore_claimed'),
    avgPersonalGold: pgN ? pgSum / pgN : 0,
    avgUpgrades: avgC('bot_upgrade'), avgUpgradeSpent: upgradeSpent, upgradeShare, upgradeCounts,
    avgDeaths: avgC('goblin_died'), avgDiedFleeing: avgC('goblin_died_fleeing'), avgRevives: revives,
    avgReviveSpent: reviveSpent, avgReviveCost: revives > 0 ? reviveSpent / revives : 0,
    avgMeatEaten: avgC('meat_eaten'), avgMeatSpoiled: avgC('meat_spoiled'), avgFoodEaten: avgC('food_eaten'),
    avgCampFormed: avgC('camp_formed'), avgCampBroken: avgC('camp_broken'), avgTentHeal: avgC('camp_tent_heal'),
    avgCampRats: avgC('camp_rat_spawned'),
    avgKeys: avgC('key_fragments_collected'), avgRescues: avgC('goblin_rescued'),
    avgRitualStarted: avgC('ritual_started'), avgRitualCompleted: avgC('ritual_completed'),
    avgRitualInterrupted: avgC('ritual_interrupted'), avgPortal: avgC('portal_activated'),
    avgKeyChannelInterrupted: avgC('key_channel_interrupted'), avgKeyChannelCompleted: avgC('key_channel_completed'),
    avgGuardSpawned: avgC('expedition_guard_spawned'), avgExploreFlagAbort: avgC('collect_flag_abort'),
    avgTalent: avgC('talent_tree_learned'), avgSkillPoints: avgC('skill_points_spent'), avgTier2: avgC('talent_tier_2_picked'),
    avgLevelUps: avgC('goblin_level_up_count'), avgXpCut: avgC('goblin_xp_overlevel_cut'),
    avgSpec: avgC('goblin_specialized'), avgGoblinLevel: levelN ? levelSum / levelN : 0,
    avgTreeLearned: treeN ? treeSum / treeN : 0, avgMaxed: n ? maxedSum / n : 0,
    avgGuardianKills: avgC('guardian_kills') || avgC('watchtower_kills'),
    avgGuardianDmg: avgC('guardian_damage_dealt') || avgC('watchtower_damage_dealt'),
    avgGuardianDestroyed: avgC('guardian_destroyed') || avgC('watchtower_destroyed'),
    avgWatchtowerSpawned: avgC('watchtower_spawned'),
    avgVillageRaid: avgC('bot_village_raid'), avgVillageLooted: avgC('village_looted'),
    avgOsc: avg(runs.map(r => num(r.osc && r.osc.index))),
    policyDecisions: polDec, policyMismatch: polMis,
    mismatchRate: polDec > 0 ? polMis / polDec * 100 : 0,
    avgPolicyDecisions: n ? polDec / n : 0,
    avgSwitches: avg(runs.map(r => num(r.osc && r.osc.switches))),
    avgAba: avg(runs.map(r => num(r.osc && r.osc.aba_10s))),
    avgChoices: avg(runs.map(r => num(r.osc && r.osc.choices))),
    avgPathFail: avgC('path_fail'),
    types, timeline
  };
}

function metricBlocksHtml(blocks, groups, aggs) {
  if (!groups.length) return '<p class="muted small">Выберите хотя бы одну группу.</p>';
  return blocks.map(b => {
    const rawVals = groups.map(g => b.get(aggs[g], g));
    const vals = rawVals.map(v => (v === null || v === undefined || v === '') ? null : num(v));
    const max = Math.max(...vals.map(v => Math.abs(v ?? 0)), 1e-9);
    const rows = groups.map((g, i) => {
      const v = vals[i];
      const w = v === null ? 0 : Math.max(0, Math.min(100, Math.abs(v) / max * 100));
      const color = groupColor(g);
      return `<div class="metric-row">
        <div class="metric-label" title="${esc(groupTitle(g))}"><i class="dot" style="background:${color}"></i>${esc(shortGroup(g))}</div>
        <div class="metric-track"><div class="metric-fill" style="width:${w.toFixed(1)}%;background:${color}"></div></div>
        <div class="metric-val">${esc(v === null ? '—' : (b.fmt || fmt1)(v))}</div>
      </div>`;
    }).join('');
    return `<div class="metric-block"><div class="metric-title"><span>${esc(b.title)}</span><small>${esc(b.unit || '')}</small></div>${rows}</div>`;
  }).join('');
}
function renderBlocks(containerId, blocks, groups, aggs) {
  const c = el(containerId);
  if (!c) return;
  c.innerHTML = metricBlocksHtml(blocks, groups, aggs);
}

function renderOutcomes(groups, aggs) {
  const box = el('outcomes');
  if (!groups.length) { box.innerHTML = '<p class="muted small">Нет выбранных групп.</p>'; return; }
  box.innerHTML = groups.map(g => {
    const a = aggs[g];
    const seg = (key, color, label) => {
      const cnt = a[key];
      if (!cnt) return '';
      const pct = cnt / a.n * 100;
      return `<div class="outcome-seg" style="width:${pct.toFixed(2)}%;background:${color}" title="${label}: ${cnt}">${pct >= 12 ? cnt : ''}</div>`;
    };
    return `<div class="outcome-row">
      <div class="metric-label" title="${esc(groupTitle(g))}"><i class="dot" style="background:${groupColor(g)}"></i>${esc(shortGroup(g))} <span class="muted">(${a.n})</span></div>
      <div class="outcome-track">${seg('wins', OUTCOME_COLORS.win, 'Победа')}${seg('losses', OUTCOME_COLORS.loss, 'Поражение')}${seg('tls', OUTCOME_COLORS.time_limit, 'time_limit')}${seg('others', OUTCOME_COLORS.other, 'прочее')}</div>
      <div class="small" style="text-align:right;">${a.winrate.toFixed(0)}% · ${fmt0(a.avgSeconds)} с</div>
    </div>`;
  }).join('');
}

function renderScatter(groups, aggs) {
  const box = el('kingScatter');
  const runs = (state.view ? state.view.allRuns : []).filter(r => r.king_hp_min !== null && r.king_hp_min !== undefined);
  if (!groups.length || !runs.length) { box.innerHTML = '<p class="chart-note">Нет данных min HP короля в выборке.</p>'; return; }
  const laneH = 34, left = 128, right = 140, top = 14, bottom = 26;
  const W = 760, H = top + bottom + groups.length * laneH;
  const plotW = W - left - right;
  const maxHp = Math.max(130, ...runs.map(r => num(r.king_hp_min)));
  const yv = v => top + (1 - Math.min(1, num(v) / maxHp)) * (groups.length * laneH);
  let svg = `<svg viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">`;
  for (let t = 0; t <= 4; t++) {
    const val = maxHp * t / 4;
    const y = yv(val);
    svg += `<line x1="${left}" y1="${y}" x2="${left + plotW}" y2="${y}" stroke="#2a3442" stroke-width="1"/>`;
    svg += `<text x="${left - 6}" y="${y + 4}" fill="#9aa7b4" font-size="10" text-anchor="end">${Math.round(val)}</text>`;
  }
  groups.forEach((g, gi) => {
    const laneY = top + gi * laneH + laneH / 2;
    svg += `<rect x="${left}" y="${laneY - 12}" width="${plotW}" height="24" fill="#151a21" rx="4"/>`;
    const gr = runs.filter(r => r.group === g).sort((a, b) => num(a.seed) - num(b.seed) || a.id - b.id);
    const step = plotW / Math.max(1, gr.length);
    gr.forEach((r, i) => {
      const x = left + step * (i + 0.5);
      const y = top + gi * laneH + (1 - Math.min(1, num(r.king_hp_min) / maxHp)) * laneH;
      const col = OUTCOME_COLORS[r.outcome] || OUTCOME_COLORS.other;
      svg += `<circle cx="${x.toFixed(1)}" cy="${Math.max(top + gi * laneH + 3, Math.min(top + (gi + 1) * laneH - 3, y)).toFixed(1)}" r="3.4" fill="${col}" stroke="#0b0e12" stroke-width="0.8"><title>${esc(groupTitle(g))} · seed ${esc(r.seed)} · minHP ${r.king_hp_min} · ${esc(r.ended_reason || '—')} · t=${fmt0(r.seconds)}с</title></circle>`;
    });
    svg += `<text x="6" y="${top + gi * laneH + 19}" fill="#e8edf2" font-size="11">${esc(shortGroup(g))}</text>`;
    svg += `<text x="${left + plotW + 8}" y="${top + gi * laneH + 20}" fill="#9aa7b4" font-size="11">ср. ${fmt0(aggs[g].avgKingMin)} / мин ${aggs[g].minKingMin === null ? '—' : aggs[g].minKingMin}</text>`;
  });
  svg += `<text x="${left}" y="${H - 6}" fill="#9aa7b4" font-size="10">Каждая точка — один прогон; цвет: зелёный — победа, красный — поражение, жёлтый — time_limit.</text>`;
  svg += '</svg>';
  box.innerHTML = svg;
}

function renderHeatmap(groups, aggs) {
  const box = el('upgradeHeatmap');
  if (!groups.length) { box.innerHTML = '<p class="muted small">Нет выбранных групп.</p>'; return; }
  const order = state.data.upgrade_order || [];
  const base = state.data.upgrade_base_cost || {};
  let html = '<table class="heatmap"><thead><tr><th>Улучшение</th><th>База</th>' +
    groups.map(g => `<th><span class="group-pill"><i style="background:${groupColor(g)}"></i>${esc(shortGroup(g))}</span></th>`).join('') + '</tr></thead><tbody>';
  order.forEach(u => {
    html += `<tr><td>${esc(UPGRADE_RU[u] || u)}</td><td>${base[u] ?? ''}</td>`;
    groups.forEach(g => {
      const share = aggs[g].upgradeShare[u] || 0;
      const alpha = Math.min(0.85, 0.08 + share * 0.8);
      const bg = `rgba(124,195,106,${alpha.toFixed(2)})`;
      html += `<td class="cell" style="background:${bg}" title="${esc(groupTitle(g))}: куплено в ${Math.round(share * aggs[g].n)} из ${aggs[g].n}">${Math.round(share * 100)}%</td>`;
    });
    html += '</tr>';
  });
  html += `<tr><td><b>Потрачено на улучшения (ср.)</b></td><td></td>` + groups.map(g => `<td><b>${fmt0(aggs[g].avgUpgradeSpent)}</b></td>`).join('') + '</tr>';
  html += '</tbody></table>';
  box.innerHTML = html;
}

function renderClassComposition(groups, aggs) {
  const box = el('classComposition');
  if (!groups.length) { box.innerHTML = ''; return; }
  const allTypes = {};
  groups.forEach(g => Object.entries(aggs[g].types || {}).forEach(([t, c]) => { allTypes[t] = (allTypes[t] || 0) + c; }));
  const typeKeys = Object.keys(allTypes).sort((a, b) => allTypes[b] - allTypes[a]);
  if (!typeKeys.length) { box.innerHTML = '<p class="chart-note">Нет снимков состава отряда.</p>'; return; }
  const colorFor = {};
  typeKeys.forEach((t, i) => { colorFor[t] = CLASS_COLORS[i % CLASS_COLORS.length]; });
  let html = '<div class="metric-title"><span>Состав отряда на конец партии</span><small>доля по типам</small></div>';
  groups.forEach(g => {
    const types = aggs[g].types || {};
    const total = Object.values(types).reduce((a, b) => a + num(b), 0) || 1;
    const segs = typeKeys.map(t => {
      const c = num(types[t] || 0);
      if (!c) return '';
      const pct = c / total * 100;
      return `<div class="comp-seg" style="width:${pct.toFixed(2)}%;background:${colorFor[t]}" title="${esc(t)}: ${c} (${pct.toFixed(0)}%)"></div>`;
    }).join('');
    html += `<div class="comp-row"><div class="metric-label" title="${esc(groupTitle(g))}"><i class="dot" style="background:${groupColor(g)}"></i>${esc(shortGroup(g))}</div><div class="comp-track">${segs}</div></div>`;
  });
  html += '<div class="legend">' + typeKeys.map(t => `<span><i style="background:${colorFor[t]}"></i>${esc(t)}</span>`).join('') + '</div>';
  box.innerHTML = html;
}

function lineChartSvg(title, seriesList, opts = {}) {
  const W = opts.width || 380, H = opts.height || 175;
  const left = 38, right = 12, top = 24, bottom = 24;
  const pw = W - left - right, ph = H - top - bottom;
  let maxV = 0;
  seriesList.forEach(s => s.values.forEach(v => { if (v !== null && v !== undefined && Number.isFinite(Number(v))) maxV = Math.max(maxV, Number(v)); }));
  if (maxV <= 0) maxV = opts.minMax || 1;
  maxV = opts.maxV ? Math.max(opts.maxV, maxV) : Math.ceil(maxV * 1.1 * 10) / 10;
  const x = i => left + (i + 0.5) / 20 * pw;
  const y = v => top + (1 - Math.min(1, Math.max(0, Number(v)) / maxV)) * ph;
  let svg = `<svg viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">`;
  svg += `<text x="${left}" y="14" fill="#e2e8f0" font-size="12" font-weight="700">${esc(title)}</text>`;
  for (let t = 0; t <= 2; t++) {
    const val = maxV * t / 2;
    const yy = y(val);
    svg += `<line x1="${left}" y1="${yy.toFixed(1)}" x2="${left + pw}" y2="${yy.toFixed(1)}" stroke="#2a3442" stroke-width="1"/>`;
    svg += `<text x="${left - 5}" y="${(yy + 3).toFixed(1)}" fill="#9aa7b4" font-size="9" text-anchor="end">${fmt1(val)}</text>`;
  }
  svg += `<text x="${left}" y="${H - 7}" fill="#9aa7b4" font-size="9">0%</text><text x="${left + pw / 2}" y="${H - 7}" fill="#9aa7b4" font-size="9" text-anchor="middle">50%</text><text x="${left + pw}" y="${H - 7}" fill="#9aa7b4" font-size="9" text-anchor="end">100% партии</text>`;
  seriesList.forEach(s => {
    let d = '';
    let pen = false;
    s.values.forEach((v, i) => {
      if (v === null || v === undefined || !Number.isFinite(Number(v))) { pen = false; return; }
      d += `${pen ? 'L' : 'M'}${x(i).toFixed(1)},${y(v).toFixed(1)} `;
      pen = true;
    });
    if (d) {
      svg += `<path d="${d.trim()}" fill="none" stroke="${s.color}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"><title>${esc(s.name)}</title></path>`;
      let lastI = -1;
      for (let i = s.values.length - 1; i >= 0; i--) { if (s.values[i] !== null && s.values[i] !== undefined) { lastI = i; break; } }
      if (lastI >= 0) svg += `<circle cx="${x(lastI).toFixed(1)}" cy="${y(s.values[lastI]).toFixed(1)}" r="3" fill="${s.color}"><title>${esc(s.name)}: ${fmt1(s.values[lastI])}</title></circle>`;
    }
  });
  svg += '</svg>';
  return `<div class="mini-chart">${svg}</div>`;
}

function renderTimelines(groups, aggs) {
  const box = el('timelineCharts');
  const leg = el('timelineLegend');
  if (!groups.length) { box.innerHTML = ''; leg.innerHTML = ''; return; }
  leg.innerHTML = groups.map(g => `<span><i style="background:${groupColor(g)}"></i>${esc(groupTitle(g))}</span>`).join('');
  const defs = [
    { key: 'e_alive', title: 'Живых врагов (среднее)' },
    { key: 'g_alive', title: 'Живых гоблинов (среднее)' },
    { key: 'khp', title: 'HP короля (последнее значение)' },
    { key: 'p', title: 'Уровень давления' }
  ];
  box.innerHTML = defs.map(d => {
    const series = groups.map(g => ({ name: groupTitle(g), color: groupColor(g), values: (aggs[g].timeline && aggs[g].timeline[d.key]) || [] }));
    const has = series.some(s => s.values.some(v => v !== null && v !== undefined));
    if (!has) return `<div class="mini-chart"><div class="metric-title"><span>${esc(d.title)}</span><small>нет данных в timeline</small></div></div>`;
    return lineChartSvg(d.title, series);
  }).join('');
}

function renderDiagnostics(groups, aggs) {
  const box = el('diagnostics');
  const items = [];
  const add = (g, sev, text) => items.push({ g, sev, text });
  groups.forEach(g => {
    const a = aggs[g];
    const label = groupTitle(g);
    if (a.n >= 5 && a.winrate < 48) add(g, 'warn', `Winrate ${a.winrate.toFixed(0)}% ниже целевого окна 48–55%`);
    if (a.n >= 5 && a.winrate > 55) add(g, 'info', `Winrate ${a.winrate.toFixed(0)}% выше целевого окна 48–55%`);
    if (a.avgGoldEnd > 1000) add(g, 'bad', `В казне к концу партии остаётся ${fmt0(a.avgGoldEnd)} золота — избыток; нужны стоки/дорогие улучшения`);
    else if (a.avgGoldEnd > 500) add(g, 'warn', `В казне остаётся ${fmt0(a.avgGoldEnd)} золота — экономика профицитна`);
    if (a.avgSally > 50 && a.avgLairDestroyed < 1) add(g, 'bad', `Вылазок логов ${fmt1(a.avgSally)} при разрушенных ${fmt1(a.avgLairDestroyed)} — сали без штурмов перегружают карту`);
    if (a.avgMeatSpoiled > Math.max(10, a.avgMeatEaten * 3)) add(g, 'warn', `Мясо портится ${fmt0(a.avgMeatSpoiled)} против съеденного ${fmt1(a.avgMeatEaten)} — дроп не успевают подбирать`);
    if (a.avgRevives >= 4 && a.avgReviveCost > 0 && a.avgReviveCost < 30) add(g, 'warn', `Оживление дешёвое: ${fmt1(a.avgRevives)} раз по ~${fmt0(a.avgReviveCost)}g — смерть почти ничего не стоит`);
    if (a.avgRevives > 0 && a.avgDeaths > 0 && a.avgRevives >= a.avgDeaths * 0.95) add(g, 'warn', `Воскрешаются все смерти (${fmt1(a.avgDeaths)}): постоянных потерь практически нет`);
    if (a.minKingMin !== null && a.minKingMin <= 20) add(g, 'bad', `Король падал до ${a.minKingMin} HP — высокий риск поражения`);
    else if (a.avgKingMin !== null && a.avgKingMin < 50) add(g, 'warn', `Средний минимум HP короля ${fmt0(a.avgKingMin)} — отряд часто на грани`);
    if (a.policyDecisions > 0 && a.mismatchRate > 20) add(g, 'warn', `Policy mismatch ${a.mismatchRate.toFixed(0)}% (${a.policyMismatch}/${a.policyDecisions}) — дерево расходится с фактическим действием`);
    if (a.avgKeys > 0 && a.avgKeys < 2.0) add(g, 'warn', `Ключей экспедиции собирается в среднем ${fmt1(a.avgKeys)} из 3`);
    if (a.avgUpgrades >= 10.5 && a.avgGoldEnd > 700) add(g, 'warn', `Куплены все улучшения (${fmt1(a.avgUpgrades)}), а в казне всё равно ${fmt0(a.avgGoldEnd)}g`);
    if (a.avgKeys >= 2.9 && a.avgRitualCompleted > 0 && a.avgRitualInterrupted > 0) add(g, 'info', `Обряд прерывался в среднем ${fmt1(a.avgRitualInterrupted)} раз за партию`);
    if (a.avgCampFormed > 0.5 && a.avgTentHeal < 5) add(g, 'info', `Стоянка почти не лечит: ${fmt1(a.avgTentHeal)} лечений на ${fmt1(a.avgCampFormed)} стоянок`);
    if (a.avgGuardianKills > 0 && a.avgEnemyDied > 100 && a.avgGuardianKills < 10) add(g, 'info', `Страж даёт ~${fmt1(a.avgGuardianKills)} убийств за партию (${fmt1(a.avgGuardianDmg)} урона)`);
    if (a.avgEnemyStuck > 0) add(g, 'warn', `Застреваний врагов: ${fmt1(a.avgEnemyStuck)}`);
    if (a.avgPathFail > 5) add(g, 'info', `Ошибок пути (path_fail): ${fmt1(a.avgPathFail)}`);
  });
  if (!items.length) { box.innerHTML = '<div class="diag-item"><span class="badge b-ok">OK</span><span>Явных аномалий в выборке не найдено.</span></div>'; return; }
  const sevRank = { bad: 0, warn: 1, info: 2 };
  items.sort((a, b) => sevRank[a.sev] - sevRank[b.sev]);
  box.innerHTML = items.map(it => `<div class="diag-item">
      <span class="badge b-${it.sev}">${it.sev === 'bad' ? 'РИСК' : it.sev === 'warn' ? 'ВНИМАНИЕ' : 'ИНФО'}</span>
      <span class="diag-group"><i class="dot" style="display:inline-block;width:9px;height:9px;border-radius:50%;background:${groupColor(it.g)};margin-right:6px"></i>${esc(groupTitle(it.g))}</span>
      <span>${esc(it.text)}</span>
    </div>`).join('');
}

function renderSparklines(container, run) {
  const defs = [
    { idx: 2, title: 'Живых врагов' },
    { idx: 3, title: 'Живых гоблинов' },
    { idx: 1, title: 'HP короля' },
    { idx: 4, title: 'Давление' }
  ];
  const pts = (run.timeline && run.timeline.pts) || [];
  const W = 380, H = 170, left = 38, right = 12, top = 24, bottom = 24;
  const pw = W - left - right, ph = H - top - bottom;
  const dur = Math.max(1, num(run.seconds));
  container.innerHTML = defs.map(d => {
    const vals = pts.map(pt => pt[d.idx]).filter(v => v !== null && v !== undefined && Number.isFinite(Number(v)));
    if (!vals.length) return `<div class="mini-chart"><div class="metric-title"><span>${d.title}</span><small>нет данных</small></div></div>`;
    const maxV = Math.max(1, Math.max(...vals.map(Number)) * 1.1);
    const x = (frac) => left + frac * pw;
    const y = (v) => top + (1 - Math.min(1, Number(v) / maxV)) * ph;
    let path = '';
    pts.forEach((pt, i) => {
      const v = pt[d.idx];
      if (v === null || v === undefined || !Number.isFinite(Number(v))) return;
      path += `${path ? 'L' : 'M'}${x(num(pt[0])).toFixed(1)},${y(v).toFixed(1)} `;
    });
    let svg = `<svg viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">`;
    svg += `<text x="${left}" y="14" fill="#e2e8f0" font-size="12" font-weight="700">${d.title}</text>`;
    svg += `<line x1="${left}" y1="${top}" x2="${left}" y2="${top + ph}" stroke="#2a3442"/><line x1="${left}" y1="${top + ph}" x2="${left + pw}" y2="${top + ph}" stroke="#2a3442"/>`;
    svg += `<text x="${left - 4}" y="${top + 8}" fill="#9aa7b4" font-size="9" text-anchor="end">${fmt0(maxV)}</text>`;
    svg += `<text x="${left}" y="${H - 7}" fill="#9aa7b4" font-size="9">0с</text><text x="${left + pw}" y="${H - 7}" fill="#9aa7b4" font-size="9" text-anchor="end">${fmt0(dur)}с</text>`;
    svg += `<path d="${path.trim()}" fill="none" stroke="${groupColor(run.group)}" stroke-width="2"/>`;
    svg += '</svg>';
    return `<div class="mini-chart">${svg}</div>`;
  }).join('');
}

function renderLiveCard() {
  const box = el('liveCard');
  const lives = state.data.runs.filter(r => r.source === 'live_gameplay' || r.scenario === 'live_play').sort((a, b) => b.id - a.id);
  if (!lives.length) { box.innerHTML = '<span class="muted">Нет данных живой игры.</span>'; return; }
  const r = lives[0];
  const c = r.counters || {};
  const outcomeRu = r.outcome === 'win' ? 'ПОБЕДА' : (r.outcome === 'loss' ? 'ПОРАЖЕНИЕ' : (r.outcome === 'time_limit' ? 'ЛИМИТ ВРЕМЕНИ' : esc(r.ended_reason || '—')));
  const outcomeCls = r.outcome === 'win' ? 'b-ok' : (r.outcome === 'loss' ? 'b-bad' : 'b-warn');
  const stat = (lbl, val, sub) => `<div class="live-stat"><div class="lbl">${esc(lbl)}</div><div class="val">${val}</div>${sub ? `<div class="sub">${esc(sub)}</div>` : ''}</div>`;
  const upgrades = (r.upgrades || []).map(u => UPGRADE_RU[u] || u).join(', ') || '—';
  const specs = Object.entries(r.goblins_summary.specs || {}).map(([k, v]) => `${k}×${v}`).join(', ') || '—';
  const types = Object.entries(r.goblins_summary.types || {}).map(([k, v]) => `${k}×${v}`).join(', ') || '—';
  const khp = r.king_hp_min !== null ? `${r.king_hp_min} HP (мин)` : '—';
  let html = `<div class="metric-title"><span>${outcomeRu} · seed ${esc(r.seed)} · ${fmt0(r.seconds)} с</span><span class="badge ${outcomeCls}">${esc(r.ended_reason || '—')}</span></div>`;
  html += `<div class="muted small">Прогон #${r.id} · сборка ${esc(r.git_sha || '—')} · групп ${r.goblins_summary.count}, ср. уровень ${fmt1(r.goblins_summary.avg_level)}</div>`;
  html += '<div class="live-grid">';
  html += stat('HP короля, мин', khp, `урон ${fmt0(c.king_damage_taken)} · хитов ${fmt0(c.king_hit_count)}`);
  html += stat('Золото в казне', fmt0(r.gold), `потрачено на улучшения ${fmt0(r.upgrade_spent)}`);
  html += stat('Улучшений куплено', fmt0((r.upgrades || []).length), upgrades);
  html += stat('Ключи / пленники / портал', `${fmt0(c.key_fragments_collected)}/3 · ${fmt0(c.goblin_rescued)} · ${c.portal_activated ? 'да' : 'нет'}`, `обряд: ${fmt0(c.ritual_completed)}`);
  html += stat('Смерти / возрождения', `${fmt0(c.goblin_died)} / ${fmt0(c.goblin_revived)}`, `потрачено ${fmt0(r.revive_spent)}g`);
  html += stat('Мясо / еда', `${fmt0(c.meat_eaten)} / ${fmt0(c.food_eaten)}`, `испорчено ${fmt0(c.meat_spoiled)}`);
  html += stat('Давление в конце', fmt0(r.pressure_end), `волн ${fmt0(c.pressure_wave_enemies)} · сали ${fmt0(c.lair_sally)}`);
  html += stat('Логова / деревни', `${fmt0(c.lair_destroyed)} / ${fmt0(c.village_looted)}`, `Страж убийств ${fmt0(c.guardian_kills || c.watchtower_kills)}`);
  html += stat('Таланты', fmt0(c.talent_tree_learned), `очков ${fmt0(c.skill_points_spent)} · tier-2 ${fmt0(c.talent_tier_2_picked)}`);
  html += stat('Страж', c.watchtower_spawned ? `куплен` : `не куплен`, `убийств ${fmt0(c.guardian_kills || c.watchtower_kills)} · урон ${fmt0(c.guardian_damage_dealt || c.watchtower_damage_dealt)}`);
  html += '</div>';
  html += `<div class="small" style="margin-bottom:8px;"><b>Классы:</b> ${esc(types)} · <b>Специализации:</b> ${esc(specs)}</div>`;
  html += '<div id="liveSpark" class="small-multiples"></div>';
  box.innerHTML = html;
  const sp = el('liveSpark');
  if (sp) renderSparklines(sp, r);
}

const METRIC_SECTIONS = [
  { title: 'Исход и длительность', rows: [
    ['Партий', a => a.n, fmt0], ['Победы', a => a.wins, fmt0], ['Поражения', a => a.losses, fmt0], ['time_limit', a => a.tls, fmt0],
    ['Winrate, %', a => a.winrate, fmtPct], ['Ср. длительность, с', a => a.avgSeconds, fmt0], ['Медиана, с', a => a.medSeconds, fmt0],
    ['Гоблинов живых (конец)', a => a.avgGoblinsAlive, fmt1], ['Врагов живых (конец)', a => a.avgEnemiesAlive, fmt1]
  ]},
  { title: 'Король', rows: [
    ['Ср. min HP короля', a => a.avgKingMin, fmt0], ['Худший min HP', a => a.minKingMin, fmt0], ['Ср. урон королю', a => a.avgKingDmg, fmt1],
    ['Ср. хитов по королю', a => a.avgKingHits, fmt1], ['under_pressure', a => a.avgUnderPressure, fmt1], ['king_defended', a => a.avgKingDefended, fmt1]
  ]},
  { title: 'Давление и бой', rows: [
    ['Давление в конце', a => a.avgPressure, fmt1], ['Макс. давление', a => a.avgMaxPressure, fmt1], ['Врагов в волнах', a => a.avgWaveEnemies, fmt1],
    ['Вовлечено в бой', a => a.avgWaveEngaged, fmt1], ['Врагов заспавнено', a => a.avgEnemySpawned, fmt1], ['Врагов убито', a => a.avgEnemyDied, fmt1],
    ['Застреваний врагов', a => a.avgEnemyStuck, fmt2]
  ]},
  { title: 'Логова и мир', rows: [
    ['Логов разрушено', a => a.avgLairDestroyed, fmt2], ['Ударов по логовам', a => a.avgLairHit, fmt1], ['Вылазок (sally)', a => a.avgSally, fmt1],
    ['Отступило из боя', a => a.avgRetreat, fmt1], ['Тревог логова', a => a.avgLairAlarm, fmt1], ['Укреплений', a => a.avgReinforce, fmt2],
    ['Награда за логово', a => a.avgBountyLair, fmt2], ['Стоянок сформировано', a => a.avgCampFormed, fmt2], ['Лечений в палатке', a => a.avgTentHeal, fmt1]
  ]},
  { title: 'Экономика и смерть', rows: [
    ['Золото в казне (конец)', a => a.avgGoldEnd, fmt0], ['Убийственное золото', a => a.avgKillGold, fmt0], ['Подобрано куч', a => a.avgGoldPicks, fmt1],
    ['Личное золото/гоблин', a => a.avgPersonalGold, fmt1], ['Улучшений куплено', a => a.avgUpgrades, fmt2], ['Потрачено на улучшения', a => a.avgUpgradeSpent, fmt0],
    ['Смертей', a => a.avgDeaths, fmt1], ['Погибло при побеге', a => a.avgDiedFleeing, fmt1], ['Возрождений', a => a.avgRevives, fmt1],
    ['Потрачено на оживления', a => a.avgReviveSpent, fmt0], ['Цена оживления (ср.)', a => a.avgReviveCost, fmt0],
    ['Мясо съедено', a => a.avgMeatEaten, fmt1], ['Мясо испорчено', a => a.avgMeatSpoiled, fmt1], ['Еда съедена', a => a.avgFoodEaten, fmt1]
  ]},
  { title: 'Экспедиция и стражи', rows: [
    ['Ключей собрано (из 3)', a => a.avgKeys, fmt2], ['Пленников спасено', a => a.avgRescues, fmt2], ['Обряд начат', a => a.avgRitualStarted, fmt2],
    ['Обряд завершён', a => a.avgRitualCompleted, fmt2], ['Обряд прерван', a => a.avgRitualInterrupted, fmt2], ['Портал активирован', a => a.avgPortal, fmt2],
    ['Канал ключа завершён', a => a.avgKeyChannelCompleted, fmt2], ['Канал ключа прерван', a => a.avgKeyChannelInterrupted, fmt2],
    ['Стражей заспавнено', a => a.avgGuardSpawned, fmt2], ['Флаг сбора прерван', a => a.avgExploreFlagAbort, fmt2]
  ]},
  { title: 'Отряд и таланты', rows: [
    ['Ср. уровень гоблинов', a => a.avgGoblinLevel, fmt2], ['Талантов изучено', a => a.avgTalent, fmt1], ['Очков навыков потрачено', a => a.avgSkillPoints, fmt0],
    ['Узлов на гоблина', a => a.avgTreeLearned, fmt2], ['Tier-2 талантов', a => a.avgTier2, fmt2], ['Специализаций', a => a.avgSpec, fmt1],
    ['Уровней получено', a => a.avgLevelUps, fmt1], ['Срез опыта (overlevel)', a => a.avgXpCut, fmt1], ['Гоблинов с макс. деревом', a => a.avgMaxed, fmt2]
  ]},
  { title: 'ИИ и Policy Tree', rows: [
    ['Policy mismatch, %', a => a.mismatchRate, fmtPct], ['Policy decisions (ср.)', a => a.avgPolicyDecisions, fmt1], ['osc_index', a => a.avgOsc, fmt2],
    ['Переключений действий', a => a.avgSwitches, fmt1], ['ABA за 10 с', a => a.avgAba, fmt1], ['Choice decisions', a => a.avgChoices, fmt1],
    ['Ошибок пути', a => a.avgPathFail, fmt1]
  ]}
];
function fmt2(v) { return fmt1(v); }

function renderMetricsTable(groups, aggs) {
  const box = el('metricsTable');
  if (!groups.length) { box.innerHTML = '<p class="muted small">Нет выбранных групп.</p>'; return; }
  const two = groups.length === 2;
  let html = '<table class="mtable"><thead><tr><th>Метрика</th>' + groups.map(g => `<th><span class="group-pill"><i style="background:${groupColor(g)}"></i>${esc(groupTitle(g))}</span></th>`).join('') + (two ? '<th>Δ (B−A)</th>' : '') + '</tr></thead><tbody>';
  METRIC_SECTIONS.forEach(sec => {
    html += `<tr class="sec"><td colspan="${groups.length + 1 + (two ? 1 : 0)}">${esc(sec.title)}</td></tr>`;
    sec.rows.forEach(([label, fn, fmt]) => {
      const vals = groups.map(g => fn(aggs[g]));
      html += `<tr><td>${esc(label)}</td>` + vals.map(v => `<td>${esc(fmt(v))}</td>`).join('');
      if (two) {
        const a = Number(vals[0]) || 0, b = Number(vals[1]) || 0;
        const diff = b - a;
        const rel = a !== 0 ? (diff / Math.abs(a) * 100) : 0;
        const sign = diff > 0 ? '+' : '';
        const cls = Math.abs(diff) < 1e-9 ? 'delta-zero' : (diff > 0 ? 'delta-pos' : 'delta-neg');
        html += `<td class="${cls}">${sign}${esc(fmt(diff))}${a !== 0 && label !== 'Winrate, %' ? ` (${sign}${rel.toFixed(0)}%)` : ''}</td>`;
      }
      html += '</tr>';
    });
  });
  html += '</tbody></table>';
  box.innerHTML = html;

  // Все счётчики
  const keysSet = new Set();
  const runsByGroup = (state.view && state.view.groupRuns) || {};
  groups.forEach(g => {
    const runs = runsByGroup[g] || [];
    runs.forEach(r => Object.keys(r.counters || {}).forEach(k => keysSet.add(k)));
  });
  const keys = [...keysSet].sort();
  let h2 = '<table class="mtable"><thead><tr><th>Счётчик</th>' + groups.map(g => `<th>${esc(shortGroup(g))}</th>`).join('') + '</tr></thead><tbody>';
  keys.forEach(k => {
    const vals = groups.map(g => {
      const rs = runsByGroup[g];
      if (!rs.length) return 0;
      return rs.reduce((s, r) => s + num((r.counters || {})[k]), 0) / rs.length;
    });
    if (vals.every(v => Math.abs(v) < 1e-9)) return;
    h2 += `<tr><td>${esc(k)}</td>` + vals.map(v => `<td>${esc(fmt1(v))}</td>`).join('') + '</tr>';
  });
  h2 += '</tbody></table>';
  el('allCountersTable').innerHTML = h2;
}

function renderRunsTable(runs, groups) {
  const box = el('runsTable');
  const list = [...runs].sort((a, b) => b.id - a.id).slice(0, 400);
  let html = '<table class="mtable"><thead><tr><th>ID</th><th>Время</th><th>Группа</th><th>Источник</th><th>Seed</th><th>Итог</th><th>Сек</th><th>Золото</th><th>min HP</th><th>Враги</th><th>Гоблины</th><th>Улучш.</th><th>Возвр.</th><th>Mismatch</th></tr></thead><tbody>';
  list.forEach(r => {
    const mismatch = r.osc && r.osc.decisions > 0 ? `${Math.round(r.osc.mismatch / r.osc.decisions * 100)}%` : '—';
    const cls = r.id === state.selectedRunId ? 'selected' : '';
    const grpTitle = r._origGroup ? ` title="Исходная группа: ${esc(groupTitle(r._origGroup))}"` : '';
    html += `<tr class="clickable ${cls}" data-run-id="${r.id}">
      <td>${r.id}</td>
      <td>${esc(fmtRunTime(r))}</td>
      <td><span class="group-pill"${grpTitle}><i style="background:${groupColor(r.group)}"></i>${esc(shortGroup(r.group))}</span></td>
      <td>${esc(r.source === 'live_gameplay' ? 'live' : 'sim')}</td>
      <td>${esc(r.seed)}</td>
      <td>${esc(r.ended_reason || '—')}</td>
      <td>${fmt0(r.seconds)}</td>
      <td>${fmt0(r.gold)}</td>
      <td>${r.king_hp_min === null ? '—' : fmt0(r.king_hp_min)}</td>
      <td>${fmt0(r.enemies_alive)}</td>
      <td>${fmt0(r.goblins_alive)}</td>
      <td>${fmt0((r.upgrades || []).length)}</td>
      <td>${fmt0((r.counters || {}).goblin_revived || 0)}</td>
      <td>${esc(mismatch)}</td>
    </tr>`;
  });
  html += '</tbody></table>';
  box.innerHTML = html;
  box.querySelectorAll('tr.clickable').forEach(tr => tr.addEventListener('click', () => {
    state.selectedRunId = Number(tr.dataset.runId);
    if (state.view) renderRunsTable(state.view.allRuns, state.view.groups);
    const run = state.data.runs.find(r => r.id === state.selectedRunId);
    const prof = el('runProfile');
    if (!run) { prof.innerHTML = ''; return; }
    prof.innerHTML = '<div class="metric-title" style="grid-column:1/-1;"><span>Профиль прогона #' + run.id + ' · ' + esc(groupTitle(run.group)) + ' · seed ' + esc(run.seed) + ' · ' + esc(run.ended_reason || '—') + ' · ' + fmt0(run.seconds) + ' с</span></div>';
    const wrap = document.createElement('div');
    wrap.className = 'small-multiples';
    wrap.style.gridColumn = '1 / -1';
    prof.appendChild(wrap);
    renderSparklines(wrap, run);
  }));
}

function renderKPIs(runs, groups, aggs) {
  const box = el('kpiCards');
  if (!groups.length) { box.innerHTML = '<div class="card"><div class="label">Выборка</div><div class="value">—</div></div>'; return; }
  const n = runs.length;
  const wins = runs.filter(r => r.outcome === 'win').length;
  const khp = runs.map(r => r.king_hp_min).filter(v => v !== null && v !== undefined);
  const polDec = runs.reduce((a, r) => a + num(r.osc && r.osc.decisions), 0);
  const polMis = runs.reduce((a, r) => a + num(r.osc && r.osc.mismatch), 0);
  const card = (label, val, sub) => `<div class="card"><div class="label">${esc(label)}</div><div class="value">${val}</div>${sub ? `<div class="small" style="margin-top:4px;">${esc(sub)}</div>` : ''}</div>`;
  box.innerHTML =
    card('Прогонов', fmt0(n), `групп: ${groups.length}`) +
    card('Побед', n ? Math.round(wins / n * 100) + '%' : '—', `${wins} побед`) +
    card('Ср. длительность', fmt0(avg(runs.map(r => num(r.seconds)))) + ' с', `медиана ${fmt0(median(runs.map(r => num(r.seconds))))} с`) +
    card('Золото в казне', fmt0(avg(runs.map(r => num(r.gold)))), 'среднее на конец партии') +
    card('Мин. HP короля', khp.length ? fmt0(avg(khp)) : '—', khp.length ? `худший ${Math.min(...khp)}` : 'нет данных') +
    card('Убито врагов', fmt1(avg(runs.map(r => num((r.counters || {}).enemy_died)))), `заспавнено ${fmt1(avg(runs.map(r => num((r.counters || {}).enemy_spawned))))}`) +
    card('Улучшений / возрождений', `${fmt1(avg(runs.map(r => num((r.counters || {}).bot_upgrade || (r.upgrades || []).length))))} / ${fmt1(avg(runs.map(r => num((r.counters || {}).goblin_revived))))}`, 'среднее на партию') +
    card('Policy mismatch', polDec ? Math.round(polMis / polDec * 100) + '%' : '—', polDec ? `${polMis}/${polDec} решений` : 'нет policy-прогонов');
}

function renderMotivationStats(runs) {
  if (!window.MotivationTree) return;
  const n = runs.length || 1;
  const sums = {};
  runs.forEach(r => {
    const c = r.counters || {};
    Object.keys(c).forEach(k => { sums[k] = (sums[k] || 0) + num(c[k]); });
  });
  const counters = Object.keys(sums).map(name => ({ name, sum_value: sums[name], avg_value: sums[name] / n }));
  window.MotivationTree.setStats({ runs: runs.length, counters });
}

function renderAll() {
  const view = buildView();
  state.view = view;
  const runs = view.allRuns;
  const groups = view.groups;
  const aggs = {};
  groups.forEach(g => { aggs[g] = computeAgg(view.groupRuns[g] || []); });
  state.aggs = aggs;
  updateStatus();
  renderKPIs(runs, groups, aggs);
  renderOutcomes(groups, aggs);
  el('durationMetrics').innerHTML = metricBlocksHtml([
    { title: 'Партий в группе', get: a => a.n, fmt: fmt0 },
    { title: 'Побед', get: a => a.wins, fmt: fmt0 },
    { title: 'Поражений', get: a => a.losses, fmt: fmt0 },
    { title: 'time_limit', get: a => a.tls, fmt: fmt0 },
    { title: 'Ср. длительность', unit: 'сек', get: a => a.avgSeconds, fmt: fmt0 },
    { title: 'Медиана длительности', unit: 'сек', get: a => a.medSeconds, fmt: fmt0 },
    { title: 'Ср. живых гоблинов (конец)', get: a => a.avgGoblinsAlive, fmt: fmt1 },
    { title: 'Ср. живых врагов (конец)', get: a => a.avgEnemiesAlive, fmt: fmt1 }
  ], groups, aggs);
  renderScatter(groups, aggs);
  renderBlocks('kingMetrics', [
    { title: 'Ср. min HP короля', get: a => a.avgKingMin, fmt: fmt0 },
    { title: 'Худший min HP', get: a => a.minKingMin, fmt: fmt0 },
    { title: 'Ср. урон королю', get: a => a.avgKingDmg, fmt: fmt1 },
    { title: 'Ср. хитов по королю', get: a => a.avgKingHits, fmt: fmt1 },
    { title: 'under_pressure', get: a => a.avgUnderPressure, fmt: fmt1 },
    { title: 'king_defended', get: a => a.avgKingDefended, fmt: fmt1 }
  ], groups, aggs);
  renderBlocks('pressureMetrics', [
    { title: 'Давление в конце', get: a => a.avgPressure, fmt: fmt1 },
    { title: 'Макс. давление', get: a => a.avgMaxPressure, fmt: fmt1 },
    { title: 'Врагов в волнах', get: a => a.avgWaveEnemies, fmt: fmt1 },
    { title: 'Вовлечено в бой', get: a => a.avgWaveEngaged, fmt: fmt1 },
    { title: 'Врагов заспавнено', get: a => a.avgEnemySpawned, fmt: fmt1 },
    { title: 'Врагов убито', get: a => a.avgEnemyDied, fmt: fmt1 }
  ], groups, aggs);
  renderBlocks('lairMetrics', [
    { title: 'Логов разрушено', get: a => a.avgLairDestroyed, fmt: fmt1 },
    { title: 'Ударов по логовам', get: a => a.avgLairHit, fmt: fmt1 },
    { title: 'Вылазок (sally)', get: a => a.avgSally, fmt: fmt1 },
    { title: 'Отступило из боя', get: a => a.avgRetreat, fmt: fmt1 },
    { title: 'Тревог логова', get: a => a.avgLairAlarm, fmt: fmt1 },
    { title: 'Укреплений', get: a => a.avgReinforce, fmt: fmt1 }
  ], groups, aggs);
  renderBlocks('economyMetrics', [
    { title: 'Золото в казне (конец)', get: a => a.avgGoldEnd, fmt: fmt0 },
    { title: 'Убийственное золото', get: a => a.avgKillGold, fmt: fmt0 },
    { title: 'Подобрано куч', get: a => a.avgGoldPicks, fmt: fmt1 },
    { title: 'Личное золото / гоблин', get: a => a.avgPersonalGold, fmt: fmt1 },
    { title: 'Улучшений куплено', get: a => a.avgUpgrades, fmt: fmt1 },
    { title: 'Потрачено на улучшения', get: a => a.avgUpgradeSpent, fmt: fmt0 },
    { title: 'Флаги разведки', get: a => a.avgExplore, fmt: fmt1 },
    { title: 'Награда за логово', get: a => a.avgBountyLair, fmt: fmt2 }
  ], groups, aggs);
  renderBlocks('reviveMetrics', [
    { title: 'Смертей', get: a => a.avgDeaths, fmt: fmt1 },
    { title: 'Погибло при побеге', get: a => a.avgDiedFleeing, fmt: fmt1 },
    { title: 'Возрождений', get: a => a.avgRevives, fmt: fmt1 },
    { title: 'Потрачено на оживления', get: a => a.avgReviveSpent, fmt: fmt0 },
    { title: 'Цена одного оживления', get: a => a.avgReviveCost, fmt: fmt0 },
    { title: 'Воскрешений на смерть', get: a => a.avgDeaths ? a.avgRevives / a.avgDeaths : 0, fmt: fmt2 }
  ], groups, aggs);
  renderBlocks('foodMetrics', [
    { title: 'Мясо съедено', get: a => a.avgMeatEaten, fmt: fmt1 },
    { title: 'Мясо испорчено', get: a => a.avgMeatSpoiled, fmt: fmt1 },
    { title: 'Еда съедена', get: a => a.avgFoodEaten, fmt: fmt1 },
    { title: 'Стоянок сформировано', get: a => a.avgCampFormed, fmt: fmt2 },
    { title: 'Стоянок сломано', get: a => a.avgCampBroken, fmt: fmt2 },
    { title: 'Лечений в палатке', get: a => a.avgTentHeal, fmt: fmt1 },
    { title: 'Крыс стоянки', get: a => a.avgCampRats, fmt: fmt1 }
  ], groups, aggs);
  renderHeatmap(groups, aggs);
  renderBlocks('expeditionMetrics', [
    { title: 'Ключей собрано (из 3)', get: a => a.avgKeys, fmt: fmt2 },
    { title: 'Пленников спасено', get: a => a.avgRescues, fmt: fmt2 },
    { title: 'Обряд начат', get: a => a.avgRitualStarted, fmt: fmt2 },
    { title: 'Обряд завершён', get: a => a.avgRitualCompleted, fmt: fmt2 },
    { title: 'Обряд прерван', get: a => a.avgRitualInterrupted, fmt: fmt2 },
    { title: 'Портал активирован', get: a => a.avgPortal, fmt: fmt2 },
    { title: 'Канал ключа завершён', get: a => a.avgKeyChannelCompleted, fmt: fmt2 },
    { title: 'Канал ключа прерван', get: a => a.avgKeyChannelInterrupted, fmt: fmt2 },
    { title: 'Стражей заспавнено', get: a => a.avgGuardSpawned, fmt: fmt2 },
    { title: 'Флаг сбора прерван', get: a => a.avgExploreFlagAbort, fmt: fmt2 }
  ], groups, aggs);
  renderBlocks('progressionMetrics', [
    { title: 'Ср. уровень гоблинов', get: a => a.avgGoblinLevel, fmt: fmt2 },
    { title: 'Талантов изучено', get: a => a.avgTalent, fmt: fmt1 },
    { title: 'Очков навыков потрачено', get: a => a.avgSkillPoints, fmt: fmt0 },
    { title: 'Узлов на гоблина', get: a => a.avgTreeLearned, fmt: fmt2 },
    { title: 'Tier-2 талантов', get: a => a.avgTier2, fmt: fmt2 },
    { title: 'Специализаций', get: a => a.avgSpec, fmt: fmt1 },
    { title: 'Уровней получено', get: a => a.avgLevelUps, fmt: fmt1 },
    { title: 'Срез опыта (overlevel)', get: a => a.avgXpCut, fmt: fmt1 },
    { title: 'Макс. дерево изучено', get: a => a.avgMaxed, fmt: fmt2 }
  ], groups, aggs);
  renderClassComposition(groups, aggs);
  renderBlocks('policyMetrics', [
    { title: 'Policy mismatch', unit: '%', get: a => a.mismatchRate, fmt: fmtPct },
    { title: 'Policy decisions (ср.)', get: a => a.avgPolicyDecisions, fmt: fmt1 },
    { title: 'osc_index', get: a => a.avgOsc, fmt: fmt2 },
    { title: 'Переключений действий', get: a => a.avgSwitches, fmt: fmt1 },
    { title: 'ABA за 10 с', get: a => a.avgAba, fmt: fmt1 },
    { title: 'Choice decisions', get: a => a.avgChoices, fmt: fmt1 },
    { title: 'Ошибок пути (path_fail)', get: a => a.avgPathFail, fmt: fmt1 }
  ], groups, aggs);
  renderMotivationStats(runs);
  renderTimelines(groups, aggs);
  renderDiagnostics(groups, aggs);
  renderLiveCard();
  renderMetricsTable(groups, aggs);
  renderRunsTable(runs, groups);
}

function initBatchControls() {
  const pgroups = sortGroupsByDate(presentGroups(state.data.runs));
  const tagCounts = {};
  state.data.runs.forEach(r => (r.tags || []).forEach(t => { tagCounts[t] = (tagCounts[t] || 0) + 1; }));
  const tags = Object.keys(tagCounts).sort((a, b) => tagCounts[b] - tagCounts[a]);
  const groupOpts = '<option value="">Любая группа</option>' + pgroups.map(g => `<option value="${esc(g.key)}">${esc(groupTitle(g.key))} (${g.n}) · ${esc(groupDateRange(g.key))}</option>`).join('');
  const tagOpts = '<option value="">Любой тег</option>' + tags.map(t => `<option value="${esc(t)}">${esc(t)} (${tagCounts[t]})</option>`).join('');
  ['batchAGroup', 'batchBGroup'].forEach(id => {
    const e = el(id); const prev = e.value;
    e.innerHTML = groupOpts;
    if (prev && pgroups.some(g => g.key === prev)) e.value = prev;
  });
  ['batchATag', 'batchBTag'].forEach(id => {
    const e = el(id); const prev = e.value;
    e.innerHTML = tagOpts;
    if (prev && tags.includes(prev)) e.value = prev;
  });
  // Разумные значения по умолчанию: A — первая активная/крупнейшая группа, B — следующая другая.
  if (!el('batchAGroup').value && pgroups.length) el('batchAGroup').value = pgroups[0].key;
  if (!el('batchBGroup').value && pgroups.length) {
    const a = el('batchAGroup').value;
    el('batchBGroup').value = (pgroups.find(g => g.key !== a) || pgroups[0]).key;
  }
}

function initColors() {
  const groups = presentGroups(state.data.runs);
  groups.sort((a, b) => b.n - a.n || a.key.localeCompare(b.key));
  state.colors = {};
  groups.forEach((g, i) => { state.colors[g.key] = PALETTE[i % PALETTE.length]; });
}

async function load() {
  el('filterStatus').textContent = 'Загрузка / агрегация...';
  try {
    state.data = await api('/api/analytics');
  } catch (e) {
    el('filterStatus').textContent = 'Ошибка загрузки: ' + e;
    return;
  }
  initColors();
  buildScenarioFilter();
  initBatchControls();
  state.active = defaultActive(presentGroups(filteredBaseRuns()));
  refreshGroupChips();
  renderAll();
}

function onPeriodChanged() {
  state.fromTs = parseInputTs(el('fFrom').value);
  state.toTs = parseInputTs(el('fTo').value);
  const groups = presentGroups(filteredBaseRuns());
  state.active = defaultActive(groups);
  refreshGroupChips(); renderAll();
}
function setPeriodPreset(kind) {
  const now = new Date();
  let from = null, to = null;
  if (kind === 'today') {
    from = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0).getTime();
    to = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 59, 59, 999).getTime();
  } else if (kind === '24h') {
    from = now.getTime() - 24 * 3600 * 1000; to = now.getTime();
  } else if (kind === '7d') {
    from = now.getTime() - 7 * 24 * 3600 * 1000; to = now.getTime();
  }
  el('fFrom').value = from === null ? '' : fmtLocalInput(from);
  el('fTo').value = to === null ? '' : fmtLocalInput(to);
  state.fromTs = from; state.toTs = to;
  const base = filteredBaseRuns();
  if (state.compare) {
    el('batchAFrom').value = el('fFrom').value; el('batchATo').value = el('fTo').value;
    el('batchBFrom').value = el('fFrom').value; el('batchBTo').value = el('fTo').value;
  } else {
    state.active = defaultActive(presentGroups(base));
  }
  refreshGroupChips(); renderAll();
}
function onCompareToggle() {
  state.compare = el('cmpToggle').checked;
  el('normalGroupBlock').style.display = state.compare ? 'none' : '';
  el('batchPanels').style.display = state.compare ? '' : 'none';
  el('globalPeriodBlock').style.display = state.compare ? 'none' : '';
  if (state.compare) {
    initBatchControls();
    const hasGlobal = el('fFrom').value || el('fTo').value;
    ['batchA', 'batchB'].forEach(prefix => {
      if (hasGlobal) {
        el(prefix + 'From').value = el('fFrom').value;
        el(prefix + 'To').value = el('fTo').value;
        autoFitBatch(prefix);
        if (!state.batchNotes[prefix]) {
          const rs = batchFilter(prefix);
          const all = batchFilterNoPeriod(prefix);
          if (rs.length === 0 && all.length > 0) {
            resetBatchPeriod(prefix);
            state.batchNotes[prefix] = `Глобальный период не подходит пачке — показаны все её прогоны: ${batchRangeText(all)}`;
          } else if (rs.length > 0) {
            state.batchNotes[prefix] = `Период взят из общего фильтра: ${periodText(parseInputTs(el(prefix + 'From').value), parseInputTs(el(prefix + 'To').value))}`;
          }
        }
      } else {
        state.batchNotes[prefix] = '';
      }
    });
  }
  renderAll();
}
function bindControls() {
  el('fSource').addEventListener('change', () => {
    state.source = el('fSource').value;
    buildScenarioFilter();
    state.active = defaultActive(presentGroups(filteredBaseRuns()));
    refreshGroupChips(); renderAll();
  });
  el('fScenario').addEventListener('change', () => {
    state.scenario = el('fScenario').value;
    state.active = defaultActive(presentGroups(filteredBaseRuns()));
    refreshGroupChips(); renderAll();
  });
  el('fFrom').addEventListener('change', onPeriodChanged);
  el('fTo').addEventListener('change', onPeriodChanged);
  el('presetAll').addEventListener('click', () => setPeriodPreset('all'));
  el('presetToday').addEventListener('click', () => setPeriodPreset('today'));
  el('preset24').addEventListener('click', () => setPeriodPreset('24h'));
  el('preset7d').addEventListener('click', () => setPeriodPreset('7d'));
  el('cmpToggle').addEventListener('change', onCompareToggle);
  ['batchAGroup', 'batchATag', 'batchASource', 'batchBGroup', 'batchBTag', 'batchBSource'].forEach(id => {
    const e = el(id);
    if (e) e.addEventListener('change', () => {
      const prefix = id.startsWith('batchA') ? 'batchA' : 'batchB';
      autoFitBatch(prefix);
      updateStatus(); renderAll();
    });
  });
  ['batchAFrom', 'batchATo', 'batchBFrom', 'batchBTo'].forEach(id => {
    const e = el(id);
    if (e) e.addEventListener('change', () => {
      const prefix = id.startsWith('batchA') ? 'batchA' : 'batchB';
      // Ручная правка периода: не подстраиваем автоматически, только обновляем подсказку.
      state.batchNotes[prefix] = '';
      // Если период дал 0 при наличии прогонов — подстроим (мягкая защита от пустого экрана).
      autoFitBatch(prefix);
      updateStatus(); renderAll();
    });
  });
  ['batchA', 'batchB'].forEach(prefix => {
    el(prefix + 'Fit').addEventListener('click', () => {
      const all = batchFilterNoPeriod(prefix);
      if (fitBatchToRuns(prefix, all)) state.batchNotes[prefix] = `Период подстроен под прогоны пачки: ${batchRangeText(all)}`;
      updateStatus(); renderAll();
    });
    el(prefix + 'Reset').addEventListener('click', () => {
      resetBatchPeriod(prefix);
      updateStatus(); renderAll();
    });
  });
  el('selectAllBtn').addEventListener('click', () => {
    state.active = new Set(presentGroups(filteredBaseRuns()).map(g => g.key));
    refreshGroupChips(); renderAll();
  });
  el('selectBotBtn').addEventListener('click', () => {
    state.active = new Set(presentGroups(filteredBaseRuns()).filter(g => g.key.startsWith('bot_')).map(g => g.key));
    refreshGroupChips(); renderAll();
  });
  el('selectLiveBtn').addEventListener('click', () => {
    state.active = new Set(presentGroups(filteredBaseRuns()).filter(g => g.key === 'live_play').map(g => g.key));
    refreshGroupChips(); renderAll();
  });
  el('refreshBtn').addEventListener('click', load);
}

if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => { bindControls(); load(); });
else { bindControls(); load(); }
