# Промежуточные материалы (`art/generated/`)

Сырые AI-генерации, варианты, сетки и нарезка до попадания в игру.

- `art/generated/<id>/raw_*.png` — исходные генерации;
- `art/generated/<id>/slice_*/` — промежуточная нарезка/сборка листа;
- `art/generated/<id>/notes.md` — промпт, модель, дата, что выбранно.

В игру (и в git `assets/sprites/`) попадает только принятый финальный вариант:
`assets/sprites/<category>/<id>/<id>_sheet.png|json` и `<id>_preview.png`.
