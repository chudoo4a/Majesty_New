async function api(path, opts={}) {
  const r = await fetch(path, { headers: {'Content-Type':'application/json'}, ...opts });
  return await r.json();
}

function el(id) { return document.getElementById(id); }
function esc(s) { return String(s ?? '').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;'); }
function num(v, d=0) { const n = Number(v); return Number.isFinite(n) ? n.toFixed(d) : '0'; }

const ACTION_RU = {
  wander:'Бродит',carry:'Идёт к носилкам',carry_attach:'Взялся за носилки',detach:'Бросил носилки',attack:'Атакует',attack_hit:'Попадание',no_attack:'Не атакует',flee:'Бежит',heal:'Лечится/отходит',eat_food:'Идёт за едой',gold:'Идёт за золотом',stone:'Ищет камни',pickup_gold:'Подобрал золото',explore:'Идёт к флагу',claim_explore:'Забрал награду',rally:'К барабану',drummer:'Барабанит',defend_king:'Защищает короля',attack_lair:'Атакует логово',lair_hit:'Удар по логову',raid_village:'Идёт грабить деревню',loot:'Грабит деревню',loot_abort:'Бросил грабёж',defend_self:'Отбивается от угрозы',attack_rejected:'Атака отклонена',attack_lair_rejected:'Штурм логова отклонён',camp_tent_heal:'Лечится в палатке',path_fail:'Нет пути',stuck:'Застрял',damage_taken:'Получил урон',dead:'Погиб',escort:'Сопровождает короля',seek_ally:'Идёт к союзнику',follow_warrior:'Следует за воином',follow_pack:'Держится стаи',collect_flag:'Идёт к флагу сбора',collect_key:'Идёт за ключом',rescue_cage:'Освобождает пленника',shop:'Идёт в лавку за зельем',forge:'Идёт в кузню за снаряжением',buy_potion:'Купил зелье',buy_gear:'Купил/улучшил снаряжение',use_potion:'Выпил зелье',learn_talent:'Изучил талант',raid_caravan:'Грабит караван'
};
const REASON_RU = {
  default:'обычное блуждание',camp_shop:'покупка на стоянке',carry_target:'есть цель переноски',at_stretcher:'дошёл до носилок',no_target:'нет цели',no_motivation:'нет мотивации',defend_king:'король под угрозой',attack_plan:'выгодная цель',no_target_ratio:'нет выгодной цели',too_risky_ratio:'слишком рискованно',out_of_range:'вне радиуса',plan_rejected:'план отклонён',gather_stone:'нужны камни',village_bounty:'метка грабежа деревни',greedy_raid:'жадность: можно пограбить',village_loot_start:'начал грабить',village_loot:'добыча из деревни',villager_interrupt:'жители помешали',target_lost:'цель грабежа потеряна',food_or_motivation:'еда/мотивация',gold_nearby:'видит золото',explore_reward:'видит флаг',reward_taken:'награда получена',gold_taken:'золото подобрано',gold_lure_taken:'приманка золота (без дохода)',empty_path:'путь не найден',unreachable:'цель недостижима',no_progress:'нет прогресса',melee_hit:'удар',throw_hit:'бросок камня',hit:'получил удар',killed:'погиб',state_transition:'смена состояния',lair_bounty:'награда за логово',defend_lair:'защита логова',lair_destroyed:'логова разрушено',camp_heal:'рядом палатка стоянки',under_attack:'под атакой — переключился на угрозу',low_hp_or_burst_or_morale:'мало HP / сильный урон / упала мораль',danger:'рядом опасность',attack_rejected:'атака отклонена',attack_lair_rejected:'штурм логова отклонён',king_moving:'король движется',archer_seek_shield:'лучнику нужна защита',drum_support:'подбадривает воина',pack_follow:'держится вместе с группой',collection_flag:'флаг сбора',flag_dangerous:'флаг в опасном месте',flag_unsafe_self:'опасно идти к флагу',flag_muster:'сбор у флага',drum_rally:'сбор у барабана',expedition_key:'ключ экспедиции',expedition_cage:'клетка экспедиции',path_fail_recovery:'восстановление после потери пути',rally:'идёт к барабану',flag_unsafe_goal:'цель сбора опасна',no_safe_route:'нет безопасного пути к флагу',arrive_unsafe_or_lost:'сбор прерван опасностью',flag_unsafe_start:'старт к флагу опасен',flag_not_free:'занят переноской или боем',stones_taken:'камни подобраны'
};
function ruAction(a){ return ACTION_RU[a] || a || ''; }
function ruReason(r){ return REASON_RU[r] || r || ''; }
const SCENARIO_RU = {
  mixed: 'Смешанный (mixed)', escort: 'Сопровождение (escort)', idle: 'Простой (idle)', combat: 'Бой (combat)',
  peaceful_300: 'Мирная жизнь (peaceful_300)', lair: 'Штурм логова (lair)', camp: 'Стоянка (camp)',
  long_run: 'Длинный прогон (long_run)', village_raid: 'Грабёж деревни (village_raid)',
  punitive_expedition: 'Каратели (punitive_expedition)',
  bot_aggressive: 'Бот: агрессивный (bot_aggressive)', bot_balanced: 'Бот: сбалансированный (bot_balanced)',
  bot_stealth: 'Бот: скрытный (bot_stealth)', live_play: 'Живой прогон (ручная игра)'
};
function ruScenario(r){
  if (r && (r.source === 'live_gameplay' || r.scenario === 'live_play')) return 'Живой прогон (ручная игра)';
  const s = typeof r === 'string' ? r : (r && r.scenario);
  return SCENARIO_RU[s] || s || '';
}

const POLICY_LEAF_RU = {
  flee: 'Бежать', attack: 'Атаковать', defend_king: 'Защищать короля',
  carry: 'Нести носилки', attack_lair: 'Штурм логова', raid_village: 'Грабить деревню', eat_food: 'Идти за едой',
  gold: 'Идти за золотом', explore: 'К флагу разведки', stone: 'Искать камни',
  collect_flag: 'К флагу сбора', rally: 'К барабану',
  collect_key: 'К ключу экспедиции', rescue_cage: 'Освободить пленника',
  wander: 'Бродить', escort: 'Сопровождать короля', seek_ally: 'Идти к союзнику',
  follow_warrior: 'Следовать за воином', follow_pack: 'Держаться стаи'
};
const POLICY_LEAF_CLASS = {
  flee: 'pleaf-flee', attack: 'pleaf-attack', defend_king: 'pleaf-defend',
  carry: 'pleaf-carry', attack_lair: 'pleaf-siege', raid_village: 'pleaf-attack', eat_food: 'pleaf-food',
  gold: 'pleaf-gold', explore: 'pleaf-explore', stone: 'pleaf-stone', wander: 'pleaf-wander',
  collect_flag: 'pleaf-explore', rally: 'pleaf-defend',
  collect_key: 'pleaf-explore', rescue_cage: 'pleaf-explore',
  escort: 'pleaf-defend', seek_ally: 'pleaf-explore', follow_warrior: 'pleaf-defend', follow_pack: 'pleaf-explore'
};
const POLICY_NODE_TYPES = {
  safety: { label: 'Безопасность', cls: 'ptype-safety' },
  loyalty: { label: 'Лояльность', cls: 'ptype-loyalty' },
  social: { label: 'Социальное', cls: 'ptype-social' },
  needs: { label: 'Потребности', cls: 'ptype-needs' }
};
const POLICY_TREE = {
  id: 'safety_hp30', type: 'safety', cond: 'hp_ratio < 0.25',
  yes: { leaf: 'flee', path: 'hp<0.25 → flee' },
  no: {
    id: 'safety_hp50', type: 'safety', cond: 'hp_ratio < 0.50 & enemy < 120',
    yes: {
      id: 'safety_hp50_support', type: 'safety', cond: 'allies ≥ 2 & attack_plan_ok & ratio ≥ required',
      yes: { leaf: 'attack', path: 'hp<0.50 & enemy<120 & allies>=2 & ratio>=required → attack' },
      no: { leaf: 'flee', path: 'hp<0.50 & enemy<120 & no support → flee' }
    },
    no: {
      id: 'loyalty_king', type: 'loyalty', cond: 'king_under_attack',
      yes: {
        id: 'loyalty_king_alone', type: 'loyalty', cond: 'hp < 0.35 & alone',
        yes: { leaf: 'flee', path: 'king_under_attack & hp<0.35 & alone → flee' },
        no: { leaf: 'defend_king', path: 'king_under_attack → defend_king' }
      },
      no: {
        id: 'social_escort', type: 'social', cond: 'king carried & moving',
        yes: { leaf: 'escort', path: 'king carried & moving → escort' },
        no: {
          id: 'social_drummer', type: 'social', cond: 'drummer far from assigned warrior',
          yes: { leaf: 'follow_warrior', path: 'drummer far from assigned warrior → follow_warrior' },
          no: {
            id: 'social_archer', type: 'social', cond: 'archer alone & enemy < 80',
            yes: { leaf: 'seek_ally', path: 'archer alone & enemy<80 → seek_ally' },
            no: {
              id: 'social_pack', type: 'social', cond: 'pack drive > 0.3 & leader far',
              yes: { leaf: 'follow_pack', path: 'pack drive>0.3 & leader far → follow_pack' },
              no: {
                id: 'needs', type: 'needs', cond: 'scored choice by needs',
                leaves: [
                  { leaf: 'carry', path: 'needs → carry' },
                  { leaf: 'attack_lair', path: 'needs → attack_lair' },
                  { leaf: 'raid_village', path: 'needs → raid_village' },
                  { leaf: 'attack', path: 'needs → attack' },
                  { leaf: 'eat_food', path: 'needs → eat_food' },
                  { leaf: 'gold', path: 'needs → gold' },
                  { leaf: 'explore', path: 'needs → explore' },
                  { leaf: 'stone', path: 'needs → stone' },
                  { leaf: 'collect_flag', path: 'needs → collect_flag' },
                  { leaf: 'rally', path: 'needs → rally' },
                  { leaf: 'collect_key', path: 'needs → collect_key' },
                  { leaf: 'rescue_cage', path: 'needs → rescue_cage' },
                  { leaf: 'wander', path: 'needs → wander' }
                ]
              }
            }
          }
        }
      }
    }
  }
};
let POLICY_EXAMPLES_CACHE = [];
let POLICY_FILTER = '';
function policyLeafHtml(node, countsByPath) {
  const cnt = Number(countsByPath[node.path] || 0);
  const cls = POLICY_LEAF_CLASS[node.leaf] || 'pleaf-wander';
  return `<div class="pleaf ${cls}${POLICY_FILTER===node.leaf?' active':''}" title="${esc(node.path || '')}" onclick="setPolicyFilter('${esc(node.leaf)}')"><div><b>${esc(POLICY_LEAF_RU[node.leaf] || node.leaf)}</b><small>${esc(node.leaf)}</small></div><span class="pcount">${cnt}</span></div>`;
}
function renderPolicyNode(node, countsByPath, flowsByNode) {
  if (node.leaf) return policyLeafHtml(node, countsByPath);
  if (node.leaves) {
    return `<div class="pnode ${POLICY_NODE_TYPES[node.type]?.cls || ''}"><div class="pcond"><span class="ptype-badge">${esc(POLICY_NODE_TYPES[node.type]?.label || node.type)}</span>${esc(node.cond)}</div>
      <div class="pneeds-leaves">${node.leaves.map(l => policyLeafHtml(l, countsByPath)).join('')}</div></div>`;
  }
  const flow = flowsByNode[node.id] || { yes: 0, no: 0 };
  const total = Number(flow.yes || 0) + Number(flow.no || 0);
  const yp = total ? Math.round(Number(flow.yes || 0) / total * 100) : null;
  const np = total ? 100 - yp : null;
  return `<div class="pnode ${POLICY_NODE_TYPES[node.type]?.cls || ''}"><div class="pcond"><span class="ptype-badge">${esc(POLICY_NODE_TYPES[node.type]?.label || node.type)}</span>${esc(node.cond)}</div><div class="pbranches">
    <div class="pbranch"><span class="pbadge pyes">ДА${yp===null?'':' '+yp+'%'}</span>${renderPolicyNode(node.yes, countsByPath, flowsByNode)}</div>
    <div class="pbranch"><span class="pbadge pno">НЕТ${np===null?'':' '+np+'%'}</span>${renderPolicyNode(node.no, countsByPath, flowsByNode)}</div>
  </div></div>`;
}
function renderPolicyExamples(container, examples, actionFilter) {
  if (!container) return;
  let rows = (examples || []);
  if (actionFilter) rows = rows.filter(e => String(e.policy_action || '') === actionFilter);
  if (!rows.length) {
    container.innerHTML = `<div class="muted">${actionFilter ? `Нет примеров для листа «${esc(POLICY_LEAF_RU[actionFilter] || actionFilter)}».` : 'Нет примеров решений с policy tree.'}</div>`;
    return;
  }
  const shown = rows.slice(0, 12).map(e => {
    const alts = (e.alternatives || []).map(a => `${a.action}:${Number(a.weight || 0).toFixed(2)}`).join(', ');
    return `<tr>
      <td class="small">${num(e.t, 1)}</td>
      <td>${esc(e.unit_name || '')}<div class="small muted">${esc(e.personality || '')}</div></td>
      <td><b>${esc(POLICY_LEAF_RU[e.policy_action] || e.policy_action)}</b><div class="small muted">${esc(e.policy_action)}</div></td>
      <td class="small">${esc(e.policy_reason || '')}<div class="muted">${esc(e.policy_path || '')}</div></td>
      <td>${num(e.weight, 2)}</td>
      <td>${num(e.confidence, 2)}</td>
      <td class="small">${esc(alts || '—')}</td>
    </tr>`;
  }).join('');
  container.innerHTML = `<div class="small" style="margin-bottom:6px;">${actionFilter ? `Фильтр: ${esc(POLICY_LEAF_RU[actionFilter] || actionFilter)} <button class="secondary" style="padding:2px 6px;margin-left:6px;" onclick="setPolicyFilter('')">Сбросить</button>` : 'Клик по листу дерева — показать примеры решений.'}</div>
    <table><thead><tr><th>t</th><th>Гоблин</th><th>Лист</th><th>Почему / путь</th><th>Вес</th><th>Уверенность</th><th>Альтернативы</th></tr></thead><tbody>${shown}</tbody></table>`;
}
function setPolicyFilter(action) {
  POLICY_FILTER = action || '';
  renderPolicyTreeInto(el('policyTree'), window._policyPaths || [], window._policyFlows || [], window._policyExamples || [], 'Дерево решений (выборка)');
  renderPolicyExamples(el('policyExamples'), window._policyExamples || [], POLICY_FILTER);
  if (el('policyModal')?.classList.contains('open')) {
    renderPolicyModalTree();
    applyPolicyModalTransform();
  }
}

let POLICY_MODAL = { scale: 1, tx: 0, ty: 0, dragging: false, lx: 0, ly: 0, data: null, title: '' };

function fitPolicyPreview(container) {
  const wrap = container.querySelector('.ptree');
  if (!wrap) return;
  const inner = wrap.querySelector('.ptree-inner');
  if (!inner) return;
  inner.style.transform = 'none';
  const avail = Math.max(100, wrap.clientWidth - 28);
  const natural = Math.max(1, inner.scrollWidth);
  const scale = Math.min(1, avail / natural);
  inner.style.transform = `scale(${scale})`;
  inner.style.transformOrigin = 'top left';
  const h = Math.max(60, Math.ceil((inner.scrollHeight || inner.offsetHeight) * scale + 28));
  wrap.style.height = h + 'px';
}

function renderPolicyModalTree() {
  const stage = el('policyModalStage');
  if (!stage || !POLICY_MODAL.data) return;
  const byPath = {};
  for (const p of (POLICY_MODAL.data.paths || [])) byPath[p.path] = (byPath[p.path] || 0) + Number(p.n || 0);
  const flowsByNode = {};
  for (const f of (POLICY_MODAL.data.flows || [])) flowsByNode[f.node] = f;
  stage.innerHTML = `<div class="ptree-inner">${renderPolicyNode(POLICY_TREE, byPath, flowsByNode)}</div>`;
}

function applyPolicyModalTransform() {
  const stage = el('policyModalStage');
  if (!stage) return;
  stage.style.transform = `translate(${POLICY_MODAL.tx}px, ${POLICY_MODAL.ty}px) scale(${POLICY_MODAL.scale})`;
  const z = el('policyModalZoom');
  if (z) z.textContent = Math.round(POLICY_MODAL.scale * 100) + '%';
}

function policyModalFit() {
  const view = el('policyModalView'), stage = el('policyModalStage');
  if (!view || !stage) return;
  stage.style.transform = 'none';
  const sw = Math.max(1, stage.scrollWidth || stage.offsetWidth || 1);
  const sh = Math.max(1, stage.scrollHeight || stage.offsetHeight || 1);
  const vw = view.clientWidth, vh = view.clientHeight;
  const scale = Math.max(0.15, Math.min(1, (vw - 48) / sw, (vh - 48) / sh));
  POLICY_MODAL.scale = scale;
  POLICY_MODAL.tx = Math.max(16, (vw - sw * scale) / 2);
  POLICY_MODAL.ty = Math.max(16, (vh - sh * scale) / 2);
  applyPolicyModalTransform();
}

function policyModalReset() { policyModalFit(); }

function zoomPolicyModalAt(factor, cx, cy) {
  const old = POLICY_MODAL.scale;
  const s = Math.max(0.15, Math.min(3.5, old * factor));
  if (s === old) return;
  POLICY_MODAL.tx = cx - (cx - POLICY_MODAL.tx) * (s / old);
  POLICY_MODAL.ty = cy - (cy - POLICY_MODAL.ty) * (s / old);
  POLICY_MODAL.scale = s;
  applyPolicyModalTransform();
}

function policyModalZoom(dir) {
  const view = el('policyModalView');
  if (!view) return;
  const r = view.getBoundingClientRect();
  zoomPolicyModalAt(dir > 0 ? 1.18 : 1 / 1.18, r.width / 2, r.height / 2);
}

function openPolicyModal(paths, flows, examples, title) {
  const modal = el('policyModal');
  if (!modal) return;
  POLICY_MODAL.data = { paths: paths || [], flows: flows || [] };
  POLICY_MODAL.title = title || 'Дерево решений';
  const t = el('policyModalTitle');
  if (t) t.textContent = POLICY_MODAL.title + ' — колесо: зум, перетаскивание: панорама';
  renderPolicyModalTree();
  modal.classList.add('open');
  modal.setAttribute('aria-hidden', 'false');
  document.body.style.overflow = 'hidden';
  requestAnimationFrame(() => policyModalFit());
}

function closePolicyModal() {
  const m = el('policyModal');
  if (!m) return;
  m.classList.remove('open');
  m.setAttribute('aria-hidden', 'true');
  document.body.style.overflow = '';
}

function setupPolicyModal() {
  const view = el('policyModalView');
  if (!view) return;
  view.addEventListener('wheel', (e) => {
    e.preventDefault();
    const r = view.getBoundingClientRect();
    zoomPolicyModalAt(Math.exp(-e.deltaY * 0.0015), e.clientX - r.left, e.clientY - r.top);
  }, { passive: false });
  view.addEventListener('mousedown', (e) => {
    if (e.button !== 0) return;
    if (e.target.closest && e.target.closest('.pleaf')) return;
    POLICY_MODAL.dragging = true;
    POLICY_MODAL.lx = e.clientX;
    POLICY_MODAL.ly = e.clientY;
    view.classList.add('dragging');
    e.preventDefault();
  });
  window.addEventListener('mousemove', (e) => {
    if (!POLICY_MODAL.dragging) return;
    POLICY_MODAL.tx += e.clientX - POLICY_MODAL.lx;
    POLICY_MODAL.ty += e.clientY - POLICY_MODAL.ly;
    POLICY_MODAL.lx = e.clientX;
    POLICY_MODAL.ly = e.clientY;
    applyPolicyModalTransform();
  });
  window.addEventListener('mouseup', () => {
    if (POLICY_MODAL.dragging) {
      POLICY_MODAL.dragging = false;
      view.classList.remove('dragging');
    }
  });
  window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && el('policyModal')?.classList.contains('open')) {
      e.preventDefault();
      closePolicyModal();
    }
  });
  window.addEventListener('resize', () => {
    document.querySelectorAll('.ptree').forEach(w => {
      const c = w.parentElement;
      if (c) fitPolicyPreview(c);
    });
  });
  view.addEventListener('dblclick', (e) => { if (e.target === view) policyModalFit(); });
}

