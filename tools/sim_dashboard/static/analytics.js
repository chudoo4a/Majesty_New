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
    refreshRunDetailPanels();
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

function avgCounterRuns(runs, key) {
  if (!runs.length) return 0;
  return runs.reduce((s, r) => s + num((r.counters || {})[key]), 0) / runs.length;
}
function hasAnyCounter(runs, key) {
  return runs.some(r => num((r.counters || {})[key]) !== 0);
}
function collectKeys(runs, pred) {
  const set = new Set();
  runs.forEach(r => Object.keys(r.counters || {}).forEach(k => { if (pred(k) && num((r.counters || {})[k]) !== 0) set.add(k); }));
  return [...set].sort();
}
function metricBlocksFromKeys(titlePrefix, keys, groups, groupRuns, opts) {
  const o = opts || {};
  const blocks = [];
  keys.forEach(k => {
    const present = groups.some(g => hasAnyCounter(groupRuns[g] || [], k));
    if (!present) return;
    blocks.push({
      title: (o.labelMap && o.labelMap[k]) || (o.titleFn ? o.titleFn(k) : (titlePrefix + k)),
      unit: o.unit || '',
      get: (_a, g) => avgCounterRuns(groupRuns[g] || [], k),
      fmt: o.fmt || fmt1
    });
  });
  return blocks;
}
function renderSchema2Counters(groups, aggs) {
  const gr = (state.view && state.view.groupRuns) || {};
  const allRuns = (state.view && state.view.allRuns) || [];
  const choiceActionKeys = collectKeys(allRuns, k => k.startsWith('choice_') && !k.startsWith('choice_reason_'));
  const choiceReasonKeys = collectKeys(allRuns, k => k.startsWith('choice_reason_'));
  const fleeKeys = collectKeys(allRuns, k => k.startsWith('flee_reason_'));
  const noAtkKeys = collectKeys(allRuns, k => k.startsWith('no_attack_reason_'));
  const carryKeys = collectKeys(allRuns, k => k.startsWith('carry_detach_'));

  const blocks1 = [];
  // choice_<action> distribution
  choiceActionKeys.forEach(k => blocks1.push({
    title: 'Решение: ' + k.replace(/^choice_/, ''),
    unit: 'ср./партию',
    get: (_a, g) => avgCounterRuns(gr[g] || [], k),
    fmt: fmt1
  }));
  // hyst/margin/commit kept
  ['hyst_kept', 'margin_kept', 'commit_kept'].forEach(k => {
    if (!groups.some(g => hasAnyCounter(gr[g] || [], k))) return;
    blocks1.push({ title: 'Удержание: ' + k.replace('_kept', ''), unit: 'ср./партию', get: (_a, g) => avgCounterRuns(gr[g] || [], k), fmt: fmt1 });
  });
  // share of kept among them
  const keptKeys = ['hyst_kept', 'margin_kept', 'commit_kept'].filter(k => groups.some(g => hasAnyCounter(gr[g] || [], k)));
  if (keptKeys.length) {
    keptKeys.forEach(k => blocks1.push({
      title: 'Доля ' + k,
      unit: '% от удержаний',
      get: (_a, g) => {
        const runs = gr[g] || [];
        let s = 0, total = 0;
        runs.forEach(r => { const v = num((r.counters || {})[k]); s += v; keptKeys.forEach(kk => { total += num((r.counters || {})[kk]); }); });
        return total > 0 ? (s / total * 100) : null;
      },
      fmt: fmtPct
    }));
  }

  const blocks2 = [];
  fleeKeys.forEach(k => blocks2.push({ title: 'Побег: ' + k.replace(/^flee_reason_/, ''), unit: 'ср./партию', get: (_a, g) => avgCounterRuns(gr[g] || [], k), fmt: fmt1 }));
  noAtkKeys.forEach(k => blocks2.push({ title: 'Нет атаки: ' + k.replace(/^no_attack_reason_/, ''), unit: 'ср./партию', get: (_a, g) => avgCounterRuns(gr[g] || [], k), fmt: fmt1 }));
  if (groups.some(g => hasAnyCounter(gr[g] || [], 'path_fail_reason_empty_path'))) {
    blocks2.push({ title: 'Путь пуст (empty_path)', unit: 'ср./партию', get: (_a, g) => avgCounterRuns(gr[g] || [], 'path_fail_reason_empty_path'), fmt: fmt1 });
  }
  carryKeys.forEach(k => blocks2.push({ title: 'Сброс переноса: ' + k.replace(/^carry_detach_/, ''), unit: 'ср./партию', get: (_a, g) => avgCounterRuns(gr[g] || [], k), fmt: fmt1 }));

  const blocks3 = [];
  const worldKeys = [
    ['threat_filtered_passive', 'Отфильтровано угроз (пассив)'],
    ['gold_flow_income', 'Золото: приток'],
    ['gold_flow_hire', 'Золото: найм'],
    ['gold_flow_revive', 'Золото: оживления'],
    ['gold_flow_upgrades', 'Золото: улучшения'],
    ['defend_king_skip', 'Пропуск защиты короля'],
    ['hunter_squad_called', 'Охотничий отряд: вызван'],
    ['hunter_squad_defeated', 'Охотничий отряд: разбит'],
    ['hunter_squad_withdrew', 'Охотничий отряд: отступил'],
    ['lair_scout_sally', 'Вылазка разведки логова'],
    ['caravan_panic', 'Караван: паника'],
    ['rumor_spread', 'Слух распространён'],
    ['rumor_heard', 'Слух услышан']
  ];
  worldKeys.forEach(([k, label]) => {
    if (!groups.some(g => hasAnyCounter(gr[g] || [], k))) return;
    blocks3.push({ title: label, unit: 'ср./партию', get: (_a, g) => avgCounterRuns(gr[g] || [], k), fmt: fmt1 });
  });

  const setOrEmpty = (id, blocks, empty) => {
    const node = el(id);
    if (!node) return;
    node.innerHTML = blocks.length ? metricBlocksHtml(blocks, groups, aggs) : `<p class="muted small">${esc(empty)}</p>`;
  };
  setOrEmpty('schema2ChoiceMetrics', blocks1, 'Нет данных по choice_*/hyst/margin/commit в выборке.');
  setOrEmpty('schema2ReasonMetrics', blocks2, 'Нет данных по причинам flee/no_attack/path_fail/carry_detach.');
  setOrEmpty('schema2WorldCounters', blocks3, 'Нет данных по gold_flow/угрозам/отрядам/слухам.');
}

