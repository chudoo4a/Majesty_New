# Ростер монстров (план дизайна)

Рабочий дизайн-документ для будущего производства монстров. Основан на принятом фрейме: 6 биомов × 10 градиентов опасности × 3 монстра = 180 существ. Текущих 6 врагов не дублируем (RAT, ARCHER, BRUTE, WILD_BOAR, FOREST_SPIDER, ROAD_RAIDER) — они уже являются якорями/особыми случаями.

## Якоря опасности (существующие)

| Враг | Tier | Роль |
|---|---:|---|
| RAT | 2 | слабый рой/филлер |
| FOREST_SPIDER | 3 | быстрый яд/засада |
| WILD_BOAR | 4 | нейтральный таран (провоцируемый) |
| ARCHER | 4 | дальний контроль |
| ROAD_RAIDER | 5 | мобильный дальний рейдер |
| BRUTE | 7 | тяжёлый ближний танк |

## Шкала прогрессии (целевой геймплей)

| Tier | Окно | Назначение |
|---:|---|---|
| 1-3 | 0-10 мин | первые угрозы, обучение, редкий риск смерти |
| 4-5 | 10-25 мин | обычные патрули/логова, нужна группа/роль |
| 6-7 | 25-45 мин | опасные логова, подготовка, потери вероятны |
| 8 | 45+ мин | элиты/мини-боссы, требуется сильный отряд |
| 9-10 | поздний прогон / давление 8+ | боссы/апексы/якорные угрозы |

## Целевые статы по tier (ориентир для баланса)

| Tier | HP | DMG | SPD | Armor | XP | Gold drop (ориент.) |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 10 | 2 | 60 | 0 | 6 | 1 |
| 2 | 14 | 3 | 58 | 0 | 8 | 2 |
| 3 | 20 | 4 | 58 | 0 | 12 | 3 |
| 4 | 28 | 6 | 56 | 1 | 16 | 5 |
| 5 | 38 | 8 | 54 | 1 | 22 | 7 |
| 6 | 52 | 11 | 52 | 2 | 30 | 10 |
| 7 | 72 | 14 | 50 | 2 | 42 | 14 |
| 8 | 95 | 18 | 48 | 3 | 58 | 20 |
| 9 | 130 | 24 | 46 | 4 | 80 | 30 |
| 10 | 180 | 32 | 46 | 5 | 120 | 45 |

Примечание: финальные числа подбирать плейтестами после P0/P1 AI-фиксов; дальние/ядовитые/призывательные юниты могут иметь ниже HP/DPS, но сильнее по контролю.

## Биом: Луга (`meadow`)

