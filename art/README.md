# Исходники арта (`art/`)

Здесь лежит всё, что **не загружается игрой напрямую**.

```
art/
├── README.md
├── references/        # входящие референсы (сырьё, не редактируем)
│   ├── <id>/
│   └── README.md
├── generated/         # сырые AI-генерации и промежуточные нарезки
│   ├── <id>/
│   └── README.md
└── concepts/          # промпты и концепт-арт (PROMPTS.md, prompts*.txt)
```

Поток:
1. Референсы пользователя → `art/references/<id>/` (оригиналы, латиница, без пробелов).
2. Промпты/генерация → `art/generated/<id>/` (сырые картинки, варианты, нарезка).
3. Финальный принятый лист → `assets/sprites/<category>/<id>/`
   (`<id>_sheet.png`, `<id>_sheet.json`, `<id>_preview.png`) + `manifest.json`.

Правила именования и сетки — в `assets/sprites/README.md`.
Пример готовой нарезки референса: `art/generated/king/` (лист, кадры, превью, заметки).
