# Автополив Задум схема матеріали

Двосторінковий урок українською для STEM-заняття у 6 класі.
Чотири розділи та рівно чотири завдання. У розділі 3 є фото компонентів.

- avtopolyv.pdf — готовий матеріал для друку, створений у LaTeX.
- avtopolyv.docx — версія Word із редагованим текстом і таблицею.
- avtopolyv.tex — основне джерело змісту.
- assets/*.tex — оригінали ілюстрацій датчиків та діаграм у TikZ / PGFPlots.
- scripts/build_autopolyv_word.py — експорт змісту LaTeX у Word; зображення залишаються ілюстраціями.

## Повторна збірка PDF

Потрібні XeLaTeX, Arial, Courier New та пакети TikZ, PGFPlots, polyglossia.
Спочатку зберіть overview.tex, system.tex, chart.tex, components.tex з робочої папки assets,
потім двічі виконайте xelatex avtopolyv.tex із цієї папки.

Фото теплиці та компонентів: Wikimedia Commons, без змін.
Автори, джерела й ліцензії наведені в самому уроці. Усі числові дані графіка вигадані.

## Tardis

Матеріал внесено в наявний урок 14 за темою «Автополив: задум, схема, матеріали».
Сталий номер уроку для поширення — 17, код із чотирма вправами — 6170015.
Файли уроку збережено також у src/data/automatic-watering та public/src/data/automatic-watering.
Скрипт scripts/export_autopolyv_tardis.py оновлює каталог на основі avtopolyv.tex.