Характер: открытые поля, фермы, мягкие холмы, дневной свет.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Полевой сарычок | налётчик/разведчик | пикирует на одиночку, быстро отступает | маленькая хищная птица с колючим хохолком, бурые перья, жёлтые глаза | гнёзда у кромки поля | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 1/10. Monster: Полевой сарычок. Role: налётчик/разведчик. Visual: маленькая хищная птица с колючим хохолком, бурые перья, жёлтые глаза. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Травяной шипень | засадный мелкий хищник | выпрыгивает из травы, короткий укус, прячется обратно | ящероподобный зверёк цвета сухой травы, шипы на спине | заросли/одиночный | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 1/10. Monster: Травяной шипень. Role: засадный мелкий хищник. Visual: ящероподобный зверёк цвета сухой травы, шипы на спине. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Луговой слизень | медленный дебаффер | оставляет слизь, замедляет, слабый урон | большой слизень с янтарной слизью и травой на панцире | влажные низины | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 1/10. Monster: Луговой слизень. Role: медленный дебаффер. Visual: большой слизень с янтарной слизью и травой на панцире. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Кролень-бешенец | стаейный вредитель | быстро окружает, кусает роем, паникует при потере стаи | кролик с кривыми зубами, всклоченная шерсть, красные глаза | кроличьи норы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 2/10. Monster: Кролень-бешенец. Role: стаейный вредитель. Visual: кролик с кривыми зубами, всклоченная шерсть, красные глаза. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Овод-кровосос | воздушный раздражитель | жужжит, отвлекает, наносит мелкий урон и мешает сбору | крупный комар/овод с прозрачными крыльями и хоботком | рои у воды | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 2/10. Monster: Овод-кровосос. Role: воздушный раздражитель. Visual: крупный комар/овод с прозрачными крыльями и хоботком. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Пугало-блуждун | обманная угроза | стоит неподвижно, пугает рывком, слаб в бою | ожившее пугало из мешковины и соломы, перекошенная тыквенная голова | поля/одиночный | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 2/10. Monster: Пугало-блуждун. Role: обманная угроза. Visual: ожившее пугало из мешковины и соломы, перекошенная тыквенная голова. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Полевой кабанчик | таран/юнит давления | короткий разгон, опрокидывает, отступает к стаду | молодой кабан с грязной щетиной и маленькими клыками | стадо у кустов | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 3/10. Monster: Полевой кабанчик. Role: таран/юнит давления. Visual: молодой кабан с грязной щетиной и маленькими клыками. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Сторожевой пёс-одичалый | охранник троп | лает (приманивает), кусает, держится возле фермы/тропы | тощий одичалый пёс в рваном ошейнике, грязная шерсть | фермы/обочины | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 3/10. Monster: Сторожевой пёс-одичалый. Role: охранник троп. Visual: тощий одичалый пёс в рваном ошейнике, грязная шерсть. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Пчелиный рой | зональный урон | облако урона, преследует недолго, уязвим к огню/дыму | рой пчёл вокруг дупла-улья, золотистые искры | дикие ульи | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 3/10. Monster: Пчелиный рой. Role: зональный урон. Visual: рой пчёл вокруг дупла-улья, золотистые искры. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Луговая гарпия-падальщица | воздушный похититель | хватает мелкую добычу/мешает, атаки сверху | птица с женским лицом и грязными перьями, костяные украшения | гнёзда на деревьях | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 4/10. Monster: Луговая гарпия-падальщица. Role: воздушный похититель. Visual: птица с женским лицом и грязными перьями, костяные украшения. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Соломенный голем | медленный танк | много HP, слабый но вязкий урон, боится огня | грубый голем из соломы и верёвок, светящиеся угли внутри | поля/фермы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 4/10. Monster: Соломенный голем. Role: медленный танк. Visual: грубый голем из соломы и верёвок, светящиеся угли внутри. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Косарь-разбойничек | пеший застрельщик | держит дистанцию серпом/косой, режет при сближении | худой бандит в соломенной шляпе с кривой косой | засады на тропах | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 4/10. Monster: Косарь-разбойничек. Role: пеший застрельщик. Visual: худой бандит в соломенной шляпе с кривой косой. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Громовой жук-бык | бронелобый боец | лобовой таран, высокий бронепанцирь спереди | крупный жук с рогом, металлический блеск хитина | сухие холмы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 5/10. Monster: Громовой жук-бык. Role: бронелобый боец. Visual: крупный жук с рогом, металлический блеск хитина. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Луговой оборотень-щен | берсерк-новичок | рывками нападает, при низком HP становится агрессивнее | полуволк-получеловек в лохмотьях, рыжая шерсть | логово в норе | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 5/10. Monster: Луговой оборотень-щен. Role: берсерк-новичок. Visual: полуволк-получеловек в лохмотьях, рыжая шерсть. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Ветряная ведьма | контроль/дебафф | сбивает порывом ветра, ослабляет точность | худая ведьма в тряпье с посохом из сухостоя | старая мельница | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 5/10. Monster: Ветряная ведьма. Role: контроль/дебафф. Visual: худая ведьма в тряпье с посохом из сухостоя. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Полевой циклоп-пастух | мини-босс/брут | тяжёлый удар дубиной, топает и оглушает | одноглазый великан-пастух в шкурах, дубина | каменный загон | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 6/10. Monster: Полевой циклоп-пастух. Role: мини-босс/брут. Visual: одноглазый великан-пастух в шкурах, дубина. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Саранчовый жрец | призыватель роя | вызывает саранчу, держится позади | фигуристый культист в плаще из крыльев, посох | культовая яма | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 6/10. Monster: Саранчовый жрец. Role: призыватель роя. Visual: фигуристый культист в плаще из крыльев, посох. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Заросший тролль | регенерирующий танк | медленный, бьёт тяжело, медленно восстанавливается вне огня | моховой тролль с корнями вместо волос | овраг | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 6/10. Monster: Заросший тролль. Role: регенерирующий танк. Visual: моховой тролль с корнями вместо волос. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Боевой вепрь-вожак | элитный таран | мощный разгон, ломает строй, зовёт мелких кабанов | огромный кабан со шрамами и сломанным клыком | кабанье лежбище | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 7/10. Monster: Боевой вепрь-вожак. Role: элитный таран. Visual: огромный кабан со шрамами и сломанным клыком. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Луговой химера-змей | ядовитый дуэлянт | укус с ядом, быстрые выпады, держит дистанцию | змея с петушиной гривой и шипастым хвостом | тёплые норы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 7/10. Monster: Луговой химера-змей. Role: ядовитый дуэлянт. Visual: змея с петушиной гривой и шипастым хвостом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Падший рыцарь-труп | тяжёлый пехотинец | щит+меч, высокий армор, медленный разворот | заржавевший рыцарь-нежить в поле, травы в щелях брони | старое поле боя | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 7/10. Monster: Падший рыцарь-труп. Role: тяжёлый пехотинец. Visual: заржавевший рыцарь-нежить в поле, травы в щелях брони. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Голиаф-улитка | осадный танк | очень много HP, кислотная дорожка, давит | гигантская улитка с каменным панцирем и кислотой | ракушечная впадина | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 8/10. Monster: Голиаф-улитка. Role: осадный танк. Visual: гигантская улитка с каменным панцирем и кислотой. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Когтевик-матка | элитный летающий хищник | пикирует, рвёт когтями, призывает сарычков | большая хищная птица с костяным гребнем | скальное гнездо у луга | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 8/10. Monster: Когтевик-матка. Role: элитный летающий хищник. Visual: большая хищная птица с костяным гребнем. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Громовая кобылица | скакун-дуэлянт | быстрые удары копытами, круговой рывок | полупризрачная лошадь с грозовыми искрами в гриве | громовой холм | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 8/10. Monster: Громовая кобылица. Role: скакун-дуэлянт. Visual: полупризрачная лошадь с грозовыми искрами в гриве. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Старый энт-пастырь | босс-контроллер | корни из земли, призыв шипней, медленный но опасный | огромный древень с лицом, мох, гнёзда на ветвях | древо-сердце | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 9/10. Monster: Старый энт-пастырь. Role: босс-контроллер. Visual: огромный древень с лицом, мох, гнёзда на ветвях. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Луговой великан-жнец | босс-дамагер | широкие атаки косой, сносит группу | великан в рваной накидке с огромной косой | жнивьё/руины амбара | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 9/10. Monster: Луговой великан-жнец. Role: босс-дамагер. Visual: великан в рваной накидке с огромной косой. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Королева роев | босс-призыватель | постоянно спавнит роевых, уязвима в паузы | получеловек-пчела с короной из янтаря | гигантский улей | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 9/10. Monster: Королева роев. Role: босс-призыватель. Visual: получеловек-пчела с короной из янтаря. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Златорогий титан-бык | апекс-бродяга | сокрушительные рывки,震 топот, ярость на низком HP | гигантский бык с золотыми рогами и рунами | священная роща (редкий) | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 10/10. Monster: Златорогий титан-бык. Role: апекс-бродяга. Visual: гигантский бык с золотыми рогами и рунами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Буря над жнивьём | апекс-элементаль | вихрь, метает обломки, меняет позицию | живой торнадо с соломой и молниями внутри | открытое поле (ивент) | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 10/10. Monster: Буря над жнивьём. Role: апекс-элементаль. Visual: живой торнадо с соломой и молниями внутри. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Древний курганный страж | апекс-нежить | призывает павших, тяжёлые удары, аура страха | каменный богатырь-нежить с зелёным огнём в глазах | курган (якорь) | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Луга. Threat tier 10/10. Monster: Древний курганный страж. Role: апекс-нежить. Visual: каменный богатырь-нежить с зелёным огнём в глазах. Single creature, centered, full body, game-ready, no text, no watermark. |

