# Лицензии компонентов Montex DOOM

| Компонент | Где | Лицензия |
|---|---|---|
| doomgeneric (ozkl/doomgeneric, основан на Chocolate Doom / id Software DOOM) | `EngineSource/doomgeneric/` | GNU GPL v2 — `doomgeneric-GPL-2.0.txt` |
| Слой Montex (Swift, Objective-C++, C) | `MontexDOOM/` | GNU GPL v2 (как производная работа от движка) |
| Freedoom: Phase 1 (`freedoom1.wad`, обложка `cover.png` отрисована из TITLEPIC) | `MontexDOOM/Resources/` | BSD-3-Clause-подобная лицензия Freedoom — `freedoom-COPYING.adoc` |

Распространение freedoom1.wad разрешено лицензией Freedoom при сохранении текста лицензии,
поэтому файл включён в проект без изменений (SHA-1 97bb88094a51457a8dcad98c58be22a2d0fa9a37).

Изменения, внесённые в исходники движка, перечислены в `EngineSource/MONTEX_PATCHES.md`.

Важно: из-за GPL v2 при публикации приложения нужно предоставлять исходный код. GPL несовместима
с условиями App Store, поэтому проект рассчитан на личную установку через Xcode / TestFlight-тесты для себя.