function renderPolicyTreeInto(container, paths, flows, examples, title) {
  if (!container) return;
  window._policyPaths = paths || [];
  window._policyFlows = flows || [];
  window._policyExamples = examples || [];
  const byPath = {};
  for (const p of (paths || [])) {
    byPath[p.path] = (byPath[p.path] || 0) + Number(p.n || 0);
  }
  const flowsByNode = {};
  for (const f of (flows || [])) flowsByNode[f.node] = f;
  const has = (paths || []).length > 0;
  const legend = Object.entries(POLICY_NODE_TYPES).map(([k, v]) => `<span class="ptype-legend ${v.cls}">${esc(v.label)}</span>`).join('');
  const modalTitle = title || 'Дерево решений';
  container.innerHTML = `<div class="ptree-note"><span class="small">${has ? 'Клик по дереву — развернуть на весь экран (зум колесиком мыши). Клик по листу — примеры решений.' : 'В выборке нет решений с policy tree (запустите симуляцию с --policy-tree=1).'}</span><span>${legend}<button class="secondary policyExpandBtn" style="margin-left:10px;">Развернуть</button></span></div>
    <div class="ptree" title="Клик — развернуть на весь экран"><div class="ptree-inner">${renderPolicyNode(POLICY_TREE, byPath, flowsByNode)}</div></div>`;
  const expand = () => openPolicyModal(paths || [], flows || [], examples || [], modalTitle);
  const wrap = container.querySelector('.ptree');
  if (wrap) {
    wrap.addEventListener('click', (ev) => {
      if (ev.target.closest && ev.target.closest('.pleaf')) return;
      expand();
    });
    requestAnimationFrame(() => fitPolicyPreview(container));
  }
  const btn = container.querySelector('.policyExpandBtn');
  if (btn) btn.addEventListener('click', (ev) => { ev.stopPropagation(); expand(); });
}
const DRIVE_RU = {
  hunger: 'Голод', safety: 'Безопасность', greed: 'Жадность', loyalty: 'Лояльность',
  pack: 'Стая', bravado: 'Бравада', fatigue: 'Усталость', fear: 'Страх'
};
const DRIVE_COLORS = {
  hunger: '#d2a84a', safety: '#e07a5f', greed: '#d8b84a', loyalty: '#c07a3a',
  pack: '#5fa8d3', bravado: '#e08a5f', fatigue: '#8a8fb0', fear: '#d25a8a'
};
function renderDrives(container, rows) {
  if (!container) return;
  if (!rows || !rows.length) { container.innerHTML = '<div class="muted">Нет данных drives (нужны новые прогоны после включения drives).</div>'; return; }
  container.innerHTML = `<div class="drive-grid">${rows.map(r => {
    const v = Math.max(0, Math.min(1, Number(r.avg || 0)));
    const pct = (v * 100).toFixed(0);
    return `<div class="drive-item"><div class="drive-head"><span>${esc(DRIVE_RU[r.name] || r.name)}</span><b>${num(v, 2)}</b></div><div class="drive-track"><div class="drive-fill" style="width:${pct}%;background:${DRIVE_COLORS[r.name] || '#7cc36a'}"></div></div><div class="small muted">${esc(r.name)} · n=${esc(r.n)}</div></div>`;
  }).join('')}</div>`;
}
function renderSocialStats(container, summary) {
  if (!container) return;
  const totals = {};
  for (const c of (summary.counter_avg || [])) totals[c.name] = Number(c.sum_value || 0);
  const items = [
    ['pack_formed', 'Стай сформировано', 'Гоблины держатся вместе с лидером стаи'],
    ['archer_joined_ally', 'Лучники присоединились к союзнику', 'Лучник в опасности идёт к ближайшему гоблину'],
    ['drum_followed_warrior', 'Барабанщик пошёл за воином', 'Барабанщик сопровождает своего воина и подбадривает его'],
  ];
  const hasAny = items.some(([k]) => (totals[k] || 0) > 0);
  if (!hasAny) { container.innerHTML = '<div class="muted">Пока нет социальных событий в выборке.</div>'; return; }
  container.innerHTML = `<div class="cards">${items.map(([k, label, desc]) => `<div class="card"><div class="label">${esc(label)}</div><div class="value">${esc(totals[k] || 0)}</div><div class="small muted">${esc(desc)}</div></div>`).join('')}</div>`;
}

