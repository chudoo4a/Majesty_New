# King reference sheet — заметки

- Референс: `art/references/king/01_reference.jpeg` (исходник — `Примеры_Артов/image (1).jpeg`, 3×2 кадров, 2496×1664).
- Попытка AI-генерации через `sprite-artist` (`generate_image`, Seedream 5.5 и Muse Image 2.0) не удалась: все image-модели провайдера `opencode` требуют баланс OpenCode API, а он пуст.
- Fallback: процедурная нарезка `tools/art/extract_king_reference_sheet.py` (Pillow):
  - 6 панелей 832×832 → 256×256 RGBA, масштаб/кадрирование сохранены;
  - фон sage-green удалён flood-fill + мягкая тень (desaturated green-grey) убрана по цветовому признаку;
  - собран лист 3×2 (768×512), метаданные и подписанное превью.
- Кадры: `cushion_calm`, `cushion_cheer`, `cushion_smug`, `stretcher_angry`, `stretcher_smug`, `stretcher_happy`.
- В игру пока не подключено: текущий игровой лист короля — `assets/sprites/king/king/king_sheet.png` (4×4, 64 px, процедурный).