## Биом: Тёмный лес (`dark_forest`)

Характер: гнилая хвоя, корни, грибы, туман, сумрак.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Грибной шмыг | мелкий ядозник | плюётся спорами, убегает | маленький грибной гуманоид с пятнистой шляпкой | грибницы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 1/10. Monster: Грибной шмыг. Role: мелкий ядозник. Visual: маленький грибной гуманоид с пятнистой шляпкой. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Корнеплут | засадник | цепляет корнем из земли, слабый урон | оживший корень с одним глазом | корни деревьев | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 1/10. Monster: Корнеплут. Role: засадник. Visual: оживший корень с одним глазом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Ночной мотылёк | раздражитель | ослепляющая пыльца, низкий урон | большой мотылёк с узорами-черепами | светящиеся поляны | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 1/10. Monster: Ночной мотылёк. Role: раздражитель. Visual: большой мотылёк с узорами-черепами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Волчонок-тенелап | стаейный преследователь | быстрые укусы, окружает | тёмный волчонок с длинными тенями от лап | волчье логово | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 2/10. Monster: Волчонок-тенелап. Role: стаейный преследователь. Visual: тёмный волчонок с длинными тенями от лап. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Лесной паучок-норник | засадник/замедление | короткая паутина, укус | малый паук мшистого цвета | норы у корней | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 2/10. Monster: Лесной паучок-норник. Role: засадник/замедление. Visual: малый паук мшистого цвета. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Шёпотная тень | психический вредитель | снижает мораль рядом, почти не дерётся | полупрозрачная тень с белыми глазами | старые пни | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 2/10. Monster: Шёпотная тень. Role: психический вредитель. Visual: полупрозрачная тень с белыми глазами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Гоблин-отступник | пеший стрелок | стреляет из лука, убегает при сближении | грязный гоблин-дезертир с рваным луком | стоянка отступников | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 3/10. Monster: Гоблин-отступник. Role: пеший стрелок. Visual: грязный гоблин-дезертир с рваным луком. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Гнилостный грибень | ядовитая мина | взрывается спорами при смерти/сближении | пузатый гриб с трещинами и газом | грибные поля | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 3/10. Monster: Гнилостный грибень. Role: ядовитая мина. Visual: пузатый гриб с трещинами и газом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Лесной вор-слизень | клейкий контроль | замедляет слизью, ворует темп боя | чёрно-зелёный слизень с костями внутри | сырые ложбины | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 3/10. Monster: Лесной вор-слизень. Role: клейкий контроль. Visual: чёрно-зелёный слизень с костями внутри. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Паук-ткач | контроллер | ставит паутину, ловит одиночек | паук с узорчатым брюшком и длинными лапами | паутинные деревья | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 4/10. Monster: Паук-ткач. Role: контроллер. Visual: паук с узорчатым брюшком и длинными лапами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Бешеный барсук | агрессивный танк-мини | вгрызается, высокий урон для тира, стойкий | растрёпанный барсук с пеной у пасти | барсучьи норы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 4/10. Monster: Бешеный барсук. Role: агрессивный танк-мини. Visual: растрёпанный барсук с пеной у пасти. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Теневой лучник | дальний дамагер | стреляет из темноты, меняет позицию | эльфоподобный скелет/теневой лучник в плаще | засады | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 4/10. Monster: Теневой лучник. Role: дальний дамагер. Visual: эльфоподобный скелет/теневой лучник в плаще. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Лесной волколак | охотник | рывок из невидимости/кустов, кровотечение | волк-перевертыш с рваными бинтами | логово волколака | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 5/10. Monster: Лесной волколак. Role: охотник. Visual: волк-перевертыш с рваными бинтами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Мшистый троллик | живучий боец | бьёт дубиной, реген вне огня слабая | малый тролль, покрытый мхом и грибами | овраг | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 5/10. Monster: Мшистый троллик. Role: живучий боец. Visual: малый тролль, покрытый мхом и грибами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Ведьмин фамильяр-кот | маг-огонь/страх | огненная царапина, пугающий шип | чёрный кот с рогами и угольными глазами | ведьмина хижина | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 5/10. Monster: Ведьмин фамильяр-кот. Role: маг-огонь/страх. Visual: чёрный кот с рогами и угольными глазами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Древесный паук-охотник | элитный засада | прыжок сверху, яд, паутина | большой паук с корой на панцире | кроны | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 6/10. Monster: Древесный паук-охотник. Role: элитный засада. Visual: большой паук с корой на панцире. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Гнилой энтинг | контроллер зоны | корни, замедление, призыв грибков | малое дерево-нежить с грибами | гнилая роща | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 6/10. Monster: Гнилой энтинг. Role: контроллер зоны. Visual: малое дерево-нежить с грибами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Теневой медведь | тяжёлый брутал | оглушающий удар лапой, рычит | медведь с чёрным дымом из шерсти | берлога | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 6/10. Monster: Теневой медведь. Role: тяжёлый брутал. Visual: медведь с чёрным дымом из шерсти. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Паучья матрона | мини-босс | призыв паучков, сильная паутина, яд | огромная паучиха с яйцевым мешком | паучье гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 7/10. Monster: Паучья матрона. Role: мини-босс. Visual: огромная паучиха с яйцевым мешком. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Лесной вурдалак | быстрый убийца | скачки, разрывает, боится огня | длиннорукий упырь с зелёной кожей | кладбище в лесу | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 7/10. Monster: Лесной вурдалак. Role: быстрый убийца. Visual: длиннорукий упырь с зелёной кожей. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Друид-отступник | маг/призыватель | шипы лоз, лечит зверей | человек в коре и оленьем черепе | каменный круг | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 7/10. Monster: Друид-отступник. Role: маг/призыватель. Visual: человек в коре и оленьем черепе. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Старый волчий альфа | лидер стаи | бафает волков, вызывает вой, опасный в стае | огромный седой волк со шрамами и рунами | альфа-логово | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 8/10. Monster: Старый волчий альфа. Role: лидер стаи. Visual: огромный седой волк со шрамами и рунами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Тёмный энт | босс-танк | корни, сокрушение, высокая живучесть | чёрное дерево с красной смолой | древняя чаща | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 8/10. Monster: Тёмный энт. Role: босс-танк. Visual: чёрное дерево с красной смолой. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Болотная ламия (лесная) | контроль/яд | парализующий взгляд, хвост-хлыст | женщина-змея в мху и лишайниках | заросший пруд | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 8/10. Monster: Болотная ламия (лесная). Role: контроль/яд. Visual: женщина-змея в мху и лишайниках. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Леший-страж | босс-локальный | меняет тропы (ловушки), призывает зверей | огромный леший из корней и черепов | сердце леса | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 9/10. Monster: Леший-страж. Role: босс-локальный. Visual: огромный леший из корней и черепов. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Король пауков | босс-засадник | массовая паутина, прыжки, яд | гигантский паук с короной хитина | паучья бездна | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 9/10. Monster: Король пауков. Role: босс-засадник. Visual: гигантский паук с короной хитина. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Ночной охотник-безликий | босс-ассасин | невидимость, казнь ослабленных | тёмный силуэт в плаще, светящиеся глаза | руины в лесу | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 9/10. Monster: Ночной охотник-безликий. Role: босс-ассасин. Visual: тёмный силуэт в плаще, светящиеся глаза. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Древний лесной дракончик | апекс | ядовитое дыхание, полёт, паника | небольшой дракон цвета гнили и мха | ущелье в чаще (редкий) | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 10/10. Monster: Древний лесной дракончик. Role: апекс. Visual: небольшой дракон цвета гнили и мха. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Чёрный олень-дух | апекс-дух | проклятие, призыв теней, быстрые рывки | огромный олень с чёрными рогами и туманом | священная поляна | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 10/10. Monster: Чёрный олень-дух. Role: апекс-дух. Visual: огромный олень с чёрными рогами и туманом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Матерь грибницы | апекс-колония | споры, порождения, контролирует зону | гигантская грибная матка с щупальцами мицелия | грибное сердце | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Тёмный лес. Threat tier 10/10. Monster: Матерь грибницы. Role: апекс-колония. Visual: гигантская грибная матка с щупальцами мицелия. Single creature, centered, full body, game-ready, no text, no watermark. |

