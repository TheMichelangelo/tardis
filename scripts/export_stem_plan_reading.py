"""Export website reading data from grade 5 and 6 LaTeX teaching plans.

Extended plans pair each one-hour topic with a separately named half-hour topic.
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
    stem = f'stem_{grade}_plan_{total}_hours'
    source = (directory / f'{stem}.tex').read_text()
    parts = re.split(r'\\section\*\{([^}]+)\}', source)
    extended = total == '52_5'
    sections, weeks = [], []
    for title, body in zip(parts[1::2], parts[2::2]):
        if 'longtable' in body:
            entries = []
            for line in body.splitlines():
                if not re.match(r'^\d+ / ', line):
                    continue
                cells = [cell.strip() for cell in line.split(r'\\')[0].split('&')]
                assert len(cells) == (5 if grade == 5 else 6)
                number, hours = cells[0].split(' / ')
                module, topic = cells[2].split(r'\par ', 1)
                activity_index = 3 if grade == 5 else 4
                entry = dict(week=int(number), hours=hours, module=plain(module),
                             topic=plain(topic), activity=plain(cells[activity_index]),
                             outcome=plain(cells[activity_index + 1]))
                if grade == 6:
                    entry['pages'] = plain(cells[3])
                    entry['referenceLabel'] = 'Програма'
                if entry['topic'].startswith('Додаткова тема: '):
                    assert extended and entries and entries[-1]['week'] == entry['week']
                    main = entries[-1]
                    assert main['hours'] == '1' and 'additional' not in main
                    assert entry['hours'] == '0,5'
                    entry['topic'] = entry['topic'].removeprefix('Додаткова тема: ')
                    main['additional'] = {k: v for k, v in entry.items() if k != 'week'}
                    main['baseHours'], main['hours'] = '1', '1,5'
                else:
                    assert entry['hours'] == '1'
                    entries.append(entry)
                    weeks.append(entry)
            sections.append(dict(title=title, weeks=entries))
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
    assert [w['week'] for w in weeks] == list(range(1, 36))
    assert sum(float(w['hours'].replace(',', '.')) for w in weeks) == (52.5 if extended else 35)
    semesters = [s['weeks'] for s in sections if 'weeks' in s]
    assert [len(s) for s in semesters] == [16, 19]
    if extended:
        assert all('additional' in w for w in weeks)
        assert len({w['additional']['topic'] for w in weeks}) == 35
        for week in weeks:
            assert week['module'] == week['additional']['module']
            assert week['topic'] != week['additional']['topic']
        assert sum(float(w['additional']['hours'].replace(',', '.')) for w in weeks) == 17.5
    (directory / f'{stem}.json').write_text(
        json.dumps(dict(sections=sections), ensure_ascii=False, indent=2) + '\n'
    )


if __name__ == '__main__':
    for grade in (5, 6):
        for total in (35, '52_5'):
            export(total, grade)
