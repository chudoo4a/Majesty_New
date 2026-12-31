# Биомы — 12 бесшовных текстур (5 биомов + скалы, v1/v2)

> **Ассеты в git:** [meadow v1](../../../assets/textures/biomes/meadow_v1.png) … все12 в `assets/textures/biomes/`

- **Код:** `scripts/map_generator.gd`; 12 файлов `assets/textures/biomes/<биом>_v1.png` и `_v2.png`.

- **Формат:** 1:1, 256×256 PNG без альфа-канала; генерировать 512–1024 и уменьшать; узор бесшовно повторяется по всем четырём краям.

- **Проверка:** склеить копию 2×2 и проверить отсутствие швов; без крупных уникальных объектов и построек.

## Заметки
- В игре тайлы v1/v2 чередуются по блокам 256×256 и смешиваются альфа-маской на границах поверхностей, включая стыки скал с землёй.


## Шаблон промпта (RU)

```text
Бесшовная тайловая текстура земли для 2D-фэнтези-стратегии «Король Гоблинов», вид строго сверху, ортогональная проекция, плоский ровный свет, без виньетки, без резких теней, без рамки и без бордюра. [ОПИСАНИЕ БИОМА]. Мелкие детали распределены равномерно по всей площади, без крупных уникальных объектов, без персонажей, без построек. Узор бесшовно повторяется по всем четырём краям. Рисованная мультяшная цифровая живопись: чистый тёмно-коричневый контур на мелких деталях, мягкая cel-shading, приглушённые землистые цвета, лёгкая живописная текстура. Без текста, без надписей, без водяных знаков, без логотипов.
```

## Описания v1/v2

```text
| ID | v1 | v2 |
|---|---|---|
| `meadow` | Солнечная оливково-зелёная трава, пятна клевера, мелкие белые и жёлтые цветы, камешки, редкие проплешины земли | Чуть более тёмная и холодная зелень, больше клевера и мелких камней, меньше цветов |
| `dark_forest` | Тёмный лесной пол: тёмный мох, хвоя, переплетённые корни, бледные грибы, опавшие листья, пятна тени, глубокие приглушённые зелёные и коричневые тона | Больше корней и грибов, холоднее тень, листья редкие |
| `bog` | Тёмная оливково-бурая болотная грязь, неглубокие зелёные лужи, мох, камыш, пузырьки, мокрые блики | Больше луж и ряби, вода темнее и холоднее, меньше камыша |
| `rocky_ridge` | Потрескавшиеся серые каменные плиты, гравий, тёплая охра между камнями, бледный лишайник, редкие сухие травинки | Тёплые плиты, больше гравия и лишайника, меньше трещин |
| `old_road` | Потрескавшиеся каменные плиты и утоптанная земля, грязные колеи, мох в трещинах, мелкие камни, приглушённые коричневые и серо-бежевые тона | Больше трещин и мха, другая раскладка плит, темнее колеи |
| `rock_cliff` | Тёмный скальный грунт и каменные глыбы сверху, трещины, острые грани, мох, без ярких пятен | Похожий тёмный камень, другая раскладка глыб, чуть больше мха |
```

## Изображения в проекте
- **meadow v1**: [assets/textures/biomes/meadow_v1.png](../../../assets/textures/biomes/meadow_v1.png)
- **meadow v2**: [assets/textures/biomes/meadow_v2.png](../../../assets/textures/biomes/meadow_v2.png)
- **dark_forest v1**: [assets/textures/biomes/dark_forest_v1.png](../../../assets/textures/biomes/dark_forest_v1.png)
- **dark_forest v2**: [assets/textures/biomes/dark_forest_v2.png](../../../assets/textures/biomes/dark_forest_v2.png)
- **bog v1**: [assets/textures/biomes/bog_v1.png](../../../assets/textures/biomes/bog_v1.png)
- **bog v2**: [assets/textures/biomes/bog_v2.png](../../../assets/textures/biomes/bog_v2.png)
- **rocky_ridge v1**: [assets/textures/biomes/rocky_ridge_v1.png](../../../assets/textures/biomes/rocky_ridge_v1.png)
- **rocky_ridge v2**: [assets/textures/biomes/rocky_ridge_v2.png](../../../assets/textures/biomes/rocky_ridge_v2.png)
- **old_road v1**: [assets/textures/biomes/old_road_v1.png](../../../assets/textures/biomes/old_road_v1.png)
- **old_road v2**: [assets/textures/biomes/old_road_v2.png](../../../assets/textures/biomes/old_road_v2.png)
- **rock_cliff v1**: [assets/textures/biomes/rock_cliff_v1.png](../../../assets/textures/biomes/rock_cliff_v1.png)
- **rock_cliff v2**: [assets/textures/biomes/rock_cliff_v2.png](../../../assets/textures/biomes/rock_cliff_v2.png)

![meadow v1](../../../assets/textures/biomes/meadow_v1.png)
![meadow v2](../../../assets/textures/biomes/meadow_v2.png)
![dark_forest v1](../../../assets/textures/biomes/dark_forest_v1.png)
![dark_forest v2](../../../assets/textures/biomes/dark_forest_v2.png)
![bog v1](../../../assets/textures/biomes/bog_v1.png)
![bog v2](../../../assets/textures/biomes/bog_v2.png)
![rocky_ridge v1](../../../assets/textures/biomes/rocky_ridge_v1.png)
![rocky_ridge v2](../../../assets/textures/biomes/rocky_ridge_v2.png)
![old_road v1](../../../assets/textures/biomes/old_road_v1.png)
![old_road v2](../../../assets/textures/biomes/old_road_v2.png)
![rock_cliff v1](../../../assets/textures/biomes/rock_cliff_v1.png)
![rock_cliff v2](../../../assets/textures/biomes/rock_cliff_v2.png)