## Биом: Топь (`bog`)

Характер: болото, торф, тина, камыши, ядовитые испарения.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Пиявка-туманница | высасывание | цепляется и сосёт HP | толстая пиявка с бледной кожей | топкие лужи | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 1/10. Monster: Пиявка-туманница. Role: высасывание. Visual: толстая пиявка с бледной кожей. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Торфяная жаба | прыгун | прыжок и липкий язык | бородавчатая жаба цвета торфа | кочки | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 1/10. Monster: Торфяная жаба. Role: прыгун. Visual: бородавчатая жаба цвета торфа. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Комар-болотник | роевой раздражитель | мелкий урон, отвлекает | длинноногий комар с мутными крыльями | стоячая вода | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 1/10. Monster: Комар-болотник. Role: роевой раздражитель. Visual: длинноногий комар с мутными крыльями. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Грязевой скользун | засадник | вытягивает из грязи, замедляет | скользкая амфибия с плавниками | грязевые ямы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 2/10. Monster: Грязевой скользун. Role: засадник. Visual: скользкая амфибия с плавниками. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Болотный пёс | охотник стаей | гонит по топи, кусает | мокрый одичалый пёс в тине | тропы по кочкам | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 2/10. Monster: Болотный пёс. Role: охотник стаей. Visual: мокрый одичалый пёс в тине. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Споровой куст | стационарная ловушка | облако спор при приближении | куст с пузырями спор | заросли | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 2/10. Monster: Споровой куст. Role: стационарная ловушка. Visual: куст с пузырями спор. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Утопленник-бродяга | нежить-медляк | хватает и тянет, медленный | раздувшийся утопленник в водорослях | берега топей | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 3/10. Monster: Утопленник-бродяга. Role: нежить-медляк. Visual: раздувшийся утопленник в водорослях. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Болотная змея | ядовитый дуэлянт | быстрый укус, яд | тёмная змея с жёлтыми полосами | камыши | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 3/10. Monster: Болотная змея. Role: ядовитый дуэлянт. Visual: тёмная змея с жёлтыми полосами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Грязекраб | броня/засада | щёлкает клешнями, прячется в грязи | краб покрытый илом | илистые отмели | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 3/10. Monster: Грязекраб. Role: броня/засада. Visual: краб покрытый илом. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Жабоглот | контроль | проглатывает/оглушает рывком языка | огромная жаба с мешком-горлом | топь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 4/10. Monster: Жабоглот. Role: контроль. Visual: огромная жаба с мешком-горлом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Торфяной голем | танк | медленный, вязкий, разваливается на части | глиняно-торфяной голем | торфяники | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 4/10. Monster: Торфяной голем. Role: танк. Visual: глиняно-торфяной голем. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Ведьма кочек | маг яда | лужи кислоты, проклятие | ведьма с фонарём из черепа | хижина на сваях | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 4/10. Monster: Ведьма кочек. Role: маг яда. Visual: ведьма с фонарём из черепа. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Болотный тролль | реген танк | тяжёлые удары, реген в воде/топи | тролль с водорослями и рыбьими костями | троллья яма | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 5/10. Monster: Болотный тролль. Role: реген танк. Visual: тролль с водорослями и рыбьими костями. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Илистый элементаль | контроль местности | создаёт топкие зоны, бьёт волной грязи | живой ком грязи и камыша | глубокая топь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 5/10. Monster: Илистый элементаль. Role: контроль местности. Visual: живой ком грязи и камыша. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Ночной цапле-бестия | прыгун-убийца | быстрый клюв, кровотечение | гигантская цапля с чёрными перьями | гнездо в камышах | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 5/10. Monster: Ночной цапле-бестия. Role: прыгун-убийца. Visual: гигантская цапля с чёрными перьями. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Топляной рыцарь | тяжёлая нежить | меч и якорь, тащит вниз | утонувший рыцарь в ржавчине | затонувшая баржа | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 6/10. Monster: Топляной рыцарь. Role: тяжёлая нежить. Visual: утонувший рыцарь в ржавчине. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Змеелюд-охотник | метатель/яд | копья с ядом, быстрый | ящеролюд с болотными узорами | деревня змеелюдов | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 6/10. Monster: Змеелюд-охотник. Role: метатель/яд. Visual: ящеролюд с болотными узорами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Гниющий древень | зональный контроль | корни из воды, споры | полузатонувшее дерево-нежить | мертвый лес | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 6/10. Monster: Гниющий древень. Role: зональный контроль. Visual: полузатонувшее дерево-нежить. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Гидра-малютка | мини-босс | несколько атак, отрастает реакция (усиление) | двухголовая болотная гидра | гнездо гидры | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 7/10. Monster: Гидра-малютка. Role: мини-босс. Visual: двухголовая болотная гидра. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Чёрный шаман болот | призыватель | призывает утопленников, проклятья | шаман в маске из рыбьих костей | тотем | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 7/10. Monster: Чёрный шаман болот. Role: призыватель. Visual: шаман в маске из рыбьих костей. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Топезавр | брют/рывок | выпрыгивает из воды, ломает строй | крокодилоподобный ящер с шипами | глубокий омут | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 7/10. Monster: Топезавр. Role: брют/рывок. Visual: крокодилоподобный ящер с шипами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Болотная вдова | элитный паук/яд | паутина + сильный яд | огромный чёрный паук с болотным мхом | паутина в камышах | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 8/10. Monster: Болотная вдова. Role: элитный паук/яд. Visual: огромный чёрный паук с болотным мхом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Костяной дракончик болот | летающий яд | ядовитое облако, пикирование | костлявый дракончик с болотной слизью | костяная груда | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 8/10. Monster: Костяной дракончик болот. Role: летающий яд. Visual: костлявый дракончик с болотной слизью. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Утопший великан | босс-танк | волны, захват, огромный HP | гигантский утопленник с цепями | затонувший храм | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 8/10. Monster: Утопший великан. Role: босс-танк. Visual: гигантский утопленник с цепями. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Хозяйка топи | босс-маг | туман, иллюзии, призыв тварей | призрачная женщина из тумана и воды | сердце топи | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 9/10. Monster: Хозяйка топи. Role: босс-маг. Visual: призрачная женщина из тумана и воды. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Трёхглавый жабоглав | босс-берсерк | три типа атак (язык/прыжок/токсин) | огромная жаба с тремя головами | царская кочка | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 9/10. Monster: Трёхглавый жабоглав. Role: босс-берсерк. Visual: огромная жаба с тремя головами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Чумной колосс | босс-яд | аура болезни, выбросы гнили | огромный голем из гниющих туш и торфа | гнилой остров | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 9/10. Monster: Чумной колосс. Role: босс-яд. Visual: огромный голем из гниющих туш и торфа. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Древний болотный дракон | апекс | кислотное дыхание, полёт, паника | огромный дракон с водорослями и рогами | затопленное логово | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 10/10. Monster: Древний болотный дракон. Role: апекс. Visual: огромный дракон с водорослями и рогами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Кракен топей | апекс-засада | щупальца из воды, утягивает | щупальцевое чудовище из чёрной воды | бездна | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 10/10. Monster: Кракен топей. Role: апекс-засада. Visual: щупальцевое чудовище из чёрной воды. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Лич-болотник | апекс-некромант | поднимает утопленников, проклятья | скелет-мага в иле с зелёным филактерием | погребённая часовня | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Топь. Threat tier 10/10. Monster: Лич-болотник. Role: апекс-некромант. Visual: скелет-мага в иле с зелёным филактерием. Single creature, centered, full body, game-ready, no text, no watermark. |