function renderMonsterLife(container, summary) {
  if (!container) return;
  const totals = {};
  for (const c of (summary.counter_avg || [])) totals[c.name] = Number(c.sum_value || 0);
  const items = [
    ['enemy_peaceful_state_total', 'Мирных занятий монстров', 'охота/отдых/тренировка/спарринг/метка/миграция'],
    ['enemy_passive_xp_tick', 'Тиков пассивного опыта', 'неспешное накопление XP вне боя'],
    ['enemy_investigate_triggered', 'Реакций на шум', 'умные монстры пошли проверять шум/следы'],
    ['enemy_spar_pair', 'Спаррингов', 'монстры набирались опыта в спарринге'],
    ['enemy_mentor_tick', 'Менторских тиков', 'молодые учились у старших'],
    ['enemy_migration', 'Миграций территории', 'кабаны/пауки смещали home_pos'],
    ['lair_treasure_added', 'Клад логов пополнен', 'золото, унесённое монстрами в логова'],
    ['lair_reinforcement_up', 'Укреплений логов', 'логово усилилось за 2 минуты без боя'],
    ['lair_revenge_sally', 'Вылазок мести', 'укреплённое логово с кладом само повело парную/групповую вылазку'],
    ['lair_heal', 'Лечения в логовах', 'HP, восстановленные ранеными монстрами в логове'],
    ['goblin_unstuck_teleport', 'Авто-выдергивание гоблинов', 'гоблин 45+ с застревал и был перемещён к союзнику'],
    ['drum_calls', 'Барабанных зовов', 'барабанщик сам созывал отряд барабаном'],
    ['pressure_wave_enemies', 'Врагов из волн давления', 'сколько монстров пришло с волнами давления'],
    ['enemy_hoard_raid', 'Миграций к кладу', 'кабан/разбойник сместился к богатому логову (клад ≥ 30)'],
    ['pack_raid_started', 'Рейдов стаи на логово', 'стая сама получила цель атаковать ближайшее логово'],
    ['king_under_pressure', 'Король под давлением', 'король под атакой дольше 5 с — охрана получает +20 loyalty'],
    ['lair_social_event', 'Социальных событий логов', 'двое спокойных жителей общались раз в 2 минуты'],
    ['enemy_cascade_retreat', 'Каскадных отступлений', 'после 4+ смертей одного типа рядом остальные бегут/идут проверять'],
    ['enemy_stuck_detected', 'Застреваний монстров', '60+ сек без движения в пути (сигнал бага)'],
  ];
  const hasAny = items.some(([k]) => (totals[k] || 0) > 0);
  if (!hasAny) {
    container.innerHTML = '<div class="muted">Пока нет данных о мирной жизни монстров (нужны новые прогоны).</div>';
  } else {
    container.innerHTML = `<div class="cards">${items.map(([k, label, desc]) => `<div class="card"><div class="label">${esc(label)}</div><div class="value">${esc(Math.round(totals[k] || 0))}</div><div class="small muted">${esc(desc)}</div></div>`).join('')}</div>`;
  }
  renderMonsterCharts(el('monsterLifeCharts'), summary.monster_life || {});
}

function _barChart(title, entries, formatter) {
  const total = entries.reduce((s, [, v]) => s + Number(v || 0), 0);
  const rows = entries.length
    ? entries.map(([k, v]) => {
        const pct = total > 0 ? Math.max(2, Math.round(100 * Number(v) / total)) : 0;
        return `<div class="mchart-row"><div class="mchart-label">${esc(k)}</div><div class="mchart-track"><div class="mchart-fill" style="width:${pct}%"></div></div><div class="mchart-val">${esc(formatter ? formatter(v) : v)}</div></div>`;
      }).join('')
    : '<div class="muted small">Нет данных</div>';
  return `<div class="mchart"><div class="mchart-title">${esc(title)}</div>${rows}</div>`;
}

function renderMonsterCharts(container, life) {
  if (!container) return;
  const sub = Object.entries(life.substates || {}).sort((a, b) => b[1] - a[1]);
  const biomes = Object.entries(life.migration_biomes || {}).sort((a, b) => b[1] - a[1]);
  const lairs = Object.entries(life.lair_treasure_avg || {}).sort((a, b) => Number(b[1]) - Number(a[1]));
  const subTotal = sub.reduce((s, [, v]) => s + Number(v || 0), 0);
  const invTotal = Number(life.investigate_total || 0);
  const invPerMin = Number(life.investigate_per_min || 0);
  const invMax = Math.max(1, invTotal);
  const invPct = Math.round(100 * invTotal / invMax);
  const invChart = `<div class="mchart"><div class="mchart-title">Реакция на шум (investigate)</div>
    <div class="mchart-row"><div class="mchart-label">всего</div><div class="mchart-track"><div class="mchart-fill mchart-fill-blue" style="width:${invPct}%"></div></div><div class="mchart-val">${esc(invTotal)}</div></div>
    <div class="small muted">в среднем ${esc(invPerMin.toFixed(2))} на минуту прогонов; соц. событий логов: ${esc(Number(life.lair_social_total || 0))}</div></div>`;
  const subFmt = v => `${v} (${subTotal > 0 ? Math.round(100 * Number(v) / subTotal) : 0}%)`;
  container.innerHTML = `<div class="monster-charts">
    ${_barChart('Распределение мирных занятий', sub, subFmt)}
    ${_barChart('Миграции по биомам', biomes, v => String(v))}
    ${_barChart('Средний клад логова (макс за прогон)', lairs, v => Number(v).toFixed(1))}
    ${invChart}
  </div>`;
}

