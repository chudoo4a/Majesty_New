# Биомные объекты — 9 отдельных спрайтов (64×64 RGBA)

- **Код:** `scripts/biome_objects.gd`, `scripts/map_generator.gd`; каталог — `data/biome_objects/objects.json`.
- **Формат:** PNG с альфа-каналом, **64×64 px**, top-down 3/4, якорь **bottom-center** (низ объекта у нижнего края кадра); генерировать 512–1024 и уменьшать, фон `#b5b5ae` вырезать при постобработке.
- **В кадре:** один объект по центру, целиком, без персонажей, без текста, без встроенной тени-плашки.
- **Ассеты в git:** `assets/sprites/biome_objects/<id>.png` (все 9). Текущие PNG — процедурные заглушки `tools/art/generate_biome_objects.py` (AI-генерация `opencode/seedream-5.5` была недоступна: пустой баланс OpenCode API); промпты ниже — для перерисовки через доступную image-модель.

## Шаблон промпта

Собрать: `[МАСТЕР-БЛОК СТИЛЯ из style.md] + [ОПИСАНИЕ ОБЪЕКТА] + [ТЕХ. ТРЕБОВАНИЯ] + [НЕГАТИВ из style.md]`.

Мастер-блок (RU):

```text
2D-иллюстрация для мобильной фэнтези-стратегии «Король Гоблинов» в милом мультяшном чиби-стиле, рисованная цифровая живопись. Чистый толстый тёмно-коричневый контур (#2f2a1c), мягкая cel-shading, плавные градиенты, лёгкая живописная текстура, приглушённая землистая палитра, плотные читаемые силуэты, аккуратная полированная иллюстрация, хорошо читается в маленьком размере. Ровный нейтрально-серый фон (#b5b5ae), без пейзажа, без сцены, без тени-сцены. Без текста, без надписей, без букв и цифр, без водяных знаков, без логотипов.
```

Тех. блок (добавить в конец):

```text
Один изолированный объект по центру кадра, вид top-down 3/4, весь объект целиком в кадре, нижний край объекта у нижнего края изображения, без персонажей, без других объектов, без сцены и окружения, квадратный кадр 1:1.
```

## Промпты по объектам

| ID | Биом | Описание для промпта |
|---|---|---|
| `forest_thicket` | dark_forest | Плотная лесная заросль: тёмно-зелёные кусты, папоротники, переплетённые ветки, пара маленьких красных грибов; глубокие лесные зелёные и бирюзовые тона, компактный силуэт укрытия. |
| `forest_windfall` | dark_forest | Бурелом в тёмном лесу: поваленный мшистый ствол с обломанными ветками и обнажёнными корнями, тёмная кора, мох, редкие опавшие листья; без стоящего дерева. |
| `meadow_tall_grass` | meadow | Пучок высокой луговой травы: несколько изогнутых травинок, сухие колоски, приглушённые оливковые и соломенно-жёлтые тона, читаемый небольшой силуэт. |
| `meadow_haystack` | meadow | Круглый золотистый стог сухой соломы с перевязкой, деревянные вилы воткнуты сбоку; тёплые жёлто-золотые и соломенно-коричневые тона. |
| `bog_reeds` | bog | Куртина болотного камыша и рогоза на небольшой илистой кочке: оливково-зелёные стебли, коричневые головки рогоза, приглушённые болотные тона. |
| `bog_mire` | bog | Небольшая болотная топь: неровная тёмная лужа с мутной буро-зелёной водой, мшистые края, пузырьки, пара травинок и камышинок; без крупного пейзажа. |
| `rocky_boulder` | rocky_ridge | Крупный округлый серо-бурый валун с трещинами и небольшим мхом сверху, тяжёлый плотный камень, приглушённая каменная палитра. |
| `rocky_scree` | rocky_ridge | Россыпь щебня: кучка угловатых серых камней, голышей и гравия, сухая каменная палитра, без крупного валуна. |
| `old_road_roadside_thicket` | old_road | Придорожные заросли: плотный куст пыльно-зелёных кустарников с ягодами шиповника и сухой травой у основания, приглушённые зелёные и охристые тона. |

## Изображения в проекте

- `forest_thicket`: [assets/sprites/biome_objects/forest_thicket.png](../../../assets/sprites/biome_objects/forest_thicket.png)
- `forest_windfall`: [assets/sprites/biome_objects/forest_windfall.png](../../../assets/sprites/biome_objects/forest_windfall.png)
- `meadow_tall_grass`: [assets/sprites/biome_objects/meadow_tall_grass.png](../../../assets/sprites/biome_objects/meadow_tall_grass.png)
- `meadow_haystack`: [assets/sprites/biome_objects/meadow_haystack.png](../../../assets/sprites/biome_objects/meadow_haystack.png)
- `bog_reeds`: [assets/sprites/biome_objects/bog_reeds.png](../../../assets/sprites/biome_objects/bog_reeds.png)
- `bog_mire`: [assets/sprites/biome_objects/bog_mire.png](../../../assets/sprites/biome_objects/bog_mire.png)
- `rocky_boulder`: [assets/sprites/biome_objects/rocky_boulder.png](../../../assets/sprites/biome_objects/rocky_boulder.png)
- `rocky_scree`: [assets/sprites/biome_objects/rocky_scree.png](../../../assets/sprites/biome_objects/rocky_scree.png)
- `old_road_roadside_thicket`: [assets/sprites/biome_objects/old_road_roadside_thicket.png](../../../assets/sprites/biome_objects/old_road_roadside_thicket.png)