## Биом: Каменистый кряж (`rocky_ridge`)

Характер: скалы, осыпи, ветер, сухие кусты, руины.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Камнепадный краб | броня | щипает, прячется в панцирь | малый краб с каменным панцирем | щели | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 1/10. Monster: Камнепадный краб. Role: броня. Visual: малый краб с каменным панцирем. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Горный козлёнок-рогач | таран | разбег и бодок | козлик с большими рогами | тропы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 1/10. Monster: Горный козлёнок-рогач. Role: таран. Visual: козлик с большими рогами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Пыльный скорпион | яд | укус+жало, засада | бледный скорпион под цвет камня | под камнями | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 1/10. Monster: Пыльный скорпион. Role: яд. Visual: бледный скорпион под цвет камня. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Скальный ястреб | воздух | пикирование, кража внимания | ястреб с каменным оперением | карнизы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 2/10. Monster: Скальный ястреб. Role: воздух. Visual: ястреб с каменным оперением. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Осадный гоблин-метатель | дальний | кидает камни | гоблин с пращой и мешком камней | засада | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 2/10. Monster: Осадный гоблин-метатель. Role: дальний. Visual: гоблин с пращой и мешком камней. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Пещерная крыса-камнеед | стаейная | кусает, грызёт | крыса с каменными зубами | норы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 2/10. Monster: Пещерная крыса-камнеед. Role: стаейная. Visual: крыса с каменными зубами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Гарпия кряжа | воздушный контроль | сбивает с позиции, когти | гарпия с серыми крыльями | гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 3/10. Monster: Гарпия кряжа. Role: воздушный контроль. Visual: гарпия с серыми крыльями. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Каменный голем-малый | танк | медленный, крепкий | малый голем из валунов | осыпь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 3/10. Monster: Каменный голем-малый. Role: танк. Visual: малый голем из валунов. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Бандит-арбалетчик | дальний | болты, отступление | бандит в плаще цвета скал | укрытие | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 3/10. Monster: Бандит-арбалетчик. Role: дальний. Visual: бандит в плаще цвета скал. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Рогатый ящер | охотник | рывок, укус | ящер с костяными рогами | тёплые камни | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 4/10. Monster: Рогатый ящер. Role: охотник. Visual: ящер с костяными рогами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Орк-разведчик | пехота | рубящий удар, клич | худой орк с топором | стоянка | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 4/10. Monster: Орк-разведчик. Role: пехота. Visual: худой орк с топором. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Эхо-летучка | роевая | оглушающий писк, мелкий урон | летучие мыши серого цвета | пещера | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 4/10. Monster: Эхо-летучка. Role: роевая. Visual: летучие мыши серого цвета. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Огр-камнелом | брют | удар дубиной, сбивает | огр с каменной дубиной | пещера огра | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 5/10. Monster: Огр-камнелом. Role: брют. Visual: огр с каменной дубиной. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Горная химера-лайт | смешанный урон | прыжок и ядовитый хвост | маленькая химера с козлиной головой | гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 5/10. Monster: Горная химера-лайт. Role: смешанный урон. Visual: маленькая химера с козлиной головой. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Рунный скорпион | элитный яд | сильный яд, броня | скорпион с рунами на панцире | руины | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 5/10. Monster: Рунный скорпион. Role: элитный яд. Visual: скорпион с рунами на панцире. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Василиск-щенок | окаменяющий взгляд (дебафф) | замедляет/«каменеет» кратко | ящер с каменным гребнем | расщелина | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 6/10. Monster: Василиск-щенок. Role: окаменяющий взгляд (дебафф). Visual: ящер с каменным гребнем. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Каменный тролль | танк/реген | тяжёлые удары, слабая реген | тролль с каменной кожей | трещина | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 6/10. Monster: Каменный тролль. Role: танк/реген. Visual: тролль с каменной кожей. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Орочий берсерк | урон | двойной удар, ярость | орк без брони с двумя топорами | лагерь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 6/10. Monster: Орочий берсерк. Role: урон. Visual: орк без брони с двумя топорами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Гарпия-матриарх | мини-босс воздух | призыв гарпий, пикирование | крупная гарпия с костяной короной | высокое гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 7/10. Monster: Гарпия-матриарх. Role: мини-босс воздух. Visual: крупная гарпия с костяной короной. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Скальный циклоп | брют | камнемёт, топот | циклоп с поясом из валунов | плато | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 7/10. Monster: Скальный циклоп. Role: брют. Visual: циклоп с поясом из валунов. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Голем-страж руин | танк | щитовая стена, удар | рунический голем | руины | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 7/10. Monster: Голем-страж руин. Role: танк. Visual: рунический голем. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Мантикора | охотник-элита | шипы хвостом, прыжок | лев с крыльями и скорпионьим хвостом | утёс | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 8/10. Monster: Мантикора. Role: охотник-элита. Visual: лев с крыльями и скорпионьим хвостом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Орочий шаман | маг/баф | молния, баф орков | орк-шаман с тотемом | лагерь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 8/10. Monster: Орочий шаман. Role: маг/баф. Visual: орк-шаман с тотемом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Каменный червь | засада | выпрыгивает из земли, проглатывает | огромный червь с каменными сегментами | тоннель | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 8/10. Monster: Каменный червь. Role: засада. Visual: огромный червь с каменными сегментами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Эттин (двухголовый) | босс-брют | две атаки, широкие удары | двухголовый великан в лохмотьях | пещера | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 9/10. Monster: Эттин (двухголовый). Role: босс-брют. Visual: двухголовый великан в лохмотьях. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Древний василиск | босс-контроль | окаменение, хвост | большой василиск с сияющими глазами | зал статуй | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 9/10. Monster: Древний василиск. Role: босс-контроль. Visual: большой василиск с сияющими глазами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Повелитель гарпий | босс-воздух | буря, призыв, пикирования | крылатый humanoid с копьём | пик | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 9/10. Monster: Повелитель гарпий. Role: босс-воздух. Visual: крылатый humanoid с копьём. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Горный дракон | апекс | огонь/камни, полёт | дракон цвета базальта | вулканическая пещера | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 10/10. Monster: Горный дракон. Role: апекс. Visual: дракон цвета базальта. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Каменный титан | апекс-танк | землетрясение, валуны | огромный человек из скал | разлом | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 10/10. Monster: Каменный титан. Role: апекс-танк. Visual: огромный человек из скал. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Громовой грифон-король | апекс-скорость | молниеносные атаки, рывки | гигантский грифон с грозовой гривой | вершина | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Каменистый кряж. Threat tier 10/10. Monster: Громовой грифон-король. Role: апекс-скорость. Visual: гигантский грифон с грозовой гривой. Single creature, centered, full body, game-ready, no text, no watermark. |