function renderPolicyPaths(container, paths) {
  if (!container) return;
  const rows = (paths || []);
  if (!rows.length) { container.innerHTML = '<div class="muted">Нет данных policy tree в выборке.</div>'; return; }
  container.innerHTML = `<table><thead><tr><th>Лист</th><th>Путь по дереву</th><th>Кол-во</th><th>Ср. вес</th><th>Ср. увер.</th><th>Почему</th></tr></thead><tbody>
    ${rows.map(p => `<tr><td>${esc(POLICY_LEAF_RU[p.action] || p.action)} <span class="small muted">(${esc(p.action)})</span></td><td class="small">${esc(p.path)}</td><td>${esc(p.n)}</td><td>${num(p.avg_weight, 2)}</td><td>${num(p.avg_confidence, 2)}</td><td class="small">${esc(p.reason || '')}</td></tr>`).join('')}
  </tbody></table>`;
}

const GOBLIN_STATES = {
  '0': { name: 'Бездействует', desc: 'Стоит/ничего полезного не делает. Много этого = ИИ завис или нет целей.' },
  '1': { name: 'Бродит', desc: 'Ходит рядом/ищет занятие. Норма в простое, плохо если заменяет переноску/бой/побег.' },
  '2': { name: 'Идёт к цели', desc: 'Движется к назначенной точке (еда/камень/маркер/носилки и т.п.).' },
  '3': { name: 'Несёт носилки', desc: 'Гоблин занял ручку и помогает переносить короля. Это ключевое состояние для миссии.' },
  '4': { name: 'Собирает/взаимодействует', desc: 'Подбирает золото, еду, камни, берёт награду/флаг разведки.' },
  '5': { name: 'Охраняет', desc: 'Держится рядом для защиты/контроля зоны (если используется логикой).' },
  '6': { name: 'Атакует', desc: 'Сражается с врагом. Важно смотреть вместе с потерями и побегами.' },
  '7': { name: 'Убегает', desc: 'Паника/отступление из-за низкого HP, морали или бурст-урона.' },
  '8': { name: 'Лечится', desc: 'Отошёл в безопасное место и восстанавливает здоровье.' },
  '9': { name: 'Грабит деревню', desc: 'Потрошит амбар или грядку; урон или крик жителей могут прервать грабёж.' },
};

const ENEMY_STATES = {
  '0': { name: 'Дома: стоит', desc: 'Враг у своего логова, без активной цели.' },
  '1': { name: 'Дома: бродит', desc: 'Патруль/движение рядом с логовом.' },
  '2': { name: 'Спит', desc: 'Неактивен (для громил/по типу врага).' },
  '3': { name: 'Патрулирует', desc: 'Ходит по маршруту/зоне.' },
  '4': { name: 'Охраняет', desc: 'Сторожит позицию.' },
  '5': { name: 'Тревога', desc: 'Что-то заметил, проверяет/ищет цель.' },
  '6': { name: 'Преследует', desc: 'Активно гонится за целью.' },
  '7': { name: 'Возвращается домой', desc: 'Потерял цель/вышел за поводок и идёт обратно.' },
  '8': { name: 'Вылазка из логова', desc: 'Привязанный монстр скитается вокруг логова в поисках добычи (до конца времени вылазки).' },
  '9': { name: 'Отступает в логово', desc: 'Раненый монстр вылазки убегает обратно в логово восстанавливаться.' },
};

