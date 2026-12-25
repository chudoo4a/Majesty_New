// Independent streams keep geography stable when only the story changes.
function stream(seed, tag) {
  let x = seed >>> 0;
  for (const c of tag) x = Math.imul(x ^ c.charCodeAt(0), 16777619);
  return () => {
    x = (x + 0x6d2b79f5) | 0;
    let z = Math.imul(x ^ (x >>> 15), x | 1);
    z ^= z + Math.imul(z ^ (z >>> 7), z | 61);
    return ((z ^ (z >>> 14)) >>> 0) / 4294967296;
  };
}

const terrain = {
  meadow: ['Луг', '#cbd198', 'На открытых лугах много еды, но деревни быстро замечают чужаков.'],
  dark_forest: ['Тёмный лес', '#80ad89', 'В чаще носилки замедляются. У опушки растут грибы, в глубине охотятся пауки.'],
  bog: ['Топь', '#88b8ac', 'В трясине носилки теряют почти половину скорости. Ищите сухую дорогу и лечебные травы.'],
  rocky_ridge: ['Кряж', '#bba997', 'На склонах есть золотые жилы. Громилы охраняют узкие проходы.']
};

const stories = [
  {title:'Колокол под водой', start:'Затонный двор', finish:'Верхний звон',
   intro:'Люди подняли плотину. Вода уже лижет ножки трона. Старый звонарь помнит путь в верхнюю обитель, но её ворота откроются только на голос колокола.',
   task:'Донести короля до звонницы и ударить в колокол до затопления двора.',
   quiet:'Паромщики поднимают малый колокол. В горах отвечают, и ворота открываются с первого удара.',
   loud:'Паромщики спрятали язык колокола. Гоблины стучат короной по бронзе, пока за спиной смыкается погоня.'},
  {title:'Последний пир', start:'Пустой амбар', finish:'Дом закваски',
   intro:'Чёрная плесень съела зимние запасы. У короля в котелке осталась горсть живой закваски. За рекой стоит старая пекарня, где можно накормить весь род.',
   task:'Доставить котелок к печи и продержаться, пока поднимется первый хлеб.',
   quiet:'Мельники встречают короля с мукой. Первый каравай делят поровну между двумя берегами.',
   loud:'Мельники заперли склады. Хлеба хватает лишь на отряд. Наутро к дверям пекарни приходят голодные семьи.'}
];

function generate(seed) {
  const rng = stream(seed, 'geography');
  const pick = list => list[Math.floor(rng() * list.length)];
  const story = stories[Math.floor(stream(seed, 'story')() * stories.length)];
  // Five strips with shared vertices. A diagonal exists only on a shared bank.
  const x = [0, 144, 352, 558, 765, 920].map((v,i) =>
    i === 0 || i === 5 ? v : v + Math.round(rng()*32 - 16));
  const y = [0,1,2].map(() => 174 + Math.floor(rng()*114));
  const layers = [[0],[1,2],[3,4],[5,6],[7]];
  const high = rng() < .5 ? 0 : 1;
  const river = pick(['Сивая','Рябина','Талая','Веретёнка']);
  const nodes = [];
  layers.forEach((ids, col) => ids.forEach((id, row) => {
    const a = x[col], b = x[col+1], split = y[col-1];
    const top = row ? split : 0, bottom = ids.length === 1 || row ? 460 : split;
    const upland = row === high;
    let biome, name, task;
    if (id === 0) {
      biome = 'meadow'; name = story.start; task = 'Выведите двор на восток.';
    } else if (id === 7) {
      biome = 'dark_forest'; name = story.finish; task = story.task;
    } else if (col === 1) {
      biome = upland ? 'rocky_ridge' : 'meadow';
      name = upland ? pick(['Клык','Седой уступ']) : pick(['Клеверное','Три стога']);
      task = upland ? 'Провести носилки через седловину мимо логова громилы.' : 'Пройти мимо амбаров. Разорённый хутор пошлёт гонца к переправе.';
    } else if (col === 2) {
      biome = upland ? 'dark_forest' : 'bog';
      name = upland ? 'Лесной мост' : 'Камышовый брод';
      task = upland ? 'Перейти реку по тракту у разбойничьего лагеря.' : 'Провести носилки через отмеченный брод среди топей.';
    } else {
      biome = upland ? 'dark_forest' : 'meadow';
      name = upland ? pick(['Волчий бор','Чёрный лес']) : pick(['Жернова','Медовый луг']);
      task = upland ? 'Выйти из леса через заимку, пока отряд не растерял носильщиков.' : 'Пройти через земли мельников. Они уже слышали о судьбе соседей.';
    }
    nodes[id] = {id, col, biome, name, task, top, bottom, a, b,
      cx:(a+b)/2, cy:(top+bottom)/2, next:[], mapSeed:1+Math.floor(stream(seed,'map/'+id)()*2147483646)};
  }));
  for (const n of nodes) {
    for (const id of layers[n.col+1] || []) {
      const m = nodes[id];
      if (Math.min(n.bottom,m.bottom)-Math.max(n.top,m.top) >= 38) n.next.push(id);
    }
  }
  return {seed, story, nodes, river, high, x, y};
}

function outcome(world, history) {
  const raids = history.filter(step => step.raid).length;
  const current = world.nodes[history.at(-1).id];
  const alarm = Math.min(100, raids * 35);
  const ending = current.id === 7 ? (raids ? world.story.loud : world.story.quiet) : '';
  return {current, raids, alarm, ending};
}

function encounter(world, history, node) {
  const last = history.at(-1);
  const from = world.nodes[last.id].name;
  const bell = world.story === stories[0];
  switch (node.col) {
    case 1:
      return node.biome === 'meadow'
        ? (bell ? 'На крышах сушат перины. Из затопленных домов успели спасти только зерно.' : 'Здесь меняют муку на щепотку королевской закваски.')
        : (bell ? 'На камне высоко над дорогой вырезана отметка прошлого разлива.' : 'У входа в штольню стынет пустой шахтёрский котёл.');
    case 2:
      if (node.biome === 'bog') return last.raid
        ? '«' + from + ' разорили!» — кричит гонец. Паром отходит пустым. В топи остались лишь вешки.'
        : 'Плотник из селения «' + from + '» отметил кольями твёрдое дно. По ним можно перенести короля.';
      return last.raid
        ? 'На мосту узнали знамя грабителей. Дозорный ушёл предупредить разбойников.'
        : 'Мостник показывает, какая половица скрипит. Если обойти её, лагерь не услышит носилок.';
    case 3:
      return last.raid
        ? 'С переправы раньше вас пришла лодка с ранеными. На окнах закрывают ставни.'
        : (bell ? 'Дети с переправы принесли верёвку. Теперь будет чем раскачать колокол.' : 'С переправы принесли сухой хворост. Первая печь уже дымится.');
    default:
      return history.some(s => s.raid)
        ? 'В толпе у ворот вы узнаёте семьи из селения «' + world.nodes[history.find(s => s.raid).id].name + '».'
        : 'По обе стороны дороги стоят те, кого двор пощадил в пути.';
  }
}