function wplBin(v) {
  const n = Number(v);
  if (!Number.isFinite(n)) return null;
  if (n < 6) return '<6';
  if (n < 12) return '6-11';
  if (n < 16) return '12-15';
  return '>=16';
}
const WPL_BINS = ['<6', '6-11', '12-15', '>=16'];

function renderWplWinrate() {
  const box = el('wplWinrate');
  const scat = el('wplScatter');
  const runs = (state.view ? state.view.allRuns : []).filter(r => r.pressure_end !== null && r.pressure_end !== undefined);
  if (!runs.length) { if (box) box.innerHTML = '<p class="muted small">Нет данных WPL (pressure_end).</p>'; if (scat) scat.innerHTML = ''; return; }
  const bins = {};
  WPL_BINS.forEach(b => { bins[b] = { n: 0, wins: 0, losses: 0, tls: 0 }; });
  runs.forEach(r => {
    const b = wplBin(r.pressure_end);
    if (!b) return;
    bins[b].n += 1;
    if (r.outcome === 'win') bins[b].wins += 1;
    else if (r.outcome === 'loss') bins[b].losses += 1;
    else if (r.outcome === 'time_limit') bins[b].tls += 1;
  });
  let html = '<table class="wpl-table"><thead><tr><th>Бин WPL</th><th>Прогонов</th><th>Побед</th><th>Поражений</th><th>time_limit</th><th>Winrate</th></tr></thead><tbody>';
  WPL_BINS.forEach(b => {
    const x = bins[b];
    const wr = x.n ? (x.wins / x.n * 100) : null;
    html += `<tr><td>${esc(b)}</td><td>${fmt0(x.n)}</td><td>${fmt0(x.wins)}</td><td>${fmt0(x.losses)}</td><td>${fmt0(x.tls)}</td><td>${wr === null ? '—' : fmtPct(wr)}</td></tr>`;
  });
  html += '</tbody></table>';
  box.innerHTML = html;

  // scatter/summary chart: winrate by bin as bars
  const W = 420, H = 180, left = 44, right = 16, top = 16, bottom = 34;
  const pw = W - left - right, ph = H - top - bottom;
  let svg = `<svg viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">`;
  for (let t = 0; t <= 4; t++) {
    const v = t * 25;
    const y = top + (1 - v / 100) * ph;
    svg += `<line x1="${left}" y1="${y.toFixed(1)}" x2="${left + pw}" y2="${y.toFixed(1)}" stroke="#2a3442"/>`;
    svg += `<text x="${left - 6}" y="${(y + 4).toFixed(1)}" fill="#9aa7b4" font-size="9" text-anchor="end">${v}%</text>`;
  }
  const bw = pw / WPL_BINS.length;
  WPL_BINS.forEach((b, i) => {
    const x = bins[b];
    const wr = x.n ? (x.wins / x.n * 100) : 0;
    const bh = (wr / 100) * ph;
    const bx = left + i * bw + bw * 0.18;
    const bww = bw * 0.64;
    const by = top + ph - bh;
    const color = wr >= 55 ? '#5aa35a' : (wr >= 48 ? '#c9a44a' : '#c0504d');
    svg += `<rect x="${bx.toFixed(1)}" y="${by.toFixed(1)}" width="${bww.toFixed(1)}" height="${bh.toFixed(1)}" fill="${color}" rx="3"><title>${esc(b)}: winrate ${wr.toFixed(1)}% (${x.wins}/${x.n})</title></rect>`;
    svg += `<text x="${(bx + bww / 2).toFixed(1)}" y="${(top + ph + 14).toFixed(1)}" fill="#9aa7b4" font-size="10" text-anchor="middle">${esc(b)}</text>`;
    svg += `<text x="${(bx + bww / 2).toFixed(1)}" y="${(by - 4).toFixed(1)}" fill="#e8edf2" font-size="10" text-anchor="middle">${x.n ? wr.toFixed(0) + '%' : '—'}</text>`;
  });
  svg += `<text x="${left}" y="11" fill="#9aa7b4" font-size="10">Winrate по бинам WPL</text>`;
  svg += '</svg>';
  scat.innerHTML = svg;
}