## Биом: Старая дорога (`old_road`)

Характер: разбитый тракт, обочины, остатки повозок, засады.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Дорожная крыса | мелкий вредитель | кусает, ворует мелочь | грязная крыса с лоскутом | обочина | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 1/10. Monster: Дорожная крыса. Role: мелкий вредитель. Visual: грязная крыса с лоскутом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Бродячая собака | охранник | лай, укус | тощая собака | станция | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 1/10. Monster: Бродячая собака. Role: охранник. Visual: тощая собака. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Карманник-бегун | человек-моб | бросает камень, убегает | мелкий вор в капюшоне | засада | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 1/10. Monster: Карманник-бегун. Role: человек-моб. Visual: мелкий вор в капюшоне. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Разбойник-пращник | дальний | камни из пращи | бандит с пращой | кусты у дороги | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 2/10. Monster: Разбойник-пращник. Role: дальний. Visual: бандит с пращой. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Одичалый мул | нейтрал/опасный | лягается, паникует | грязный мул с поклажей | бродячий | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 2/10. Monster: Одичалый мул. Role: нейтрал/опасный. Visual: грязный мул с поклажей. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Дорожный паук | засада | укус, паутина слабая | паук под камнями | обочина | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 2/10. Monster: Дорожный паук. Role: засада. Visual: паук под камнями. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Разбойник-лучник | дальний | стреляет, держит дистанцию | лучник в кожаном жилете | лагерь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 3/10. Monster: Разбойник-лучник. Role: дальний. Visual: лучник в кожаном жилете. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Браконьер с капканами | контроль | ставит капкан, нож | охотник с капканами | засада | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 3/10. Monster: Браконьер с капканами. Role: контроль. Visual: охотник с капканами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Гончая следопыта | быстрый преследователь | догоняет, кусает | тренированная гончая | отряд | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 3/10. Monster: Гончая следопыта. Role: быстрый преследователь. Visual: тренированная гончая. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Наёмник-мечник | пехота | щит/меч, дисциплина | наёмник с потрёпанным щитом | патруль | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 4/10. Monster: Наёмник-мечник. Role: пехота. Visual: наёмник с потрёпанным щитом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Повозочный голем | танк-объект | таранит, медленный | ожившая сломанная повозка | заброшенная повозка | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 4/10. Monster: Повозочный голем. Role: танк-объект. Visual: ожившая сломанная повозка. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Ворон-падальщик | воздух | клюёт ослабленных | большой ворон | столбы | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 4/10. Monster: Ворон-падальщик. Role: воздух. Visual: большой ворон. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Капитан разбойников | лидер | бафает бандитов, свист | бандит с перьями и саблей | лагерь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 5/10. Monster: Капитан разбойников. Role: лидер. Visual: бандит с перьями и саблей. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Рыцарь-дезертир | тяжёлый боец | броня, тяжёлый удар | рыцарь в грязном плаще | сторожка | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 5/10. Monster: Рыцарь-дезертир. Role: тяжёлый боец. Visual: рыцарь в грязном плаще. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Бешеный пёс войны | элитная собака | рывок, кровотечение | мастиф в шипастом ошейнике | конура | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 5/10. Monster: Бешеный пёс войны. Role: элитная собака. Visual: мастиф в шипастом ошейнике. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Арбалетчик наёмников | дальний элитный | пробивает броню | арбалетчик в кольчуге | засада | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 6/10. Monster: Арбалетчик наёмников. Role: дальний элитный. Visual: арбалетчик в кольчуге. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Дорожный тролль | танк | берёт плату/бьёт дубиной | толстый тролль под мостом | мост | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 6/10. Monster: Дорожный тролль. Role: танк. Visual: толстый тролль под мостом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Призрачный путник | нежить | морозящий удар, страх | призрак путешественника | перекрёсток | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 6/10. Monster: Призрачный путник. Role: нежить. Visual: призрак путешественника. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Чёрный рыцарь-разбойник | мини-босс | тяжёлые комбо, контратака | рыцарь в чёрной броне | блокпост | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 7/10. Monster: Чёрный рыцарь-разбойник. Role: мини-босс. Visual: рыцарь в чёрной броне. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Шаман дороги | маг | дым, огонь, тотем | шаман с дорожными амулетами | повозка-штаб | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 7/10. Monster: Шаман дороги. Role: маг. Visual: шаман с дорожными амулетами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Боевой кабан наёмников | таран | разгон, используется как оружие | кабан в упряжи с шипами | загон | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 7/10. Monster: Боевой кабан наёмников. Role: таран. Visual: кабан в упряжи с шипами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Капитан стражи-некромант | призыватель | поднимает павших стражников | офицер-нежить с посохом | форт | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 8/10. Monster: Капитан стражи-некромант. Role: призыватель. Visual: офицер-нежить с посохом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Катапультный голем | дальний танк | метает камни | грубый голем с коромыслом | осадная точка | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 8/10. Monster: Катапультный голем. Role: дальний танк. Visual: грубый голем с коромыслом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Охотник за головами | ассасин | метки, высокий урон по цели | охотник в маске с арбалетом | лагерь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 8/10. Monster: Охотник за головами. Role: ассасин. Visual: охотник в маске с арбалетом. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Герцог-разбойник | босс-лидер | созывает волну, дуэль | богато одетый главарь на коне/пеший | укреплённый лагерь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 9/10. Monster: Герцог-разбойник. Role: босс-лидер. Visual: богато одетый главарь на коне/пеший. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Призрачная карета | босс-объект | давит, призывает призраков | чёрная карета с призрачными лошадьми | ночная дорога | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 9/10. Monster: Призрачная карета. Role: босс-объект. Visual: чёрная карета с призрачными лошадьми. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Дорожный великан | босс-брют | кидает камни/повозки | великан в цепях | завал | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 9/10. Monster: Дорожный великан. Role: босс-брют. Visual: великан в цепях. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Король дороги (апекс) | апекс-лидер | армия, тактика, бафы | легендарный разбойный король в трофейной броне | крепость на тракте | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 10/10. Monster: Король дороги (апекс). Role: апекс-лидер. Visual: легендарный разбойный король в трофейной броне. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Железный дракон повозок | апекс-конструкт | огонь, таран, броня | дракон из железа и повозок | мастерская | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 10/10. Monster: Железный дракон повозок. Role: апекс-конструкт. Visual: дракон из железа и повозок. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Чёрный всадник | апекс-охотник | неотвратимая погоня, страх | всадник без головы/в чёрных доспехах | перекрёсток ночью | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Старая дорога. Threat tier 10/10. Monster: Чёрный всадник. Role: апекс-охотник. Visual: всадник без головы/в чёрных доспехах. Single creature, centered, full body, game-ready, no text, no watermark. |