const COUNTER_META = {
  goblin_spawned: ['Создано гоблинов', 'Сколько союзных юнитов появилось за прогон.'],
  enemy_spawned: ['Создано врагов', 'Сколько врагов появилось за прогон.'],
  goblin_died: ['Погибло гоблинов', 'Потери союзников. Высокое значение = ИИ умирает/плохо убегает.'],
  enemy_died: ['Погибло врагов', 'Сколько врагов уничтожено.'],
  attack_started: ['Начато атак', 'Сколько раз гоблины входили в атаку (по смене решения).'],
  flee_started: ['Начато побегов', 'Сколько раз гоблины начинали отступление.'],
  no_attack: ['Отказов от атаки', 'Враг рядом, но план атаки не прошёл (опасно/невыгодно/условия).'],
  carry_attached: ['Взялись за носилки', 'Сколько раз гоблин прицепился к носилкам.'],
  carry_detached: ['Отцепились от носилок', 'Сколько раз бросили носилки (кончилась мотивация/опасность/нет цели).'],
  stuck_events: ['Застревания (детект)', 'Юнит не продвигался по пути; сработала автоперепрокладка.'],
  reward_claimed: ['Наград получено', 'Сколько наград реально забрали (убийство/разведка).'],
  gold_picked: ['Подобрано золота', 'Сколько раз подняли золото (в казну).'],
  lair_sally: ['Вылазок из логов', 'Сколько привязанных монстров вышло на охоту по таймеру.'],
  lair_defender_spawn: ['Защитников логов', 'Сколько монстров вышло по тревоге при атаке на логово.'],
  lair_alarm: ['Тревог в логах', 'Сколько раз срабатывала тревога (кд 12 с на логово).'],
  lair_hit: ['Ударов по логам', 'Сколько раз гоблины били по логову.'],
  lair_retreat: ['Отступлений в лог', 'Сколько вылазок вернулись в логово при низком HP или по таймеру.'],
  lair_destroyed: ['Разрушено логов', 'Сколько логов уничтожено (клад + личная награда + выплата баунти).'],
  enemy_level_up: ['Прокачек врагов', 'Сколько раз монстры повысили уровень за часовой прогон.'],
  lair_cap_blocked: ['Отказов по лимиту логова', 'Попытка спавна отклонена: пул привязанных заполнен.'],
  global_cap_blocked: ['Отказов по общему лимиту', 'Попытка спавна отклонена: достигнут общий кап врагов.'],
  attack_lair_started: ['Начато штурмов логов', 'Сколько раз гоблины выбрали атаку логова по награде.'],
  bounty_lair_claimed: ['Наград за логово выплачено', 'Сколько баунти на логово успешно выплачено.'],
  camp_formed: ['Стоянок разбито', 'Сколько раз король останавливался надолго и появлялась стоянка.'],
  camp_broken: ['Стоянок разобрано', 'Сколько раз стоянка сворачивалась при движении короля.'],
  camp_tent_heal: ['Лечений в палатке', 'Сколько тиков лечения дала палатка (анти-AFK: до порога 30–55% HP).'],
  camp_pile_level: ['Рост мусорных куч', 'Сколько раз куча мусора повысила уровень от долгого простоя.'],
  camp_rat_spawned: ['Крыс лагеря появилось', 'Сколько лагерных крыс вышло из куч (без золота, только 1 опыт).'],
  camp_vermin_killed: ['Крыс лагеря убито', 'Сколько лагерных крыс убили гоблины.'],
  pack_formed: ['Стай сформировано', 'Сколько раз гоблины выбирали держаться вместе с лидером стаи.'],
  archer_joined_ally: ['Лучников присоединилось к союзнику', 'Сколько раз лучник в опасности шёл к ближайшему гоблину.'],
  drum_followed_warrior: ['Барабанщик пошёл за воином', 'Сколько раз барабанщик переходил к своему воину для поддержки.'],
  enemy_passive_xp_tick: ['Монстры: пассивный опыт', 'Сколько тиков мирного накопления опыта сработало у монстров.'],
  enemy_peaceful_state_total: ['Монстры: мирные занятия', 'Сколько раз монстры выбирали охоту/отдых/тренировку/спарринг/метку/миграцию.'],
  enemy_stuck_detected: ['Монстры: застревания', 'Сколько раз монстр 60+ сек не двигался в пути (сигнал бага).'],
  enemy_investigate_triggered: ['Монстры: реакция на шум', 'Сколько раз умные монстры пошли проверять шум/следы.'],
  lair_treasure_added: ['Логова: клад пополнен', 'Сколько золота монстры унесли в клад логова.'],
  lair_reinforcement_up: ['Логова: укрепление', 'Сколько раз логово укреплялось за 2 минуты без боя.'],
  enemy_migration: ['Монстры: миграция', 'Сколько раз кабаны/пауки смещали свою территорию.'],
  enemy_spar_pair: ['Монстры: спарринг', 'Сколько раз монстры набирались опыта в спарринге.'],
  enemy_mentor_tick: ['Монстры: менторство', 'Сколько раз молодой монстр учился у старшего.'],
  lair_revenge_sally: ['Логова: вылазка мести', 'Сколько раз укреплённое логово с кладом само устроило вылазку.'],
  lair_heal: ['Логова: лечение монстров', 'Сколько HP монстры восстановили, отступив в логово.'],
  goblin_unstuck_teleport: ['Гоблины: авто-выдергивание', 'Сколько раз застрявший 45+ с гоблин был перемещён к союзнику.'],
  drum_calls: ['Барабанщик: барабанный зов', 'Сколько раз барабанщик сам создавал стимул барабана.'],
  pressure_wave_enemies: ['Давление: врагов в волнах', 'Сколько монстров пришло с волнами давления.'],
  kill_gold_earned: ['Гоблины: личное золото за убийства', 'Сколько личного золота убийцы получили за убитых врагов (на таланты).'],
  talent_picked: ['Гоблины: выбрано талантов', 'Сколько талантов куплено за личное золото.'],
  talent_tier_2_picked: ['Гоблины: талантов 2-го уровня', 'Сколько раз покупался второй талант ветки (12g).'],
  flee_reenter_count: ['Гоблины: повторные побеги', 'Сколько раз гоблин снова убегал во время 8-секундного кулдауна после лечения (детект цикла).'],
  goblin_revived: ['Гоблины: оживлено', 'Сколько павших гоблинов оживлено за золото через лазарет (Z).'],
  goblin_evolved: ['Развитие: становление классом', 'Сколько пеонов сменили класс по склонностям (воин/лучник/носильщик/собиратель/барабанщик).'],
  goblin_specialized: ['Развитие: ветка специализации', 'Сколько гоблинов 4+ уровня получили ветку специализации.'],
  evolution_peon_to_warrior: ['Становление: в воина', 'Пеоны, ставшие воинами (доминирует ближний бой + Сила).'],
  evolution_peon_to_archer: ['Становление: в лучника', 'Пеоны, ставшие лучниками (доминирует дальний бой + Ловкость).'],
  evolution_peon_to_carrier: ['Становление: в носильщика', 'Пеоны, ставшие носильщиками (доминирует переноска + Сила).'],
  evolution_peon_to_gatherer: ['Становление: в собирателя', 'Пеоны, ставшие собирателями (доминирует сбор + Ловкость).'],
  evolution_peon_to_drummer: ['Становление: в барабанщика', 'Пеоны, ставшие барабанщиками (доминирует поддержка).'],
  specialization_sniper: ['Ветка: Снайпер', 'Лучники с перевесом Ловкости: +25% дальность, +15% урон.'],
  specialization_hunter: ['Ветка: Охотник', 'Лучники с перевесом Силы: +20% скорость, +10% урон.'],
  specialization_veteran: ['Ветка: Ветеран', 'Воины с перевесом Силы: +20% HP, +15% урон.'],
  specialization_berserker: ['Ветка: Берсерк', 'Воины с перевесом Ловкости: +25% скорость, +20% урон при HP < 50%.'],
  specialization_foreman: ['Ветка: Старший носильщик', 'Носильщики с перевесом Ловкости: +20% HP, +15% скорость.'],
  specialization_porter: ['Ветка: Грузчик', 'Носильщики с перевесом Силы: +20% HP, +1 броня.'],
  specialization_treasure_hunter: ['Ветка: Кладоискатель', 'Собиратели с перевесом Силы: +20% золота с находок, +1 броня.'],
  specialization_pathfinder: ['Ветка: Следопыт', 'Собиратели с перевесом Ловкости: +20% скорость, +60 к поводку.'],
  specialization_shaman: ['Ветка: Шаман', 'Барабанщики с перевесом Ловкости: +30% радиус, +20% сила ауры.'],
  specialization_chieftain: ['Ветка: Вожак', 'Барабанщики с перевесом Силы: +20% HP, +1 броня, +60 к поводку.'],
  leader_carried: ['Лидеры: перенесено на новый уровень', 'Сколько лидеров перенесено со снимком (уровень, таланты, вещи) на новый уровень.'],
  return_to_king: ['Гоблины: автовозврат к дому', 'Сколько раз гоблин уходил дальше 1.8× личного радиуса и возвращался к королю/стоянке.'],
  roam_events: ['Гоблины: roam-вылазки', 'Сколько раз гоблин начинал самостоятельную вылазку вокруг дома.'],
  roam_beyond_leash: ['Гоблины: roam за личным радиусом', 'Сколько roam-якорей оказалось дальше personal_leash от дома.'],
  dist_sample_total: ['Дистанция: всего замеров', 'Замеры расстояния гоблинов от дома каждые 5 с.'],
  dist_le_200: ['Дистанция: ≤200 px', 'Замеры, где гоблин был в пределах 200 px от дома.'],
  dist_gt_500: ['Дистанция: >500 px', 'Замеры, где гоблин был дальше 500 px от дома.'],
  home_zone_samples: ['Дистанция: в personal_leash', 'Замеры, где гоблин был в пределах личного радиуса.'],
  far_zone_samples: ['Дистанция: дальше 1.8×leash', 'Замеры, где гоблин был в дальней зоне.'],
  enemy_hoard_raid: ['Монстры: миграция к кладу', 'Сколько раз кабан/разбойник смещался к богатому логову за добычей.'],
  pack_raid_started: ['Гоблины: рейд стаи', 'Сколько раз стая сама получила цель атаковать ближайшее логово.'],
  king_under_pressure: ['Король: давление', 'Сколько раз король был под атакой дольше 5 с и охрана получала +20 loyalty.'],
  lair_social_event: ['Логова: социальные события', 'Сколько раз двое жителей логова общались по расписанию.'],
  enemy_cascade_retreat: ['Монстры: каскадное отступление', 'Сколько раз после серии смертей рядом остальные монстры бежали/шли проверять.'],
  villages_spawned: ['Деревни: создано', 'Сколько враждебных деревень появилось на карте.'],
  village_skipped: ['Деревни: пропущено', 'Сколько деревень не удалось разместить (не нашлось площадки).'],
  villagers_spawned: ['Деревни: жителей создано', 'Сколько крестьян и старост появилось (включая респавн после восстановления).'],
  village_alert_started: ['Деревни: тревоги', 'Сколько раз жители замечали гоблинов и переходили к прогону.'],
  village_mob_formed: ['Деревни: ополчение собрано', 'Сколько раз крестьяне собрались в отряд для атаки.'],
  village_battle_started: ['Деревни: бой с ополчением', 'Сколько раз ополчение переходило к атаке на гоблинов.'],
  village_routed: ['Деревни: ополчение разбито', 'Сколько раз ополчение бежало (50% потерь или гибель старосты).'],
  village_raid_started: ['Деревни: начало грабежа', 'Сколько раз гоблин начинал грабить амбар или грядку.'],
  village_building_looted: ['Деревни: добыча взята', 'Сколько порций из амбара/грядок унесено гоблинами.'],
  village_looted: ['Деревни: разграблено', 'Сколько раз деревня полностью лишалась амбара и уходила на восстановление.'],
  village_recovered: ['Деревни: восстановлено', 'Сколько раз разграбленная деревня возвращалась к обычной жизни.'],
  villager_killed: ['Деревни: жителей убито', 'Сколько крестьян и старост погибло (даёт злость людей, но не опыт/золото гоблинам).'],
  human_anger_added: ['Люди: злость выросла', 'Суммарный прирост шкалы «злость людей» за грабежи и убийства.'],
  human_anger_decay: ['Люди: злость спала', 'Сколько единиц злости людей угасло со временем.'],
  gold_lure_taken: ['Золото: приманка подобрана', 'Сколько раз гоблины подбирали приманку G (без дохода казны и без опыта).'],
  punitive_squad_approaching: ['Каратели: анонс', 'Сколько раз король людей объявлял о подходе карательного отряда (за 75 с до входа).'],
  punitive_squad_called: ['Каратели: отряд вошёл', 'Сколько карательных отрядов вошло на карту с края.'],
  punitive_squad_arrived: ['Каратели: дошли до цели', 'Сколько раз карательный отряд достигал первой точки поиска (разграбленной деревни/короля).'],
  punitive_squad_defeated: ['Каратели: отряд разбит', 'Сколько раз гоблины разбивали карательный отряд (гибель капитана или всех бойцов).'],
  punitive_squad_withdrew: ['Каратели: отряд ушёл', 'Сколько раз карательный отряд не нашёл цель и покинул карту.'],
  punitive_units_killed: ['Каратели: бойцов убито', 'Сколько солдат карательного отряда погибло.'],
  punitive_stuck_detected: ['Каратели: застревания', 'Сколько раз карательный отряд не мог продолжить путь (сигнал бага).'],
};

function stateName(side, code) {
  const map = side === 'enemy' ? ENEMY_STATES : GOBLIN_STATES;
  return (map[String(code)] || {name: `Неизвестно (${code})`}).name;
}
function stateDesc(side, code) {
  const map = side === 'enemy' ? ENEMY_STATES : GOBLIN_STATES;
  return (map[String(code)] || {desc: 'Неописанное состояние.'}).desc;
}

function filterParams() {
  const p = new URLSearchParams();
  const sc = el('fScenario').value.trim();
  const src = el('fSource') ? el('fSource').value.trim() : '';
  const minS = el('fMinSec').value.trim();
  const maxS = el('fMaxSec').value.trim();
  if (sc) p.set('scenario', sc);
  if (src) p.set('source', src);
  if (minS !== '') p.set('min_seconds', minS);
  if (maxS !== '') p.set('max_seconds', maxS);
  return p;
}

function withFilters(path) {
  const p = filterParams();
  const qs = p.toString();
  return qs ? `${path}?${qs}` : path;
}

function renderCards(summary, runs) {
  const totals = {};
  for (const c of (summary.counter_avg||[])) totals[c.name] = c.sum_value;
  const runCount = summary.runs || 0;
  const avgCarry = runCount ? (Number(totals.carry_attached||0) / runCount) : 0;
  const avgFlee = runCount ? (Number(totals.flee_started||0) / runCount) : 0;
  const avgNoAtk = runCount ? (Number(totals.no_attack||0) / runCount) : 0;
  const deaths = Number(totals.goblin_died||0);
  const attacks = Number(totals.attack_started||0);
  const dangerRatio = (deaths + Number(totals.flee_started||0)) / Math.max(1, attacks);
  const liveCount = ((summary.by_source||[]).find(x => x.source === 'live_gameplay') || {}).runs || 0;
  const cards = [
    ['Прогонов в выборке', runCount],
    ['Живых прогонов (ручная игра)', liveCount],
    ['Средне: брались за носилки', num(avgCarry,2)],
    ['Средне: побегов', num(avgFlee,2)],
    ['Средне: отказов от атаки', num(avgNoAtk,2)],
    ['Потери гоблинов (всего)', deaths],
    ['Индекс опасности', num(dangerRatio,2)],
  ];
  el('summaryCards').innerHTML = cards.map(([label,value]) => `
    <div class="card"><div class="label">${esc(label)}</div><div class="value">${esc(value)}</div></div>
  `).join('');
  const parts = [];
  const ps = filterParams();
  if (ps.get('scenario')) parts.push(`сценарий=${ruScenario(ps.get('scenario'))}`);
  if (ps.get('source')) parts.push(`источник=${ps.get('source') === 'live_gameplay' ? 'живая игра' : ps.get('source')}`);
  if (ps.get('min_seconds')) parts.push(`от ${ps.get('min_seconds')} сек`);
  if (ps.get('max_seconds')) parts.push(`до ${ps.get('max_seconds')} сек`);
  el('filterStatus').textContent = parts.length ? `Активен фильтр: ${parts.join(', ')}` : 'Фильтр не задан (показаны все прогоны).';
}