function ensureRunDetail(runId) {
  if (!runId) return Promise.resolve(null);
  state.runDetailCache = state.runDetailCache || {};
  if (state.runDetailCache[runId]) return Promise.resolve(state.runDetailCache[runId]);
  if (state.runDetailPending === runId) return state.runDetailPromise;
  state.runDetailPending = runId;
  state.runDetailPromise = api('/api/run/' + encodeURIComponent(runId)).then(d => {
    state.runDetailCache[runId] = d;
    state.runDetailPending = null;
    return d;
  }).catch(e => { state.runDetailPending = null; throw e; });
  return state.runDetailPromise;
}

function extractDecisionPos(d) {
  let ex = d.extra_json;
  if (typeof ex === 'string') {
    try { ex = JSON.parse(ex); } catch (_) { ex = null; }
  }
  const src = (ex && typeof ex === 'object') ? ex : d;
  const x = Number(src.pos_x ?? src.x ?? (src.pos && src.pos[0]));
  const y = Number(src.pos_y ?? src.y ?? (src.pos && src.pos[1]));
  return (Number.isFinite(x) && Number.isFinite(y)) ? { x, y } : null;
}
function decisionAction(d) { return String(d.action || d.chosen_action || d.reason_action || 'unknown'); }
function decisionTeam(d) { return String(d.team || d.unit_team || '').toLowerCase(); }

