<p align="center">
  <img src="assets/logo.png" alt="DCS: Чёрная акула" width="160"/>
</p>

<h1 align="center">DCS: Чёрная акула / Ка-50 на Linux</h1>

<p align="center">
  Воспроизводимое окружение Wine 9.21 + DXVK для<br>
  <strong>DCS: Чёрная акула / DCS: Black Shark 1.0.2</strong> (1С, 2010).
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPLv3-blue.svg" alt="Лицензия: GPL v3"/></a>
  <a href="https://www.winehq.org/"><img src="https://img.shields.io/badge/Wine-9.21-8B1A1A?logo=wine" alt="Wine 9.21"/></a>
  <a href="https://github.com/doitsujin/dxvk"><img src="https://img.shields.io/badge/DXVK-2.7.1-1f425f" alt="DXVK 2.7.1"/></a>
  <a href="https://www.linux.org/"><img src="https://img.shields.io/badge/Platform-Linux-FCC624?logo=linux&amp;logoColor=black" alt="Linux"/></a>
</p>

<p align="center">
  <a href="README.md">English</a> · <a href="README.ru.md">Русский</a>
</p>

## Обзор

Это слой совместимости для Linux, а не установщик игры. Он берёт уже
подготовленный каталог DCS: Чёрная акула 1.0.2 и создаёт вокруг него
отдельное окружение Wine: закреплённую сборку Wine, DXVK, библиотеки
Windows, которые игра действительно импортирует, русскую локаль и ярлык.

Сама игра в репозиторий не входит. Нужен каталог, в котором уже лежат
DCS: Чёрная акула 1.0.2 (1С), официальный патч **1.0.2** и рабочая
активация, если она нужна вашей копии. Подготовка каталога — разовый
ручной шаг.

Проект относится только к отдельной игре **DCS: Чёрная акула 1.0.2**.
Модуль Ка-50 для DCS World 1.2.3 имеет другую структуру и здесь не
рассматривается.

## Файлы игры

В репозитории нет данных игры, патчей, файлов активации и No-CD
исполняемых файлов.

Подготовленный каталог выглядит так:

```text
Ka-50/
├── bin/x86/stable/
│   ├── simulator.exe
│   ├── launcher.exe
│   ├── protect.dll        # защита StarForce
│   ├── protect.exe
│   └── protect.x86
├── Bazar/
├── BlackShark/
│   └── data/scripts/options.lua
├── Config/
│   ├── graphics_bs.cfg
│   ├── graphics.cfg
│   └── View/
│       ├── View.lua
│       └── SnapViewsDefault.lua
├── readme1.0.2_ru.txt      # признак официального патча 1.0.2
└── ...
```

Целевая конфигурация — русское издание 1С с патчем 1.0.2. Этот каталог
запущен под закреплённой сборкой Wine: работают лаунчер, главное меню,
миссия QuickStart и 3D-сцена. В `docs/TECHNICAL.md` перечислено, что
проверено, а что ещё нет.

## Что нужно игре

Требования взяты из исполняемых файлов подготовленного каталога, а не из
универсального набора Wine:

| Компонент | Зачем |
|---|---|
| Wine 9.21 (Kron4ek wow64) | запускает 32-битную игру без 32-битных библиотек хоста |
| DXVK 2.7.1 | `DXRenderer.dll` использует Direct3D 9 |
| `d3dx9_38.dll` | импортируется `DXRenderer.dll`, `edMath.dll`, `edTerrain.dll`, `Effects.dll`, `MitkaGraphics.dll`; даёт встроенная реализация Wine |
| `d3dxof.dll` | импортируется `Effects.dll`; даёт Microsoft через winetricks `d3dxof` (встроенный парсер Wine ломает `.x`-эффекты) |
| Visual C++ 2005 | `map.dll` и `lockon_blocks.dll` импортируют `msvcr80.dll` и `msvcp80.dll`, которых нет в комплекте |
| Префикс Windows 7 | проверенная установка сделана в Windows 7; игра поддерживает XP, Vista и 7 |
| Русская локаль, кодовая страница 1251 | данные и настройки игры русские |