function renderCounters(summary) {
  const rows = (summary.counter_avg||[]);
  if (!rows.length) { el('countersTable').innerHTML = '<div class="muted">Нет данных</div>'; return; }
  el('countersTable').innerHTML = `
    <table><thead><tr><th>Метрика</th><th>Что означает</th><th>Сумма</th><th>Среднее за прогон</th></tr></thead>
    <tbody>
      ${rows.map(r => {
        const meta = COUNTER_META[r.name] || [r.name, 'Техническая метрика.'];
        return `<tr><td>${esc(meta[0])}<div class="small">${esc(r.name)}</div></td><td class="small">${esc(meta[1])}</td><td>${Number(r.sum_value).toFixed(0)}</td><td>${Number(r.avg_value).toFixed(2)}</td></tr>`;
      }).join('')}
    </tbody></table>`;
}

function renderStateBars(summary) {
  const rows = (summary.state_totals||[]);
  if (!rows.length) { el('stateBars').innerHTML = '<div class="muted">Нет данных</div>'; return; }
  const bySide = {};
  for (const r of rows) { (bySide[r.side] ||= []).push(r); }
  let html = '';
  for (const side of Object.keys(bySide)) {
    const list = bySide[side];
    const max = Math.max(...list.map(x => Number(x.samples)||0), 1);
    const sideName = side === 'enemy' ? 'Враги' : 'Гоблины';
    html += `<h3 style="margin:10px 0 6px 0;">${esc(sideName)}</h3>`;
    html += list.map(x => {
      const v = Number(x.samples)||0;
      const pct = (v/max*100).toFixed(1);
      const name = stateName(side, x.state);
      return `<div class="bar-row"><div class="small">${esc(name)}<div class="muted">код ${esc(x.state)}</div></div><div class="bar-track"><div class="bar-fill" style="width:${pct}%"></div></div><div class="small">${v}</div></div>`;
    }).join('');
  }
  el('stateBars').innerHTML = html;
}

function renderLegends() {
  const make = (side, map) => Object.entries(map).map(([code, v]) => `
    <div class="legend-item"><span class="legend-name">${esc(v.name)}</span><span class="legend-id">(код ${esc(code)})</span><div class="small">${esc(v.desc)}</div></div>
  `).join('');
  el('goblinStateLegend').innerHTML = make('goblin', GOBLIN_STATES);
  el('enemyStateLegend').innerHTML = make('enemy', ENEMY_STATES);
}

function renderGuide() {
  const items = [
    ['Несут ли гоблины короля?', 'Смотри «Средне: брались за носилки», «Надёжность переноски» и долю состояния «Несёт носилки». Если цель поставлена, а переноски мало — сломана мотивация/выбор цели.'],
    ['Трусливость / агрессия', 'Сравни «Начато атак», «Отказов от атаки», «Начато побегов», «Погибло гоблинов». Много отказов + мало атак при живых гоблинах = трусливый/заблокированный ИИ.'],
    ['Залипание / безделье', 'Большая доля «Бродит/Бездействует/Идёт к цели» при низком прогрессе миссии = юниты не выбирают полезное действие (или нет цели/пути).'],
    ['Опасность боя', '«Индекс опасности» = (побеги + смерти гоблинов) / атаки. Растёт, когда бои заканчиваются плохо.'],
    ['Экономика/награды', 'Воронка «подобрано золото → взялись за носилки → получено наград». Провал в середине = ломается цикл мотивации/переноски/награды.'],
    ['Что логировать дальше (для “почему?”)', 'Событие решения: время/юнит/выбранное действие/цель + score + 2-я альтернатива + причина (ratio/порог, HP, дистанция, мораль, опасность, нет пути). Это даёт ответ “почему сделал X, а не Y”.'],
  ];
  el('aiGuide').innerHTML = items.map(([t,d]) => `<div class="item"><b>${esc(t)}</b><div class="small">${esc(d)}</div></div>`).join('');
}

function renderFunnel(summary) {
  const totals = {};
  for (const c of (summary.counter_avg||[])) totals[c.name] = Number(c.sum_value||0);
  const steps = [
    ['Подобрано золота', totals.gold_picked||0, 'Сколько раз гоблины подняли золото.'],
    ['Взялись за носилки', totals.carry_attached||0, 'Сколько раз реально прицепились нести.'],
    ['Получено наград', totals.reward_claimed||0, 'Сколько наград (бой/разведка) было получено.'],
  ];
  const max = Math.max(1, ...steps.map(s=>s[1]));
  const carryRate = (totals.carry_attached||0) / Math.max(1, (totals.gold_picked||0));
  const rewardPerCarry = (totals.reward_claimed||0) / Math.max(1, (totals.carry_attached||0));
  el('funnel').innerHTML = `
    ${steps.map(([name,v,desc])=>{
      const pct = (v/max*100).toFixed(1);
      return `<div class="bar-row"><div class="small"><b>${esc(name)}</b><div class="muted">${esc(desc)}</div></div><div class="bar-track"><div class="bar-fill" style="width:${pct}%"></div></div><div class="small">${v}</div></div>`;
    }).join('')}
    <div class="small" style="margin-top:10px;">
      Конверсия «золото → носилки»: <b>${num(carryRate*100,1)}%</b> &nbsp;|&nbsp;
      «носилки → награды»: <b>${num(rewardPerCarry*100,1)}%</b>
      <div class="muted">Примечание: это грубая воронка по текущим счётчикам. Для точной причинности нужен лог событий с id цели/награды.</div>
    </div>`;
}

function renderDecisionReasons(summaryOrRun) {
  const rows = summaryOrRun.decision_reasons || [];
  if (!rows.length) { el('decisionReasons').innerHTML = '<div class="muted">Пока нет decision-логов. Запусти новые симуляции (после инструментации шага 1).</div>'; return; }
  el('decisionReasons').innerHTML = `
    <table><thead><tr><th>Действие</th><th>Причина</th><th>Кол-во</th><th>Средний score</th></tr></thead>
    <tbody>
      ${rows.map(r => `<tr><td>${esc(r.action)}</td><td>${esc(r.reason)}</td><td>${esc(r.n)}</td><td>${num(r.avg_score,2)}</td></tr>`).join('')}
    </tbody></table>`;
}

function renderDiagnostics(summary) {
  const totals = {};
  for (const c of (summary.counter_avg||[])) totals[c.name] = Number(c.sum_value||0);
  const runs = Math.max(1, Number(summary.runs||0));
  const attacks = totals.attack_started||0;
  const flees = totals.flee_started||0;
  const noAtk = totals.no_attack||0;
  const gDead = totals.goblin_died||0;
  const eDead = totals.enemy_died||0;
  const carryA = totals.carry_attached||0;
  const carryD = totals.carry_detached||0;
  const rewards = totals.reward_claimed||0;
  const states = summary.state_totals||[];
  const gStates = states.filter(x=>x.side==='goblin');
  const gTotal = Math.max(1, gStates.reduce((a,x)=>a+Number(x.samples||0),0));
  const g = (code) => Number((gStates.find(x=>String(x.state)===String(code))||{}).samples||0);
  const idleWander = (g(0)+g(1)+g(2))/gTotal;
  const carrying = g(3)/gTotal;
  const fleeingShare = g(7)/gTotal;
  const attackingShare = g(6)/gTotal;

  const rules = [];
  const warn = (level, title, text) => rules.push({level,title,text});
  if (noAtk/Math.max(1,attacks+noAtk) > 0.15) warn('bad','Много отказов от атаки', `Отказы ${(noAtk/Math.max(1,attacks+noAtk)*100).toFixed(1)}%. Проверить порог ratio/required, дистанцию, союзников, morale/fear.`);
  if (attacks < runs*1) warn('warn','Мало атак', `Атак мало (${attacks} на ${runs} прогонов). Возможно трусливость, плохой выбор цели или нет контакта.`);
  if (flees > attacks*0.8 && attacks>0) warn('warn','Много побегов относительно атак', `Побегов ${flees}, атак ${attacks}. Проверить пороги HP/morale/burst и безопасную дистанцию.`);
  if (gDead > eDead && (gDead+eDead)>0) warn('bad','Гоблины проигрывают размен', `Погибло гоблинов ${gDead}, врагов ${eDead}. ИИ дерётся в плохих условиях или поздно убегает.`);
  if (carrying < 0.1) warn('warn','Мало времени на переноску', `Доля состояния "Несёт носилки" ${(carrying*100).toFixed(1)}%. Проверить условие наличия цели, мотивацию, выбор carry.`);
  if (idleWander > 0.45) warn('warn','Много блуждания/простоя', `Доля idle/wander/move ${(idleWander*100).toFixed(1)}%. Юниты часто не находят полезное действие.`);
  if (carryD > carryA*0.6 && carryA>0) warn('warn','Часто бросают носилки', `Отцеплений ${carryD} при ${carryA} захватах. Смотреть причины: нет цели, нет мотивации, страх/атака.`);
  if (rewards===0 && runs>0) warn('warn','Награды не забираются', 'За выборку нет полученных наград. Проверь механику наград/досягаемость/приоритеты.');
  if (!rules.length) warn('ok','Явных аномалий по грубым порогам не видно', 'Это не значит, что ИИ идеален. Для точной диагностики нужны события решений с причинами и score.');

  const color = (lvl) => lvl==='bad' ? '#c75b5b' : (lvl==='warn' ? '#d2a84a' : '#6fbf73');
  el('diagnostics').innerHTML = rules.map(r => `
    <div class="item" style="border-left:4px solid ${color(r.level)}">
      <b>${esc(r.title)}</b>
      <div class="small">${esc(r.text)}</div>
    </div>`).join('');
}