function renderDecisionHeatmap(detail) {
  const box = el('decisionHeatmap');
  const info = el('decisionHeatInfo');
  const sel = el('decisionHeatAction');
  if (!box) return;
  const decisions = (detail && (detail.decisions || detail.goblins_decisions || detail.gobin_decisions)) || [];
  // prefer decisions[]; include goblin_decisions if they look like decisions
  let list = Array.isArray(detail && detail.decisions) ? detail.decisions : [];
  // fallback: sometimes decisions may be in goblin_decisions
  if (!list.length && Array.isArray(detail && detail.goblin_decisions)) list = detail.goblin_decisions;
  const gob = list.filter(d => {
    const team = decisionTeam(d);
    return !team || team === 'goblin' || team === 'goblins';
  });
  const withPos = gob.map(d => ({ d, p: extractDecisionPos(d), a: decisionAction(d) })).filter(x => x.p);
  const actions = [...new Set(withPos.map(x => x.a))].sort();
  const prev = sel ? sel.value : '';
  if (sel) {
    sel.innerHTML = '<option value="">Все действия</option>' + actions.map(a => `<option value="${esc(a)}">${esc(a)}</option>`).join('');
    if (actions.includes(prev)) sel.value = prev;
  }
  const chosen = sel ? sel.value : '';
  const filtered = chosen ? withPos.filter(x => x.a === chosen) : withPos;
  if (info) info.textContent = detail ? `точек: ${filtered.length} / ${gob.length} решений (прогон #${detail.id || '?'})` : 'нет выбранного прогона';
  if (!detail) { box.innerHTML = '<p class="muted small">Выберите прогон в таблице, чтобы построить heatmap.</p>'; return; }
  if (!filtered.length) { box.innerHTML = '<p class="muted small">Нет координат (extra.pos_x/pos_y) в decisions[] для выбранного фильтра.</p>'; return; }

  const cols = 20, rows = 15;
  let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity;
  filtered.forEach(x => { minX = Math.min(minX, x.p.x); maxX = Math.max(maxX, x.p.x); minY = Math.min(minY, x.p.y); maxY = Math.max(maxY, x.p.y); });
  if (minX === maxX) { minX -= 1; maxX += 1; }
  if (minY === maxY) { minY -= 1; maxY += 1; }
  const padX = (maxX - minX) * 0.05 || 1;
  const padY = (maxY - minY) * 0.05 || 1;
  minX -= padX; maxX += padX; minY -= padY; maxY += padY;
  const grid = Array.from({ length: rows }, () => Array(cols).fill(0));
  filtered.forEach(x => {
    const cx = Math.min(cols - 1, Math.max(0, Math.floor((x.p.x - minX) / (maxX - minX) * cols)));
    const cy = Math.min(rows - 1, Math.max(0, Math.floor((x.p.y - minY) / (maxY - minY) * rows)));
    grid[cy][cx] += 1;
  });
  let maxV = 0;
  for (let y = 0; y < rows; y++) for (let x = 0; x < cols; x++) maxV = Math.max(maxV, grid[y][x]);
  maxV = Math.max(1, maxV);

  const W = 520, H = 320, left = 38, right = 16, top = 14, bottom = 28;
  const pw = W - left - right, ph = H - top - bottom;
  const cw = pw / cols, ch = ph / rows;
  const colorFor = (v) => {
    if (v <= 0) return '#141a21';
    const t = Math.min(1, v / maxV);
    // blue -> green -> yellow -> red
    const stops = [[22,34,45],[42,106,154],[124,195,106],[242,208,107],[224,122,95]];
    const p = t * (stops.length - 1);
    const i = Math.floor(p), j = Math.min(stops.length - 1, i + 1), f = p - i;
    const c = stops[i].map((v0, k) => Math.round(v0 + (stops[j][k] - v0) * f));
    return `rgb(${c[0]},${c[1]},${c[2]})`;
  };

  let html = `<div class="decision-heat-wrap"><canvas id="decisionHeatCanvas" width="${W}" height="${H}"></canvas>`;
  html += `<div class="heat-legend"><span>меньше</span><span class="grad"></span><span>больше (max ${maxV})</span></div>`;
  html += `<div class="mini-note">Ось: X ${fmt0(minX)}…${fmt0(maxX)}, Y ${fmt0(minY)}…${fmt0(maxY)}. Цвет = число решений в ячейке.</div></div>`;
  box.innerHTML = html;
  const canvas = el('decisionHeatCanvas');
  if (!canvas || !canvas.getContext) return;
  const ctx = canvas.getContext('2d');
  ctx.clearRect(0, 0, W, H);
  ctx.fillStyle = '#11161d';
  ctx.fillRect(0, 0, W, H);
  for (let y = 0; y < rows; y++) {
    for (let x = 0; x < cols; x++) {
      ctx.fillStyle = colorFor(grid[y][x]);
      ctx.fillRect(left + x * cw, top + y * ch, cw - 1, ch - 1);
    }
  }
  ctx.strokeStyle = '#2a3442';
  ctx.strokeRect(left, top, pw, ph);
  ctx.fillStyle = '#9aa7b4';
  ctx.font = '10px sans-serif';
  ctx.fillText(String(Math.round(minX)), left, H - 6);
  ctx.fillText(String(Math.round(maxX)), left + pw - 18, H - 6);
  ctx.save();
  ctx.translate(10, top + ph / 2);
  ctx.rotate(-Math.PI / 2);
  ctx.fillText('Y', 0, 0);
  ctx.restore();
  ctx.fillText('X', left + pw / 2, H - 6);
}