## Биом: Скалистый обрыв (`rock_cliff`)

Характер: вертикали, пещеры, гнёзда, обваленные уступы.

### Tier 1

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Скальный сверчок | мелкий | прыжок, звук | каменистый сверчок | щели | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 1/10. Monster: Скальный сверчок. Role: мелкий. Visual: каменистый сверчок. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Каменная ящерица | засада | укус, быстрый рывок | серая ящерица | тёплые камни | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 1/10. Monster: Каменная ящерица. Role: засада. Visual: серая ящерица. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Птенец-клекотун | воздух | пикирует слабо | птенец с острым клювом | гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 1/10. Monster: Птенец-клекотун. Role: воздух. Visual: птенец с острым клювом. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 2

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Горный козёл | таран | сбивает с уступа | козёл с большими рогами | тропа | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 2/10. Monster: Горный козёл. Role: таран. Visual: козёл с большими рогами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Скальная змея | яд | укус, прячется | змея цвета сланца | расщелины | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 2/10. Monster: Скальная змея. Role: яд. Visual: змея цвета сланца. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Ворон-скалолаз | воздух | клюёт, отвлекает | чёрный ворон с белым пятном | карниз | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 2/10. Monster: Ворон-скалолаз. Role: воздух. Visual: чёрный ворон с белым пятном. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 3

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Летучая мышь-кровосос | роевая | высасывает, мешает | красноглазая летучая мышь | пещера | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 3/10. Monster: Летучая мышь-кровосос. Role: роевая. Visual: красноглазая летучая мышь. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Оползневый краб | танк-мини | броня, клешни | краб с валуном на спине | осыпь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 3/10. Monster: Оползневый краб. Role: танк-мини. Visual: краб с валуном на спине. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Гоблин-верхолаз | засада | кидает камни сверху | гоблин с крюком | уступ | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 3/10. Monster: Гоблин-верхолаз. Role: засада. Visual: гоблин с крюком. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 4

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Гарпия-скальница | воздух | когти, сброс | гарпия с пыльными крыльями | гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 4/10. Monster: Гарпия-скальница. Role: воздух. Visual: гарпия с пыльными крыльями. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Пещерный паук | яд/засада | прыжок из трещины | бледный паук | пещера | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 4/10. Monster: Пещерный паук. Role: яд/засада. Visual: бледный паук. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Камнеёж | броня | катается, таран | ёж с каменными иглами | осыпь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 4/10. Monster: Камнеёж. Role: броня. Visual: ёж с каменными иглами. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 5

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Скаловый орёл | воздух-элита | пикирование, захват | огромный орёл | гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 5/10. Monster: Скаловый орёл. Role: воздух-элита. Visual: огромный орёл. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Огр-скалогром | брют | швыряет камни | огр с каменной кирасой | пещера | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 5/10. Monster: Огр-скалогром. Role: брют. Visual: огр с каменной кирасой. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Базальтовый элементаль-малый | танк | удар, броня | малый элементаль из базальта | жила | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 5/10. Monster: Базальтовый элементаль-малый. Role: танк. Visual: малый элементаль из базальта. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 6

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Мантикор-отросток | охотник | шипы, прыжок | малый мантикор | гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 6/10. Monster: Мантикор-отросток. Role: охотник. Visual: малый мантикор. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Тролль-пещерник | реген | давит в узком проходе | бледный пещерный тролль | пещера | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 6/10. Monster: Тролль-пещерник. Role: реген. Visual: бледный пещерный тролль. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Грифон-молодой | скорость | рывок, когти | молодой грифон | насест | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 6/10. Monster: Грифон-молодой. Role: скорость. Visual: молодой грифон. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 7

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Каменный гигант-страж | мини-босс | валуны, блокирует проход | гигант из плитняка | перевал | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 7/10. Monster: Каменный гигант-страж. Role: мини-босс. Visual: гигант из плитняка. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Виверна-скальница | яд/воздух | ядовитый укол, полёт | виверна с каменной чешуёй | пик | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 7/10. Monster: Виверна-скальница. Role: яд/воздух. Visual: виверна с каменной чешуёй. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Шаман ветра | маг | сдувает, молнии | горный шаман с перьями | алтарь | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 7/10. Monster: Шаман ветра. Role: маг. Visual: горный шаман с перьями. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 8

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Королевский грифон | элита воздух | комбо когти/клюв | большой грифон с бронзовым оперением | гнездо | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 8/10. Monster: Королевский грифон. Role: элита воздух. Visual: большой грифон с бронзовым оперением. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Обсидиановый червь | засада/броня | прорыв сквозь камень | червь с обсидиановыми пластинами | тоннель | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 8/10. Monster: Обсидиановый червь. Role: засада/броня. Visual: червь с обсидиановыми пластинами. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Гарпия-буревестница | контроль | ветер, сброс с уступа | гарпия с синими перьями | карниз | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 8/10. Monster: Гарпия-буревестница. Role: контроль. Visual: гарпия с синими перьями. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 9

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Старый циклоп-камнетёс | босс | метает глыбы, топот | циклоп-ремесленник с молотом | мастерская в скале | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 9/10. Monster: Старый циклоп-камнетёс. Role: босс. Visual: циклоп-ремесленник с молотом. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Скальная виверна-матриарх | босс воздух | яд, пикирование, зов | огромная виверна | вершина | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 9/10. Monster: Скальная виверна-матриарх. Role: босс воздух. Visual: огромная виверна. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Элементаль обвала | босс-местность | обрушивает уступы, волна камней | живой оползень с ядром | обвал | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 9/10. Monster: Элементаль обвала. Role: босс-местность. Visual: живой оползень с ядром. Single creature, centered, full body, game-ready, no text, no watermark. |