Игра поставляет свои `msvcr71.dll` и `msvcp71.dll` рядом с исполняемыми
файлами, поэтому Visual C++ 2003 по умолчанию не устанавливается.

## Требования

- Linux x86_64 с видеодрайвером с поддержкой Vulkan (RADV, NVIDIA или Intel).
- `curl`, `tar`, `cabextract` и `python3`.
- Около 8 ГБ свободного места (игра, Wine, префикс).
- Локаль `ru_RU.UTF-8` для русского текста. Если её нет, лаунчер
  предупредит и использует запасную локаль.

```bash
# Fedora / AlmaLinux
sudo dnf install -y curl tar cabextract python3 glibc-langpack-ru

# Debian / Ubuntu
sudo apt install -y curl tar cabextract python3 locales

# Arch
sudo pacman -S --needed curl tar cabextract python
```

Опорная система: AlmaLinux 10, KDE Plasma на Wayland, видеокарта AMD
(RADV). На ней проверены лаунчер, главное меню, экран настроек, запуск миссии
и 3D-рендеринг.

## Установка

```bash
git clone https://github.com/ikhlasulov/ka-50-black-shark-linux.git
cd ka-50-black-shark-linux
./install.sh --game /path/to/prepared/Ka-50
```

Если не указать `--game`, установщик спросит путь. Каталог установки по
умолчанию — `~/Games/Ka50`.

```bash
# Проверить каталог игры и показать план, ничего не меняя
./install.sh --game /path/to/Ka-50 --dry-run

# Другой каталог установки
./install.sh --game /path/to/Ka-50 --dest ~/Games/Ka50

# Заменить уже скопированный каталог игры
./install.sh --game /path/to/Ka-50 --force

# Не создавать ярлык в меню
./install.sh --game /path/to/Ka-50 --no-shortcut
```

Установщик проверяет наличие `bin/x86/stable/simulator.exe`,
`BlackShark/data/scripts/options.lua`, `Bazar/` и
`Config/graphics_bs.cfg` (или `Config/graphics.cfg`). Если нет признака
`readme1.0.2_ru.txt`, он предупреждает, что официальный патч 1.0.2 не
обнаружен.

### Что делает установщик

1. Скачивает закреплённую сборку Wine 9.21 staging (Kron4ek, wow64) и
   DXVK 2.7.1, проверяя SHA-256.
2. Создаёт префикс Wine с версией Windows 7 и устанавливает в него DXVK.
3. Копирует подготовленный каталог игры в префикс.
4. Добавляет проверку на nil в `BlackShark/modules/me_options.lua`, чтобы
   экран настроек пропускал клавиши, которые Wine отдаёт без имени;
   оригинал сохраняется как `me_options.lua.wine-orig`.
5. Устанавливает runtime Visual C++ 2005 и `d3dxof` от Microsoft
   закреплённой версией winetricks.
6. Регистрирует runtime VC++ 2005 и `d3dxof` как native, `d3dx9_38` — как
   встроенную библиотеку Wine, и ставит DXVK для Direct3D 9.
7. Задаёт русскую локаль и кодовую страницу 1251.
8. Создаёт ярлык и команду `~/.local/bin/dcs-black-shark`.

Он не изменяет `options.lua`, `graphics_bs.cfg`, `View.lua` и
`SnapViewsDefault.lua`.

```text
~/Games/Ka50/
├── lib/wine/          Wine 9.21 staging (Kron4ek, wow64)
├── lib/dxvk/          DXVK 2.7.1
├── prefix/            префикс Wine (Windows 7)
│   └── drive_c/Games/Ka-50/   игра
├── run.sh             лаунчер
└── icon.png
```

## Запуск

Запустите **DCS: Чёрная акула** из меню приложений, командой
`~/.local/bin/dcs-black-shark` или напрямую:

```bash
~/Games/Ka50/run.sh
```

### Настройки экрана

Разрешение, аспект, полноэкранный режим и качество графики задаются в меню
игры **Настройки**. Black Shark хранит их в
`BlackShark/data/scripts/options.lua` и `Config/graphics_bs.cfg`, включая
аспект экрана. Движок сам поддерживает широкоформатные разрешения;
внешний патч аспекта или угла обзора не нужен, и этот проект его не
применяет.