function renderSwitchTimeline(detail, runAgg) {
  const box = el('switchTimeline');
  if (!box) return;
  if (!detail && !runAgg) { box.innerHTML = '<p class="muted small">Выберите прогон для графика P/активности.</p>'; return; }
  // detail.timeline may be raw list of dicts with t,g,p,khp; or compacted.
  let pts = [];
  const rawTl = detail && Array.isArray(detail.timeline) ? detail.timeline : null;
  if (rawTl) {
    rawTl.forEach((st, i) => {
      if (!st || typeof st !== 'object') return;
      const t = Number(st.t ?? i);
      const p = Number(st.p ?? st.pressure ?? st.pressure_level);
      const g = Number(st.g ?? st.goblins_alive ?? st.g_alive);
      const khp = Number(st.khp ?? st.king_hp);
      pts.push({ t: Number.isFinite(t) ? t : i, p: Number.isFinite(p) ? p : null, g: Number.isFinite(g) ? g : null, khp: Number.isFinite(khp) ? khp : null });
    });
  }
  // fallback to compacted timeline from raw_json if present
  if (!pts.length && detail && detail.raw_json) {
    try {
      const raw = JSON.parse(detail.raw_json);
      const arr = Array.isArray(raw.timeline) ? raw.timeline : [];
      arr.forEach((st, i) => {
        if (!st || typeof st !== 'object') return;
        pts.push({ t: Number(st.t ?? i), p: Number(st.p), g: Number(st.g ?? st.g_alive), khp: Number(st.khp) });
      });
    } catch (_) {}
  }
  // fallback to aggregate run compacted timeline: pts [frac, khp, e_alive, g_alive, p]
  if (!pts.length && runAgg && runAgg.timeline && Array.isArray(runAgg.timeline.pts)) {
    const dur = Math.max(1, num(runAgg.seconds));
    runAgg.timeline.pts.forEach(pt => {
      const frac = Number(pt[0]) || 0;
      pts.push({ t: frac * dur, khp: Number.isFinite(Number(pt[1])) ? Number(pt[1]) : null, g: Number.isFinite(Number(pt[3])) ? Number(pt[3]) : null, p: Number.isFinite(Number(pt[4])) ? Number(pt[4]) : null });
    });
  }
  // fallback: use compacted pts from run list object (not in detail) - not here
  if (!pts.length) {
    // Try from state_samples: no time series; show summary only
    const ss = (detail && detail.state_samples) || (runAgg && runAgg.state_samples) || {};
    const hasSS = Object.keys(ss).length > 0;
    if (hasSS) {
      const parts = [];
      Object.keys(ss).forEach(side => {
        const states = ss[side] || {};
        const rows = Object.entries(states).sort((a,b)=>b[1]-a[1]).slice(0,8).map(([k,v])=>`${esc(k)}: ${fmt0(v)}`).join(', ');
        parts.push(`<div class="metric-block"><div class="metric-title"><span>Сэмплы состояний (${esc(side)})</span></div><div class="small muted">${rows || '—'}</div></div>`);
      });
      box.innerHTML = `<div class="mini-note">Нет timeline точек (t,g,p,khp); показана сводка state_samples.</div><div class="metric-grid">${parts.join('')}</div>`;
      return;
    }
    box.innerHTML = '<p class="muted small">Нет данных timeline/state_samples для выбранного прогона.</p>';
    return;
  }

  // compute activity proxy: normalized |Δg| + |Δp|
  const act = [0];
  for (let i = 1; i < pts.length; i++) {
    const dg = (Number.isFinite(pts[i].g) && Number.isFinite(pts[i - 1].g)) ? Math.abs(pts[i].g - pts[i - 1].g) : 0;
    const dp = (Number.isFinite(pts[i].p) && Number.isFinite(pts[i - 1].p)) ? Math.abs(pts[i].p - pts[i - 1].p) : 0;
    act.push(dg + dp);
  }
  const maxAct = Math.max(1, ...act);
  const actNorm = act.map(v => v / maxAct * 100);

  // Build two charts using lineChartSvg style manually (custom x labels by t)
  function timeChart(title, series, yFmt) {
    const W = 520, H = 190, left = 42, right = 14, top = 18, bottom = 26;
    const pw = W - left - right, ph = H - top - bottom;
    const allVals = series.flatMap(s => s.values.filter(v => v !== null && v !== undefined && Number.isFinite(v)));
    if (!allVals.length) return '';
    let minV = Math.min(...allVals), maxV = Math.max(...allVals);
    if (minV === maxV) { minV -= 1; maxV += 1; }
    const minT = pts[0].t, maxT = pts[pts.length - 1].t;
    const spanT = (maxT - minT) || 1;
    const x = (t) => left + ((t - minT) / spanT) * pw;
    const y = (v) => top + (1 - (v - minV) / (maxV - minV)) * ph;
    let svg = `<svg viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">`;
    svg += `<text x="${left}" y="12" fill="#e2e8f0" font-size="11" font-weight="700">${esc(title)}</text>`;
    for (let i = 0; i <= 4; i++) {
      const vv = minV + (maxV - minV) * i / 4;
      const yy = y(vv);
      svg += `<line x1="${left}" y1="${yy.toFixed(1)}" x2="${left + pw}" y2="${yy.toFixed(1)}" stroke="#2a3442"/>`;
      svg += `<text x="${left - 5}" y="${(yy + 3).toFixed(1)}" fill="#9aa7b4" font-size="9" text-anchor="end">${esc((yFmt||fmt1)(vv))}</text>`;
    }
    for (let i = 0; i <= 4; i++) {
      const tv = minT + spanT * i / 4;
      const xx = x(tv);
      svg += `<line x1="${xx.toFixed(1)}" y1="${top}" x2="${xx.toFixed(1)}" y2="${top + ph}" stroke="#1b222c"/>`;
      svg += `<text x="${xx.toFixed(1)}" y="${H - 6}" fill="#9aa7b4" font-size="9" text-anchor="middle">${fmt0(tv)}s</text>`;
    }
    series.forEach(s => {
      let d = '', pen = false;
      pts.forEach((pt, i) => {
        const v = s.values[i];
        if (v === null || v === undefined || !Number.isFinite(Number(v))) { pen = false; return; }
        d += `${pen ? 'L' : 'M'}${x(pt.t).toFixed(1)},${y(v).toFixed(1)} `;
        pen = true;
      });
      if (d) svg += `<path d="${d.trim()}" fill="none" stroke="${s.color}" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"></path>`;
    });
    svg += '</svg>';
    return svg;
  }

  const charts = [];
  charts.push(`<div class="mini-chart">${timeChart('P (давление) и активность', [
    { name: 'P', color: '#e0a84a', values: pts.map(p => p.p) },
    { name: 'Активность %', color: '#4aa3df', values: actNorm }
  ], fmt1)}<div class="legend"><span><i style="background:#e0a84a"></i>P</span><span><i style="background:#4aa3df"></i>Активность (|Δg|+|ΔP|), норм.</span></div></div>`);
  charts.push(`<div class="mini-chart">${timeChart('Гоблины (g) и HP короля (khp)', [
    { name: 'g', color: '#7cc36a', values: pts.map(p => p.g) },
    { name: 'khp', color: '#d96a8f', values: pts.map(p => p.khp) }
  ], fmt0)}<div class="legend"><span><i style="background:#7cc36a"></i>g (гоблины)</span><span><i style="background:#d96a8f"></i>khp</span></div></div>`);

  // state_samples summary if present
  const ss = (detail && detail.state_samples) || (runAgg && runAgg.state_samples) || {};
  const ssSides = Object.keys(ss);
  let ssHtml = '';
  if (ssSides.length) {
    ssHtml = '<div class="mini-chart" style="grid-column:1/-1;"><div class="metric-title"><span>Сводка state_samples</span><small>сумма сэмплов по состояниям</small></div><div class="metric-grid">';
    ssSides.forEach(side => {
      const rows = Object.entries(ss[side] || {}).sort((a, b) => b[1] - a[1]).slice(0, 10);
      ssHtml += `<div class="metric-block"><div class="metric-title"><span>${esc(side)}</span></div>` +
        rows.map(([k, v]) => `<div class="metric-row"><div class="metric-label">${esc(k)}</div><div class="metric-track"><div class="metric-fill" style="width:${Math.max(2, (v / (rows[0][1] || 1)) * 100).toFixed(1)}%;background:#4aa3df"></div></div><div class="metric-val">${fmt0(v)}</div></div>`).join('') +
        `</div>`;
    });
    ssHtml += '</div></div>';
  }
  box.innerHTML = charts.join('') + ssHtml;
}

