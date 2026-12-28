# Гоблины: юниты и классы

[← Гоблины](Goblins.md) · [Предметы](items/Items.md) · [Дерево навыков](TalentTrees.md) · [ИИ](AI.md)

## Стартовый отряд и эволюция

Игрок начинает с **9 пеонов**. Пеон со 2 уровня может эволюционировать в класс по склонности и приросту статов (порог потенциала 70%): Воин, Лучник, Носильщик, Собиратель или Барабанщик. Лимит отряда — **20 гоблинов**, лидеров — **2**. Пеоны и классы покупаются/возрождаются за золото казны; подробности — в [Экономике](Progression-and-Economy.md) и [Дереве навыков](TalentTrees.md).

## Базовые параметры классов (уровень 1, без предметов и талантов)

| Класс | Роль | Базовое HP | Базовый урон | Скорость | Дальность | Спрайт |
|---|---|---:|---:|---:|---:|---|
| Пеон (`PEON`) | универсал/рабочий, бросает камни | 22 | 3 | 54 | 20 (камень) | [goblin_peon](../../../assets/sprites/goblins/goblin_peon/goblin_peon_preview.png) |
| Носильщик (`CARRIER`) | переноска носилок короля | 24 | 3 | 56 | 20 | [goblin_carrier](../../../assets/sprites/goblins/goblin_carrier/goblin_carrier_preview.png) |
| Воин (`WARRIOR`) | ближний бой, защита короля | 30 | 6 | 52 | 24 | [goblin_warrior](../../../assets/sprites/goblins/goblin_warrior/goblin_warrior_preview.png) |
| Собиратель (`GATHERER`) | сбор золота/камней/флагов | 18 | 2 | 62 | 20 | [goblin_gatherer](../../../assets/sprites/goblins/goblin_gatherer/goblin_gatherer_preview.png) |
| Лучник (`ARCHER`) | дальний бой | 20 | 3 | 56 | 150 | [goblin_archer](../../../assets/sprites/goblins/goblin_archer/goblin_archer_preview.png) |
| Барабанщик (`DRUMMER`) | аура поддержки, барабанный зов | 24 | 3 | 54 | 20 | [goblin_drummer](../../../assets/sprites/goblins/goblin_drummer/goblin_drummer_preview.png) |
| Король (`king`) | носилки (100 HP), цель защиты и доставки | 100 | — | — | — | [king](../../../assets/sprites/king/king/king_preview.png) |
| Страж короны (`watchtower`) | всегда следует за королём, стреляет из лука | 80 | 5 | — | 220 | [watchtower](../../../assets/sprites/buildings/watchtower/watchtower.png) — [карточка](buildings/watchtower.md) |

Спрайт-листы гоблинов: `assets/sprites/goblins/<class>/<class>_sheet.png` (4×8, кадр 64×64, масштаб отрисовки 0.55 → ~35 px), AI-анимации: `assets/sprites/goblin_*_ai/frames/`. У носильщика, собирателя и барабанщика базовые спрайты уже есть; новые AI-анимации — отдельная задача.

## Специализации (с 4 уровня)

У классов есть ветки специализаций (Берсерк, Охотник, Старший носильщик, Следопыт и др.) — см. [Дерево навыков](TalentTrees.md) и `scripts/goblin.gd` (`SPEC_BRANCHES`). Лидеры (2 слота) переносятся в кампанию со снаряжением и талантами.

## Снаряжение и зелья

С 28.12.2026 у гоблинов раздельные слоты: **правая рука**, **левая рука**, **броня** для предметов и **2 слота зелий** (+1 с патентом `trade_charter`, стаки до 10). См. [Предметы](items/Items.md).