Лаунчер управляет только параметрами на стороне Linux:

| Переменная | По умолчанию | Значение |
|---|---|---|
| `KA50_D3D9` | `dxvk` | `wined3d` использует Direct3D 9 из Wine |
| `KA50_FPS` | `2 × частоты обновления` | ограничение кадров DXVK; `0` отключает |
| `KA50_VSYNC` | автоматически | `1` или `0` задаёт present interval DXVK |
| `KA50_NETWORK` | выключено | `1` запускает сетевой интерфейс |
| `KA50_EXE` | launcher | исполняемый файл относительно каталога игры |
| `KA50_LOCALE` | `ru_RU.UTF-8` | локаль лаунчера |

Пример:

```bash
KA50_FPS=60 ~/Games/Ka50/run.sh
```

## Если что-то не работает

- **Игра не запускается или просит активацию.** Розничная копия защищена
  StarForce. Скопируйте файлы активации с диска в каталог игры
  `bin/x86/stable` до запуска установщика. Проект их не предоставляет.
- **Нет `msvcr80.dll` или `msvcp80.dll`.** Повторите
  `PATH=~/Games/Ka50/lib/wine/bin:$PATH WINEPREFIX=~/Games/Ka50/prefix ~/Games/Ka50/lib/winetricks -q vcrun2005`.
- **Не загружается `d3dx9_38.dll`.** Это встроенная библиотека Wine.
  Лаунчер и установщик задают `WINEDLLOVERRIDES=d3dx9_38=b;d3dxof=n`;
  если запускаете `simulator.exe` вручную, задайте ту же переменную.
- **Картинка замирает через мгновение после снятия паузы, `Esc` работает,
  а в `Temp/DCS-*.crash` указан `Effects.dll`.** Встроенный `d3dxof` Wine
  неверно разбирает `.x`-файлы эффектов. Повторите `./install.sh --game
  PATH` или поставьте нативную DLL:
  `PATH=~/Games/Ka50/lib/wine/bin:$PATH WINEPREFIX=~/Games/Ka50/prefix ~/Games/Ka50/lib/winetricks -q d3dxof`.
- **Экран настроек падает с `me_options.lua: ... table index is nil`.**
  Не применена защита ввода. Повторите `./install.sh --game PATH`: он
  патчит установленную копию и сохраняет оригинал как
  `me_options.lua.wine-orig`.
- **Русский текст отображается мусором.** Установите локаль `ru_RU.UTF-8`
  или задайте `KA50_LOCALE`.
- **Игра запускается, но изображение искажено.** Смените разрешение в меню
  игры; не редактируйте конфигурацию во время работы игры.

Если игра не запускается, запустите лаунчер из терминала и приложите
вывод к сообщению об ошибке.

## Удаление

Удалить ярлык и команду, оставив установку:

```bash
./uninstall.sh
```

Удалить всё, включая скопированную игру и префикс:

```bash
./uninstall.sh --purge
```

Каталог по умолчанию — `~/Games/Ka50`. Если вы ставили в другое место,
укажите `--dest PATH`.


## Благодарности

- **Wine 9.21** — [Kron4ek/Wine-Builds](https://github.com/Kron4ek/Wine-Builds);
- **DXVK** — [doitsujin/dxvk](https://github.com/doitsujin/dxvk);
- **winetricks** — [Winetricks](https://github.com/Winetricks/winetricks);
- **DCS: Чёрная акула** — Eagle Dynamics и 1С.

Установщик скачивает Wine, DXVK и winetricks из официальных релизов.
Компоненты Microsoft ставятся в локальный префикс Wine через winetricks.

## Лицензия

Copyright (C) 2026 Ikhlasulov.

Скрипты и документация распространяются по **GNU General Public License,
версии 3 или более поздней**. Полный текст — в [LICENSE](LICENSE).

## Автор

**Ikhlasulov** — [github.com/ikhlasulov](https://github.com/ikhlasulov)