function renderWorldContext(detail) {
  const box = el('worldContextCard');
  if (!box) return;
  if (!detail) { box.innerHTML = '<span class="muted">Выберите прогон в таблице ниже.</span>'; return; }
  const events = Array.isArray(detail.world_events) ? detail.world_events : [];
  if (!events.length) { box.innerHTML = '<span class="muted small">В этом прогоне нет world_events.</span>'; return; }

  const kingDeaths = events.filter(e => String(e.event || e.type || '').toLowerCase().includes('king_death'));
  const treasury = events.filter(e => String(e.event || e.type || '').toLowerCase().includes('gold_treasury') || String(e.event || e.type || '').toLowerCase().includes('treasury'));

  let html = '';
  // king_death_context
  const death = kingDeaths.length ? kingDeaths[kingDeaths.length - 1] : null;
  if (death) {
    let meta = death.meta_json ?? death.meta ?? {};
    if (typeof meta === 'string') { try { meta = JSON.parse(meta); } catch (_) { meta = {}; } }
    const m = (meta && typeof meta === 'object') ? meta : {};
    const killerType = m.killer_type ?? m.killer ?? m.enemy_type ?? '—';
    const killerLevel = m.level ?? m.killer_level ?? m.enemy_level ?? '—';
    const dist = m.nearest_ally_dist ?? m.nearest_ally_distance ?? m.ally_dist ?? null;
    const enemies = m.enemies_in_200 ?? m.enemies_near ?? m.enemies_in_radius ?? null;
    const t = death.t ?? death.time ?? m.t;
    html += `<div class="metric-block" style="margin-bottom:10px;"><div class="metric-title"><span>Контекст смерти короля</span><small>${esc(String(death.event || 'king_death'))}${t !== undefined ? ` · t=${esc(String(t))}` : ''}</small></div>
      <div class="metric-grid">
        ${[['Тип убийцы', killerType], ['Уровень убийцы', killerLevel], ['Дистанция до ближайшего союзника', dist === null ? '—' : fmt1(dist)], ['Врагов в радиусе 200', enemies === null ? '—' : fmt0(enemies)]].map(([k,v]) => `<div class="live-stat"><div class="lbl">${esc(k)}</div><div class="val" style="font-size:16px;">${esc(String(v))}</div></div>`).join('')}
      </div></div>`;
  } else {
    html += '<div class="muted small" style="margin-bottom:8px;">Событие king_death_context не найдено.</div>';
  }

  // gold_treasury_snapshot sparkline
  if (treasury.length) {
    const pts = treasury.map(e => {
      let meta = e.meta_json ?? e.meta ?? {};
      if (typeof meta === 'string') { try { meta = JSON.parse(meta); } catch (_) { meta = {}; } }
      const m = (meta && typeof meta === 'object') ? meta : {};
      return { t: Number(e.t ?? m.t ?? 0), gold: Number(m.gold ?? m.treasury_gold ?? m.gold_total), personal: Number(m.personal ?? m.personal_gold ?? m.personal_total) };
    }).filter(p => Number.isFinite(p.t));
    const W = 520, H = 170, left = 42, right = 14, top = 18, bottom = 26;
    const pw = W - left - right, ph = H - top - bottom;
    const maxT = Math.max(1, ...pts.map(p => p.t));
    const vals = pts.flatMap(p => [p.gold, p.personal].filter(v => Number.isFinite(v)));
    const maxV = Math.max(1, ...vals);
    const x = t => left + (t / maxT) * pw;
    const y = v => top + (1 - (Math.max(0, v) / maxV)) * ph;
    const line = (key, color) => {
      let d = '', pen = false;
      pts.forEach(p => { const v = p[key]; if (!Number.isFinite(v)) { pen = false; return; } d += `${pen ? 'L' : 'M'}${x(p.t).toFixed(1)},${y(v).toFixed(1)} `; pen = true; });
      return d ? `<path d="${d.trim()}" fill="none" stroke="${color}" stroke-width="2" />` : '';
    };
    let svg = `<svg viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">`;
    svg += `<text x="${left}" y="12" fill="#e2e8f0" font-size="11" font-weight="700">gold_treasury_snapshot</text>`;
    svg += `<line x1="${left}" y1="${top}" x2="${left}" y2="${top+ph}" stroke="#2a3442"/><line x1="${left}" y1="${top+ph}" x2="${left+pw}" y2="${top+ph}" stroke="#2a3442"/>`;
    svg += line('gold', '#e0a84a') + line('personal', '#7cc36a');
    svg += `</svg>`;
    html += `<div class="mini-chart"><div class="metric-title"><span>Казна/личное золото по времени</span><small>${pts.length} снимков</small></div>${svg}<div class="legend"><span><i style="background:#e0a84a"></i>gold (казна)</span><span><i style="background:#7cc36a"></i>personal</span></div></div>`;
  } else {
    html += '<div class="muted small">События gold_treasury_snapshot не найдены.</div>';
  }

  box.innerHTML = html;
}

