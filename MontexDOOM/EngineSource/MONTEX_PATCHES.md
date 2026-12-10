# Изменения в doomgeneric (GPL v2, раздел 2a)

Исходник: https://github.com/ozkl/doomgeneric (ветка master, скачан 2026-12-10).
В проект скопированы все файлы из списка `SRC_DOOM` оригинального Makefile, кроме
платформенных бэкендов (`doomgeneric_xlib.c`, `*_sdl*`, `*_allegro*` и т.п.) — их заменяют
`MontexDOOM/Engine/dg_platform.c` и `dg_sound.c`.

Изменённые файлы:

* `i_system.c`
  * `I_Quit()` вызывает `DG_PlatformQuit()` (возврат в iOS-приложение вместо завершения процесса).
  * `I_Error()` вызывает `DG_PlatformFatal(msg)` вместо `exit(-1)` — ошибка показывается в UI.
  * Вызовы `system()` (zenity) удалены: на iOS `system()` недоступна.
* `d_main.c` — `D_Endoom()` больше не вызывает `exit(0)`.
* `i_sound.c` — убран `#include <SDL_mixer.h>` (SDL не используется).