function ruOutcome(r) {
  const e = String(r && r.ended_reason || '').toLowerCase();
  if (e === 'won' || String(r && r.phase) === '1') return 'Победа';
  if (e === 'lost' || String(r && r.phase) === '2') return 'Поражение';
  if (e === 'time_limit') return 'Лимит времени';
  return e ? e : '—';
}
function renderRuns(runs) {
  if (!runs.length) { el('runsTable').innerHTML = '<div class="muted">В выборке нет прогонов.</div>'; return; }
  el('runsTable').innerHTML = `
    <table><thead><tr>
      <th>ID</th><th>Дата/время</th><th>Сценарий</th><th>Итог</th><th>Seed</th><th>Длит. (сек)</th><th>Гоблины живы</th><th>Враги живы</th><th>Золото</th><th>Сигналы</th>
    </tr></thead><tbody>
      ${runs.map(r => {
        const c = r.counters || {};
        const key = `атаки:${c.attack_started||0} побеги:${c.flee_started||0} отказ:${c.no_attack||0} смертьГ:${c.goblin_died||0} несли:${c.carry_attached||0}`;
        const outcome = ruOutcome(r);
        const ocolor = outcome === 'Победа' ? '#6fbf73' : (outcome === 'Поражение' ? '#c75b5b' : '#d2a84a');
        return `<tr class="run-row" data-id="${r.id}" style="cursor:pointer">
          <td>${r.id}</td><td class="small">${esc(r.created_at)}</td><td>${esc(ruScenario(r))}</td><td style="color:${ocolor}">${esc(outcome)}</td><td>${esc(r.seed)}</td>
          <td>${esc(Number(r.seconds).toFixed(1))}</td><td>${esc(r.goblins_alive)}</td><td>${esc(r.enemies_alive)}</td><td>${esc(r.gold)}</td>
          <td class="small">${esc(key)}</td>
        </tr>`;
      }).join('')}
    </tbody></table>`;
  document.querySelectorAll('.run-row').forEach(row => row.addEventListener('click', () => loadRun(row.dataset.id)));
}

let lastRunDetail = null;

const STATE_COLORS = {
  '0':'#777', '1':'#8aa0b6', '2':'#5fa8d3', '3':'#7cc36a', '4':'#d2c35a', '5':'#4ea07a', '6':'#e07a5f', '7':'#d25a8a', '8':'#7a8fe0'
};
function renderMiniTimeline(timeline, side, title) {
  const tl = (timeline||[]).slice(-80);
  if (!tl.length) return `<div class="muted">нет данных</div>`;
  const rows = tl.map(s => {
    const obj = s[side==='enemy'?'e':'g'] || {};
    const total = Math.max(1, Object.values(obj).reduce((a,b)=>a+Number(b||0),0));
    const segs = Object.entries(obj).map(([k,v]) => {
      const w = (Number(v)/total*100);
      const color = STATE_COLORS[String(k)] || '#999';
      return `<span title="${esc(stateName(side,k))}: ${v}" style="display:inline-block;height:100%;width:${w}%;background:${color}"></span>`;
    }).join('');
    return `<div style="display:grid;grid-template-columns:52px 1fr;gap:8px;align-items:center;margin:2px 0;">
      <div class="small">${num(s.t,1)}с</div>
      <div style="height:14px;background:#0f1318;border:1px solid var(--line);border-radius:4px;overflow:hidden;white-space:nowrap">${segs}</div>
    </div>`;
  }).join('');
  const legend = Object.entries(side==='enemy'?ENEMY_STATES:GOBLIN_STATES).map(([k,v]) => `<span class="small" style="margin-right:10px;"><span style="display:inline-block;width:10px;height:10px;background:${STATE_COLORS[k]||'#999'};margin-right:4px;border-radius:2px;"></span>${esc(v.name)}</span>`).join('');
  return `<div><div style="margin-bottom:8px;">${legend}</div>${rows}</div>`;
}