async function refreshRunDetailPanels() {
  const runId = state.selectedRunId;
  const boxHeat = el('decisionHeatmap');
  const boxCtx = el('worldContextCard');
  const boxSw = el('switchTimeline');
  if (!runId) {
    if (boxHeat) boxHeat.innerHTML = '<p class="muted small">Выберите прогон в таблице, чтобы построить heatmap.</p>';
    if (boxCtx) boxCtx.innerHTML = '<span class="muted">Выберите прогон в таблице ниже.</span>';
    if (boxSw) boxSw.innerHTML = '<p class="muted small">Выберите прогон для графика P/активности.</p>';
    return;
  }
  if (boxHeat) boxHeat.innerHTML = '<p class="muted small">Загрузка данных прогона…</p>';
  if (boxCtx) boxCtx.innerHTML = '<span class="muted small">Загрузка…</span>';
  if (boxSw) boxSw.innerHTML = '<p class="muted small">Загрузка…</p>';
  try {
    const detail = await ensureRunDetail(runId);
    const runAgg = (state.data && state.data.runs || []).find(r => r.id === runId) || null;
    renderDecisionHeatmap(detail);
    renderWorldContext(detail);
    renderSwitchTimeline(detail, runAgg);
  } catch (e) {
    const msg = '<p class="muted small">Ошибка загрузки прогона: ' + esc(e) + '</p>';
    if (boxHeat) boxHeat.innerHTML = msg;
    if (boxCtx) boxCtx.innerHTML = msg;
    if (boxSw) boxSw.innerHTML = msg;
  }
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
  renderSchema2Counters(groups, aggs);
  renderWplWinrate();
  renderMotivationStats(runs);
  renderTimelines(groups, aggs);
  renderDiagnostics(groups, aggs);
  renderLiveCard();
  renderMetricsTable(groups, aggs);
  renderRunsTable(runs, groups);
  refreshRunDetailPanels();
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
  const heatSel = el('decisionHeatAction');
  if (heatSel) heatSel.addEventListener('change', () => {
    const rid = state.selectedRunId;
    const detail = rid && state.runDetailCache && state.runDetailCache[rid];
    if (detail) renderDecisionHeatmap(detail);
  });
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
