"""Copy the revised LaTeX lesson into the existing Tardis catalog slots."""
from pathlib import Path
import json
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1] / "src/data/automatic-watering"
PROJECT = ROOT.parents[2]

def copy_file(source, target):
    if Path(source).resolve() != Path(target).resolve():
        shutil.copy2(source, target)

def arguments(line):
    values, depth, start = [], 0, 0
    for i, ch in enumerate(line):
        if ch == "{" and (i == 0 or line[i-1] != "\\"):
            if depth == 0:
                start = i + 1
            depth += 1
        elif ch == "}" and (i == 0 or line[i-1] != "\\"):
            depth -= 1
            if depth == 0:
                values.append(line[start:i].replace(r"\%", "%"))
    return values

sections = {}
section = None
for line in (ROOT / "avtopolyv.tex").read_text().splitlines():
    if line.startswith(r"\LessonSection"):
        section = int(arguments(line)[0][0])
        sections[section] = {"text": [], "steps": [], "rows": []}
    elif section and line.startswith(r"\LessonText"):
        sections[section]["text"].append(arguments(line)[0])
    elif section and line.startswith(r"\LessonStep"):
        sections[section]["steps"].append(arguments(line))
    elif section and line.startswith(r"\LessonRow"):
        sections[section]["rows"].append(arguments(line))

tasks = sections[4]["steps"]
assert len(tasks) == 4
texts = {i: "\n\n".join(sections[i]["text"]) for i in (1, 2, 3)}
table = "\n".join(f"• {r[0]} — {r[1]}: {r[2]}."
                  for r in sections[3]["rows"][1:])
texts[3] = table + "\n\n" + texts[3]
texts[4] = ("Перевірте проєкт за умовними сценаріями. Мета — показати, "
            "як контролер ухвалює рішення, а не під’єднати неперевірену систему до рослини. "
            "Критерії успіху: всі вузли позначено, напрямки сигналів і води зрозумілі, "
            "передбачено зупинку без води. Урок розраховано на 45 хвилин.")
texts[1] += ("\n\nФото теплиці: Santeri Viinamäki, без змін, CC BY-SA 4.0. "
             "https://commons.wikimedia.org/wiki/File:Greenhouse_indoor_view_20170826.jpg "
             "https://creativecommons.org/licenses/by-sa/4.0/")
texts[2] += ("\n\nСхема функціональна. Графік містить вигадані дані; "
             "пороги 35% і 55% є прикладом для навчального макета. "
             "Довідка про датчик: https://wiki.dfrobot.com/sen0193")
texts[3] += ("\n\nФото компонентів без змін, Wikimedia Commons: Arduino — kurainichi, "
             "CC BY 2.0, https://commons.wikimedia.org/wiki/File:Arduino_Uno.jpg "
             "(https://creativecommons.org/licenses/by/2.0/); "
             "макетна плата — Toluaj, CC BY-SA 3.0, "
             "https://commons.wikimedia.org/wiki/File:Breadboard.jpg "
             "(https://creativecommons.org/licenses/by-sa/3.0/); "
             "дроти — oomlout, CC BY-SA 2.0, "
             "https://commons.wikimedia.org/wiki/File:FF_Jumper_Wires.jpg "
             "(https://creativecommons.org/licenses/by-sa/2.0/). "
             "Типи роз’ємів доберіть під конкретні плати.")
images = {1: ("overview", "Теплиця, ємнісний датчик вологості ґрунту та поплавковий датчик рівня води."),
          2: ("scheme-chart", "Функціональна схема автополиву та графік умовної вологості з порогами 35 і 55 відсотків."),
          3: ("components", "Фотографії Arduino Uno, макетної плати та з’єднувальних дротів.")}
folder = PROJECT / "src/data/automatic-watering"
folder.mkdir(exist_ok=True)
exercises = []
for i in range(1, 5):
    title = re.sub(r"^\d ", "", tasks[i-1][0])
    exercise = {"id": f"automatic-watering-ex-{i}", "label": title,
                "type": "text", "formats": ["story", "competition"],
                "text": texts[i], "questions": [tasks[i-1][1]]}
    if i in images:
        name, alt = images[i]
        target = folder / f"automatic-watering-ex-{i}.png"
        subprocess.run(["pdftoppm", "-r", "180", "-png", "-singlefile",
                        str(ROOT / "assets" / f"{name}.pdf"),
                        str(target.with_suffix(""))], check=True)
        exercise.update(imageExt="png", imageAlt=alt)
    exercise["solution"] = [
        "Ґрунт потребує контрольованої подачі води. Зонд оцінює вологість, поплавок блокує помпу без запасу води.",
        "Сигнал: датчик → контролер → MOSFET → помпа. Вода: бак → помпа → трубка → корені. На умовному графіку цикл починається близько 20 с і завершується близько 65 с; паузи дають воді просочитися.",
        "На ескізі є бак, помпа, трубка, контролер, датчик ґрунту та поплавок. Електроніка суха; помпа живиться окремо через MOSFET із захисним діодом. Список матеріалів узгоджений зі схемою.",
        "Сухий ґрунт і вода в баку — коротка подача з паузою. Вологий ґрунт — помпа вимкнена. Порожній бак — блокування поливу. Після трьох невдалих подач потрібна перевірка вчителем."
    ][i-1]
    exercises.append(exercise)
for i in range(5, 11):
    exercises.append({"id": f"automatic-watering-ex-{i}", "label": "",
                      "type": "text", "formats": [], "isPlaceholder": True})

def find_lesson(node):
    if isinstance(node, dict):
        if node.get("id") == "automatic-watering" and "exercises" in node:
            return node
        for value in node.values():
            if (found := find_lesson(value)) is not None:
                return found
    elif isinstance(node, list):
        for value in node:
            if (found := find_lesson(value)) is not None:
                return found
    return None

for language in ("ua", "en"):
    path = PROJECT / f"src/data/6_class_stem_lesson_{language}.json"
    catalog = json.loads(path.read_text())
    lesson = find_lesson(catalog)
    assert lesson["number"] == 17 and lesson["planWeek"] == 14
    # Existing English catalog uses Ukrainian exercise content as a fallback.
    lesson["exercises"] = exercises
    lesson["formats"] = ["story", "competition"]
    path.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")
    copy_file(path, PROJECT / "public" / path.relative_to(PROJECT))

public_folder = PROJECT / "public/src/data/automatic-watering"
public_folder.mkdir(exist_ok=True)
for path in folder.glob("*.png"):
    copy_file(path, public_folder / path.name)
for name in ("avtopolyv.pdf", "avtopolyv.docx", "avtopolyv.tex"):
    for destination in (folder, public_folder):
        copy_file(ROOT / name, destination / name)
# Keep the LaTeX package rebuildable alongside its referenced figures.
for destination in (folder, public_folder):
    (destination / "assets").mkdir(exist_ok=True)
    for pattern in ("*.tex", "*.pdf", "*.jpg"):
        for path in (ROOT / "assets").glob(pattern):
            copy_file(path, destination / "assets" / path.name)
print("Updated Tardis lesson 14, stable number 17: four visible exercises, code 6170015.")
