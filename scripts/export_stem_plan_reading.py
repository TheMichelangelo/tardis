"""Export website reading data from grade 5 and 6 LaTeX teaching plans.

Plans contain 35 or 53 lessons, or 35 half-hour individual-learning sessions.
Run after editing a plan, then compile its PDF twice with XeLaTeX.
"""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'src/data'


def plain(value):
    value = value.replace(r'\newpage', '').replace(r'\times', ' × ')
    value = value.replace(r'\par', '\n').replace('{,}', ',')
    value = re.sub(r'\$(.*?)\$', r'\1', value)
    value = re.sub(r'\\textbf\{([^{}]*)\}', r'\1', value)
    value = value.replace('--', '–').strip()
    if re.search(r'[\\{}$]', value):
        raise ValueError(f'Unsupported LaTeX in reading text: {value}')
    return value


def export(total, grade=5):
    directory = ROOT / f'{grade}_diagnostic'
    individual = total == 17.5
    suffix = '17_5' if individual else str(total)
    stem = f'stem_{grade}_plan_{suffix}_hours'
    source = (directory / f'{stem}.tex').read_text()
    parts = re.split(r'\\section\*\{([^}]+)\}', source)
    sections, schedule = [], []
    for title, body in zip(parts[1::2], parts[2::2]):
        if 'longtable' in body:
            entries = []
            for line in body.splitlines():
                if not re.match(r'^\d+ / ', line):
                    continue
                cells = [c.strip() for c in line.split(r'\\')[0].split('&')]
                assert len(cells) == (5 if grade == 5 else 6)
                number, hours = cells[0].split(' / ')
                module, topic = cells[2].split(r'\par ', 1)
                topic = plain(topic)
                optional = topic.startswith('Опціональна тема: ')
                topic = topic.removeprefix('Опціональна тема: ')
                activity_index = 3 if grade == 5 else 4
                entry = dict(lesson=int(number), hours=hours, module=plain(module),
                             topic=topic, optional=optional,
                             baseWeek=int(re.search(r'baseWeek=(\d+)', line)[1]),
                             activity=plain(cells[activity_index]),
                             outcome=plain(cells[activity_index + 1]))
                if grade == 6:
                    entry.update(pages=plain(cells[3]), referenceLabel='Програма')
                entries.append(entry)
                schedule.append(entry)
            sections.append(dict(title=title, lessons=entries))
        elif 'tabular' in body:
            rows = []
            for line in body.splitlines():
                if ' & ' in line and r'\toprule' not in line:
                    cells = line.replace(r'\midrule ', '').split(r'\\')[0].split(' & ')
                    assert len(cells) == 4
                    rows.append([plain(cell) for cell in cells])
            assert len(rows) == 8
            sections.append(dict(title=title, rows=rows))
        else:
            sections.append(dict(title=title, text=plain(body)))
    count = 35 if individual else total
    assert [e['lesson'] for e in schedule] == list(range(1, count + 1))
    assert all(e['hours'] == ('0,5' if individual else '1') for e in schedule)
    assert sum(float(e['hours'].replace(',', '.')) for e in schedule) == total
    assert [e['baseWeek'] for e in schedule if not e['optional']] == list(range(1, 36))
    assert sum(e['optional'] for e in schedule) == (0 if individual else total - 35)
    semesters = [s['lessons'] for s in sections if 'lessons' in s]
    assert [len(s) for s in semesters] == ([16, 19] if total in (35, 17.5) else [24, 29])
    if total == 53:
        modules = list(dict.fromkeys(e['module'] for e in schedule))
        assert [sum(e['module'] == m for e in schedule) for m in modules] == [4,11,8,8,7,7,8]
    (directory / f'{stem}.json').write_text(
        json.dumps(dict(sections=sections), ensure_ascii=False, indent=2) + '\n'
    )


if __name__ == '__main__':
    for grade in (5, 6):
        for total in (35, 53, 17.5):
            export(total, grade)