function renderRunDetail(r, unitFilter) {
  const counters = Object.entries(r.counters||{}).map(([k,v]) => {
    const meta = COUNTER_META[k] || [k,''];
    return `<div>${esc(meta[0])}</div><div>${esc(v)}</div>`;
  }).join('');
  const states = Object.entries(r.state_samples||{}).map(([side, obj]) => {
    return Object.entries(obj||{}).map(([st,n]) => `<div>${esc(side==='enemy'?'Враг':'Гоблин')}: ${esc(stateName(side, st))}</div><div>${esc(n)}</div>`).join('');
  }).join('');
  const gobs = (r.goblins||[]).map(g => {
    const cls = `${g.type||'—'}${g.specialization ? ' / ' + g.specialization : ''}`;
    const ap = g.aptitude || {};
    const aptRu = {melee:'ближний бой', ranged:'дальний бой', carry:'переноска', gather:'сбор', support:'поддержка'};
    let dom = '', domv = 0, total = 0;
    for (const [k,v] of Object.entries(ap)) { const n = Number(v)||0; total += n; if (n > domv) { domv = n; dom = k; } }
    const growth = `СИЛ+${g.str_growth||0}/ЛОВ+${g.agi_growth||0}`;
    const aptTxt = (total > 0 && domv > 0) ? `${aptRu[dom]||dom} ${Math.round(domv/total*100)}% (${growth})` : `ровная (${growth})`;
    return `<tr><td>${esc(g.name)}</td><td>${esc(cls)}</td><td>${esc(g.level)}</td><td>${esc(g.hp)}/${esc(g.max_hp)}</td><td>${esc(aptTxt)}</td><td>${esc(g.motivation)}</td><td>${esc(g.personal_gold)}</td><td>${esc(stateName('goblin', g.state))}</td></tr>`;
  }).join('');
  const reasons = (r.decision_reasons||[]).map(x => `<tr><td>${esc(ruAction(x.action))} <span class="small muted">(${esc(x.action)})</span></td><td>${esc(ruReason(x.reason))} <span class="small muted">(${esc(x.reason)})</span></td><td>${esc(x.n)}</td><td>${num(x.avg_score,2)}</td></tr>`).join('');
  const uf = (unitFilter||'').toLowerCase().trim();
  const af = (window._actionFilter||'').toLowerCase().trim();
  const rf = (window._reasonFilter||'').toLowerCase().trim();
  const decsAll = (r.decisions||[]).filter(x =>
    (!uf || String(x.unit_name||'').toLowerCase().includes(uf)) &&
    (!af || String(x.action||'').toLowerCase().includes(af)) &&
    (!rf || String(x.reason||'').toLowerCase().includes(rf))
  );
  const decs = decsAll.slice(0,120).map(x => {
    let cands='', policy='';
    try { const ex=JSON.parse(x.extra_json||'{}'); const ac=ex.all_candidates||ex.candidates_top||[]; cands = ac.map(c=>`${c.action}:${Number(c.score||0).toFixed(2)}(${c.reason||''})`).join(' | '); policy = ex.policy_path || (ex.policy_action ? String(ex.policy_action) : ''); } catch(e) {}
    return `<tr><td class="small">${num(x.t,1)}</td><td>${esc(x.unit_name)}</td><td>${esc(ruAction(x.action))} <span class="small muted">(${esc(x.action)})</span></td><td>${esc(ruReason(x.reason))} <span class="small muted">(${esc(x.reason)})</span></td><td class="small">${esc(x.target)}</td><td>${num(x.score,2)}</td><td class="small">${esc(x.alt1_action||'')}${x.alt1_action?` (${num(x.alt1_score,2)})`:''}</td><td class="small">${esc(x.alt2_action||'')}${x.alt2_action?` (${num(x.alt2_score,2)})`:''}</td><td>${esc(x.hp)}/${esc(x.hp_max)}</td><td>${num(x.motivation,0)}</td><td class="small">${esc(cands)}</td><td class="small">${esc(policy)}</td></tr>`;
  }).join('');
  // why-not-x aggregate from visible decisions
  const why = {};
  for (const x of decsAll) {
    try { const ex=JSON.parse(x.extra_json||'{}'); const ac=ex.all_candidates||[]; const chosen=x.action;
      for (const c of ac) { if ((c.action||'') !== chosen) { const k=`${c.action} :: ${c.reason||''}`; why[k]=(why[k]||0)+1; } }
    } catch(e) {}
    if (['no_attack','detach','flee','path_fail','stuck','dead','damage_taken'].includes(String(x.action))) {
      const k=`${x.action} :: ${x.reason||''}`; why[k]=(why[k]||0)+1;
    }
  }
  const whyRows = Object.entries(why).sort((a,b)=>b[1]-a[1]).slice(0,20).map(([k,n])=>`<tr><td>${esc(k)}</td><td>${n}</td></tr>`).join('');
  const tl = (r.timeline||[]).slice(-60);
  const tlRows = tl.map(s => {
    const g = s.g || {}; const e = s.e || {};
    const gTxt = Object.entries(g).map(([k,v])=>`${stateName('goblin',k)}:${v}`).join(', ');
    const eTxt = Object.entries(e).map(([k,v])=>`${stateName('enemy',k)}:${v}`).join(', ');
    return `<tr><td>${num(s.t,1)}</td><td class="small">${esc(gTxt)}</td><td class="small">${esc(eTxt)}</td><td>${esc(s.g_alive ?? '')}</td><td>${esc(s.e_alive ?? '')}</td></tr>`;
  }).join('');
  const wes = (r.world_events||[]).slice(0,120).map(w => `<tr><td class="small">${num(w.t,1)}</td><td>${esc(w.event)}</td><td class="small">${esc(w.meta_json||'')}</td></tr>`).join('');
  el('runDetail').innerHTML = `
    <div class="row" style="margin-bottom:10px;">
      <label>Фильтр по юниту<input id="unitFilter" type="text" placeholder="имя гоблина" value="${esc(unitFilter||'')}" /></label>
      <label>Фильтр по действию<input id="actionFilter" type="text" placeholder="attack/no_attack/carry..." value="${esc(window._actionFilter||'')}" /></label>
      <label>Фильтр по причине<input id="reasonFilter" type="text" placeholder="too_risky_ratio..." value="${esc(window._reasonFilter||'')}" /></label>
      <div style="margin-top:22px"><button id="applyUnitFilterBtn" class="secondary">Применить</button></div>
    </div>
    <div class="kv">
      <div class="muted">ID прогона</div><div>${esc(r.id)}</div>
      <div class="muted">Сценарий / seed / длительность</div><div>${esc(ruScenario(r))} / ${esc(r.seed)} / ${esc(Number(r.seconds).toFixed(1))} сек</div>
      <div class="muted">Итог</div><div>${esc(ruOutcome(r))}${r.ended_reason ? ' (' + esc(r.ended_reason) + ')' : ''}</div>
      <div class="muted">Источник</div><div>${esc(r.source === 'live_gameplay' || r.scenario === 'live_play' ? 'Живой игровой опыт (ручная игра)' : 'Симуляция')}</div>
      <div class="muted">Живы (гоблины / враги) / золото</div><div>${esc(r.goblins_alive)} / ${esc(r.enemies_alive)} / ${esc(r.gold)}</div>
      <div class="muted">Конфиг</div><div class="small">${esc(JSON.stringify(r.config||{}))}</div>
    </div>
    <h3 style="margin:14px 0 8px 0;">Счётчики</h3>
    <div class="kv">${counters || '<div class="muted">-</div><div></div>'}</div>
    <h3 style="margin:14px 0 8px 0;">Сэмплы состояний</h3>
    <div class="kv">${states || '<div class="muted">-</div><div></div>'}</div>
    <h3 style="margin:14px 0 8px 0;">Снимок гоблинов (конец прогона)</h3>
    <table><thead><tr><th>Имя</th><th>Класс / ветка</th><th>Уровень</th><th>HP</th><th>Склонность (рост)</th><th>Мотивация</th><th>Личное золото</th><th>Состояние</th></tr></thead><tbody>${gobs || '<tr><td colspan="8" class="muted">нет</td></tr>'}</tbody></table>
    <h3 style="margin:14px 0 8px 0;">Причины решений (этот прогон)</h3>
    <table><thead><tr><th>Действие</th><th>Причина</th><th>Кол-во</th><th>Средний score</th></tr></thead><tbody>${reasons || '<tr><td colspan="4" class="muted">нет decision-логов</td></tr>'}</tbody></table>
    <h3 style="margin:14px 0 8px 0;">Журнал решений (до 120) ${uf ? `(фильтр: ${esc(uf)})` : ''}</h3>
    <table><thead><tr><th>t (сек)</th><th>Юнит</th><th>Действие</th><th>Причина</th><th>Цель</th><th>Score</th><th>Альт. 1</th><th>Альт. 2</th><th>HP</th><th>Мотивация</th><th>Кандидаты (why not X)</th><th>Policy path</th></tr></thead><tbody>${decs || '<tr><td colspan="12" class="muted">нет decision-логов</td></tr>'}</tbody></table>
    <h3 style="margin:14px 0 8px 0;">Why not X (агрегация по отфильтрованным решениям)</h3>
    <table><thead><tr><th>Кандидат/событие :: причина</th><th>Кол-во</th></tr></thead><tbody>${whyRows || '<tr><td colspan="2" class="muted">нет данных</td></tr>'}</tbody></table>
    <h3 style="margin:14px 0 8px 0;">Дерево решений (этот прогон)</h3>
    <div id="runPolicyTree"></div>
    <div id="runPolicyExamples" style="margin-top:10px;"></div>
    <h3 style="margin:14px 0 8px 0;">Побуждения (drives, средние за прогон)</h3>
    <div id="runDrives"></div>
    <h3 style="margin:14px 0 8px 0;">Визуальный таймлайн состояний</h3>
    <div class="grid2">
      <div><h4 style="margin:0 0 8px 0;">Гоблины</h4>${renderMiniTimeline(r.timeline||[], 'goblin', 'Гоблины')}</div>
      <div><h4 style="margin:0 0 8px 0;">Враги</h4>${renderMiniTimeline(r.timeline||[], 'enemy', 'Враги')}</div>
    </div>
    <h3 style="margin:14px 0 8px 0;">Таймлайн (таблица, последние 60 сэмплов)</h3>
    <table><thead><tr><th>t (сек)</th><th>Гоблины (состояния:кол-во)</th><th>Враги (состояния:кол-во)</th><th>Гобл. живы</th><th>Враги живы</th></tr></thead><tbody>${tlRows || '<tr><td colspan="5" class="muted">нет таймлайна (запусти новый прогон после шага 3)</td></tr>'}</tbody></table>
    <h3 style="margin:14px 0 8px 0;">События мира (команды/фазы/стимулы)</h3>
    <table><thead><tr><th>t (сек)</th><th>Событие</th><th>Данные</th></tr></thead><tbody>${wes || '<tr><td colspan="3" class="muted">нет world-событий (запусти новый прогон)</td></tr>'}</tbody></table>
  `;
  renderPolicyTreeInto(document.getElementById('runPolicyTree'), r.policy_paths || [], r.policy_flows || [], r.policy_examples || [], 'Дерево решений (прогон #' + r.id + ')');
  renderPolicyExamples(document.getElementById('runPolicyExamples'), r.policy_examples || [], '');
  renderDrives(document.getElementById('runDrives'), r.drive_avgs || []);
  const btn = document.getElementById('applyUnitFilterBtn');
  if (btn) btn.addEventListener('click', () => {
    const v = document.getElementById('unitFilter').value || '';
    window._actionFilter = document.getElementById('actionFilter').value || '';
    window._reasonFilter = document.getElementById('reasonFilter').value || '';
    renderRunDetail(r, v);
  });
}
async function loadRun(id) {
  const r = await api(`/api/runs/${id}`);
  if (r.error) { el('runDetail').innerHTML = `<div class="muted">Ошибка: ${esc(r.error)}</div>`; return; }
  lastRunDetail = r;
  renderRunDetail(r, '');
}
async function refresh() {
  const [summary, runsResp] = await Promise.all([api(withFilters('/api/summary')), api(withFilters('/api/runs'))]);
  renderCards(summary, runsResp.runs || []);
  renderCounters(summary);
  renderStateBars(summary);
  renderFunnel(summary);
  renderDiagnostics(summary);
  renderPolicyTreeInto(el('policyTree'), summary.policy_paths || [], summary.policy_flows || [], summary.policy_examples || [], 'Дерево решений (выборка)');
  renderPolicyPaths(el('policyPaths'), summary.policy_paths || []);
  renderPolicyExamples(el('policyExamples'), summary.policy_examples || [], POLICY_FILTER);
  renderDrives(el('driveBars'), summary.drive_avgs || []);
  if (window.MotivationTree) {
    window.MotivationTree.setStats({
      runs: summary.runs || 0,
      drives: summary.drive_avgs || [],
      actions: summary.decision_reasons || [],
      counters: summary.counter_avg || []
    });
  }
  renderSocialStats(el('socialStats'), summary);
  renderMonsterLife(el('monsterLife'), summary);
  renderDecisionReasons(summary);
  const bad = (summary.decision_reasons||[]).filter(r => ['no_attack','detach','flee','path_fail','dead','damage_taken','attack_hit'].includes(String(r.action)));
  el('whyNot').innerHTML = bad.length ? `<table><thead><tr><th>Событие/отказ</th><th>Причина</th><th>Кол-во</th><th>Средний score</th></tr></thead><tbody>${bad.map(r=>`<tr><td>${esc(r.action)}</td><td>${esc(r.reason)}</td><td>${esc(r.n)}</td><td>${num(r.avg_score,2)}</td></tr>`).join('')}</tbody></table>` : '<div class="muted">Явных отказов/срывов не зафиксировано (или мало данных).</div>';
  renderRuns(runsResp.runs || []);
}

async function compareRuns() {
  const a = Number(el('cmpA').value);
  const b = Number(el('cmpB').value);
  if (!a || !b) { el('compareResult').innerHTML = '<div class="muted">Укажи оба ID.</div>'; return; }
  const [ra, rb] = await Promise.all([api(`/api/runs/${a}`), api(`/api/runs/${b}`)]);
  if (ra.error || rb.error) { el('compareResult').innerHTML = '<div class="muted">Ошибка загрузки прогонов.</div>'; return; }
  const keys = Array.from(new Set([...Object.keys(ra.counters||{}), ...Object.keys(rb.counters||{})])).sort();
  const rows = keys.map(k => {
    const va = Number((ra.counters||{})[k]||0); const vb = Number((rb.counters||{})[k]||0); const d = vb-va;
    const meta = COUNTER_META[k] || [k,''];
    return `<tr><td>${esc(meta[0])}</td><td>${va}</td><td>${vb}</td><td style="color:${d>0?'#d2a84a':(d<0?'#7cc36a':'#9aa7b4')}">${d>0?'+':''}${d}</td></tr>`;
  }).join('');
  el('compareResult').innerHTML = `
    <div class="small muted">A: #${esc(ra.id)} ${esc(ruScenario(ra))} seed=${esc(ra.seed)} ${num(ra.seconds,1)}с | B: #${esc(rb.id)} ${esc(ruScenario(rb))} seed=${esc(rb.seed)} ${num(rb.seconds,1)}с</div>
    <table><thead><tr><th>Метрика</th><th>A</th><th>B</th><th>Разница (B-A)</th></tr></thead><tbody>${rows}</tbody></table>`;
}

el('refreshBtn').addEventListener('click', refresh);
el('compareBtn').addEventListener('click', compareRuns);
el('applyFilterBtn').addEventListener('click', refresh);
el('resetFilterBtn').addEventListener('click', () => { el('fScenario').value=''; if (el('fSource')) el('fSource').value=''; el('fMinSec').value=''; el('fMaxSec').value=''; refresh(); });
el('saveBtn').addEventListener('click', async () => {
  const status = el('saveStatus');
  try {
    const payload = JSON.parse(el('jsonInput').value);
    const res = await api('/api/runs', { method:'POST', body: JSON.stringify(payload) });
    if (res.ok) {
      status.textContent = `Сохранено: прогон №${res.run_id}`;
      el('jsonInput').value = '';
      await refresh();
      await loadRun(res.run_id);
    } else {
      status.textContent = 'Ошибка: ' + (res.error || 'unknown');
    }
  } catch (e) {
    status.textContent = 'Ошибка JSON: ' + e.message;
  }
});

renderLegends();
renderGuide();
setupPolicyModal();
refresh().catch(e => {
  el('summaryCards').innerHTML = `<div class="muted">Ошибка загрузки: ${esc(e.message)}</div>`;
});
