#!/usr/bin/env python3
"""Gera os PDFs de teste do spike.

Saida em test-corpus/:
  frente.pdf   4 paginas rotuladas F1..F4   (simula as frentes de um scanner)
  verso.pdf    4 paginas rotuladas V4..V1   (simula os versos, em ordem inversa)
  misto.pdf    6 paginas, retrato e paisagem misturados
  grande.pdf   300 paginas (teste de miniatura preguicosa)
"""
import os
import sys

from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.units import mm
from reportlab.pdfgen import canvas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "test-corpus")


def page(c, label, subtitle, size=A4):
    w, h = size
    c.setPageSize(size)
    c.setFont("Helvetica-Bold", 96)
    c.drawCentredString(w / 2, h / 2, label)
    c.setFont("Helvetica", 16)
    c.drawCentredString(w / 2, h / 2 - 40 * mm, subtitle)
    c.setFont("Helvetica", 10)
    c.drawCentredString(w / 2, 15 * mm, "pdfKit - corpus de teste do spike")
    c.rect(10 * mm, 10 * mm, w - 20 * mm, h - 20 * mm)
    c.showPage()


def build(name, pages):
    path = os.path.join(OUT, name)
    c = canvas.Canvas(path, pagesize=A4)
    for label, subtitle, size in pages:
        page(c, label, subtitle, size)
    c.save()
    print("gerado: %s (%d paginas)" % (name, len(pages)))


def main():
    os.makedirs(OUT, exist_ok=True)

    build("frente.pdf", [("F%d" % i, "frente da folha %d" % i, A4) for i in range(1, 5)])
    # versos saem do scanner na ordem inversa
    build("verso.pdf", [("V%d" % i, "verso da folha %d" % i, A4) for i in range(4, 0, -1)])

    misto = []
    for i in range(1, 7):
        size = landscape(A4) if i % 2 == 0 else A4
        orient = "paisagem" if i % 2 == 0 else "retrato"
        misto.append(("M%d" % i, "pagina %s" % orient, size))
    build("misto.pdf", misto)

    build("grande.pdf", [("%d" % i, "pagina %d de 300" % i, A4) for i in range(1, 301)])


if __name__ == "__main__":
    sys.exit(main())