### Tier 10

| # | Имя | Роль | Боевая модель | Визуальный бриф | Размещение | Промпт |
|---:|---|---|---|---|---|---|
| 1 | Древний скальный дракон | апекс | огненно-каменное дыхание, террор | дракон вросший в скалу | вулканический пик | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 10/10. Monster: Древний скальный дракон. Role: апекс. Visual: дракон вросший в скалу. Single creature, centered, full body, game-ready, no text, no watermark. |
| 2 | Титан вершины | апекс | землетрясение, молнии | огромный титан с рогами из скал | вершина мира | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 10/10. Monster: Титан вершины. Role: апекс. Visual: огромный титан с рогами из скал. Single creature, centered, full body, game-ready, no text, no watermark. |
| 3 | Феникс пепельного утёса | апекс-редкий | огонь, возрождение/ярость (ивент) | огненная птица с лавовыми перьями | кратер (редкий) | stylized 2D fantasy monster concept art, top-down RPG sprite reference, Majesty-inspired, readable silhouette, chunky proportions, thick clean outline, vibrant but gritty fantasy colors, plain neutral background. Biome: Скалистый обрыв. Threat tier 10/10. Monster: Феникс пепельного утёса. Role: апекс-редкий. Visual: огненная птица с лавовыми перьями. Single creature, centered, full body, game-ready, no text, no watermark. |
