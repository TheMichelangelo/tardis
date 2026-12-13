"""Export the lesson LaTeX content to an editable Word document."""
from pathlib import Path
import re
import subprocess
from docx import Document
from docx.shared import Mm, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT
from docx.oxml import OxmlElement
from docx.oxml.ns import qn

ROOT = Path(__file__).resolve().parents[1] / "src/data/automatic-watering"

def args(line):
    result = []
    depth = 0
    start = 0
    for i, c in enumerate(line):
        if c == "{" and (i == 0 or line[i-1] != "\\"):
            if depth == 0:
                start = i + 1
            depth += 1
        elif c == "}" and (i == 0 or line[i-1] != "\\"):
            depth -= 1
            if depth == 0:
                result.append(line[start:i])
    return result

def plain(text):
    text = re.sub(r"\\href\{([^{}]*)\}\{([^{}]*)\}", r"\2 (\1)", text)
    text = re.sub(r"\\url\{([^{}]*)\}", r"\1", text)
    return text.replace(r"\%", "%")

for image in ("overview", "system", "chart", "components"):
    subprocess.run(["pdftoppm", "-r", "220", "-png", "-singlefile",
                    str(ROOT / "assets" / f"{image}.pdf"),
                    str(ROOT / "assets" / image)], check=True)

doc = Document()
sec = doc.sections[0]
sec.page_width, sec.page_height = Mm(210), Mm(297)
sec.top_margin, sec.bottom_margin = Mm(14), Mm(15)
sec.left_margin = sec.right_margin = Mm(17)
sec.footer_distance = Mm(7)
for sty in ("Normal", "Title", "Subtitle", "Heading 1", "Caption"):
    doc.styles[sty].font.name = "Arial"
    doc.styles[sty].font.color.rgb = RGBColor(0, 0, 0)
normal = doc.styles["Normal"]
normal.font.size = Pt(10.5)
normal.paragraph_format.space_after = Pt(4)
normal.paragraph_format.line_spacing = 1.03
for sty, size in (("Title", 25), ("Subtitle", 15), ("Heading 1", 12.5), ("Caption", 8)):
    doc.styles[sty].font.size = Pt(size)
    doc.styles[sty].paragraph_format.space_after = Pt(3)
doc.styles["Title"].font.bold = True
doc.styles["Heading 1"].font.bold = True
doc.styles["Heading 1"].paragraph_format.space_before = Pt(6)
doc.styles["Caption"].font.italic = False
doc.styles["Caption"].font.bold = False
doc.styles["Subtitle"].font.italic = False
# Remove default template paragraph borders, including Word's blue title rule.
for style in doc.styles:
    for border in list(style.element.iter(qn("w:pBdr"))):
        border.getparent().remove(border)

footer = sec.footer.paragraphs[0]
footer.add_run("STEM • Проєктуємо систему автополиву\t")
footer.paragraph_format.tab_stops.add_tab_stop(Mm(173), WD_TAB_ALIGNMENT.RIGHT)
field = OxmlElement("w:fldSimple")
field.set(qn("w:instr"), "PAGE")
footer._p.append(field)
footer.add_run(" / 2")
for run in footer.runs:
    run.font.name = "Arial"
    run.font.size = Pt(8)

table = None
for line in (ROOT / "avtopolyv.tex").read_text().splitlines():
    if not line.startswith("\\Lesson"):
        continue
    kind = re.match(r"\\Lesson(\w+)", line)[1]
    a = [plain(v) for v in args(line)]
    if kind in ("Title", "Subtitle"):
        doc.add_paragraph(a[0], kind)
    elif kind == "Meta":
        p = doc.add_paragraph(a[0])
        for r in p.runs:
            r.font.size = Pt(9)
    elif kind == "Section":
        doc.add_paragraph(a[0], "Heading 1")
    elif kind == "Text":
        doc.add_paragraph(a[0])
    elif kind == "Step":
        p = doc.add_paragraph()
        p.add_run(a[0] + " ").bold = True
        p.add_run(a[1])
    elif kind == "Image":
        p = doc.add_paragraph()
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.space_after = Pt(1)
        p.paragraph_format.keep_with_next = True
        picture = p.add_run().add_picture(str(ROOT / a[0].replace(".pdf", ".png")), width=Mm(176))
        picture._inline.docPr.set("descr", a[1])
        cap = doc.add_paragraph(a[1], "Caption")
        cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
    elif kind == "Row":
        if table is None:
            table = doc.add_table(rows=0, cols=3)
            table.autofit = False
            for c, width in zip(table.columns, (65, 22, 89)):
                c.width = Mm(width)
        cells = table.add_row().cells
        for idx, (cell, value, width) in enumerate(zip(cells, a, (65, 22, 89))):
            cell.width = Mm(width)
            cell.vertical_alignment = 1
            cell.text = value
            props = cell._tc.get_or_add_tcPr()
            borders = OxmlElement("w:tcBorders")
            for edge in ("top", "left", "bottom", "right"):
                el = OxmlElement("w:" + edge)
                for key, val in (("val", "single"), ("sz", "4"), ("color", "D9D9D9")):
                    el.set(qn("w:" + key), val)
                borders.append(el)
            props.append(borders)
            margins = OxmlElement("w:tcMar")
            for edge in ("top", "left", "bottom", "right"):
                el = OxmlElement("w:" + edge)
                el.set(qn("w:w"), "65")
                el.set(qn("w:type"), "dxa")
                margins.append(el)
            props.append(margins)
            row_idx = len(table.rows) - 1
            shade = OxmlElement("w:shd")
            shade.set(qn("w:fill"), "E4EEE9" if row_idx == 0 else ("F7F9F8" if row_idx % 2 == 0 else "FFFFFF"))
            props.append(shade)
            for p in cell.paragraphs:
                p.paragraph_format.space_after = Pt(1)
                p.paragraph_format.space_before = Pt(1)
                p.paragraph_format.line_spacing = 1.0
                if idx == 1:
                    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
                for r in p.runs:
                    r.font.size = Pt(9)
                    r.bold = row_idx == 0
            cant = OxmlElement("w:cantSplit")
            table.rows[-1]._tr.get_or_add_trPr().append(cant)
    elif kind == "Break":
        doc.add_page_break()
    elif kind == "Small":
        p = doc.add_paragraph(a[0])
        p.paragraph_format.space_before = Pt(4)
        p.paragraph_format.line_spacing = 1
        for r in p.runs:
            r.font.size = Pt(7.5)

doc.core_properties.title = "Автополив Задум схема матеріали"
doc.core_properties.subject = "STEM урок для 6 класу"
doc.core_properties.author = ""
for border in list(doc.element.iter(qn("w:pBdr"))):
    border.getparent().remove(border)
doc.save(ROOT / "avtopolyv.docx")
print("Saved editable Word document from LaTeX content.")
