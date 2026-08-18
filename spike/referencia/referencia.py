#!/usr/bin/env python3
"""Implementacao de referencia do escopo congelado da v1 do pdfKit.

Isto NAO e o produto. E o oraculo: define, de forma executavel e verificada,
qual e o resultado correto de cada operacao. A implementacao real (em Dart ou
Rust) tem que bater com o que sai daqui.

Por que existe: o ambiente onde este codigo foi escrito nao alcanca o crates.io
nem o NDK, mas tem Python com pikepdf (qpdf 12.3.2). Entao a logica pode ser
escrita, executada e conferida aqui, e o app so precisa reproduzir o resultado.

Uso:
    python3 referencia.py ../test-corpus ../test-corpus/expected
"""
from __future__ import annotations

import hashlib
import json
import os
import sys

import pikepdf


# --------------------------------------------------------------- operacoes v1

def merge(caminhos: list[str], saida: str) -> int:
    """Concatena documentos na ordem dada."""
    out = pikepdf.Pdf.new()
    for caminho in caminhos:
        with pikepdf.open(caminho) as src:
            out.pages.extend(src.pages)
    out.save(saida)
    return len(out.pages)


def interleave(a: str, b: str, saida: str, reverse_b: bool = False) -> int:
    """Intercala frente e verso — o caso do scanner sem duplex.

    reverse_b=True quando o arquivo de versos saiu na ordem inversa, que e o
    comportamento tipico do alimentador de folhas.

    Regra para contagens diferentes: as paginas que sobram vao para o fim,
    na ordem em que aparecem. Nao ha erro — o usuario escaneou errado, mas
    perder pagina seria pior que produzir uma ordem imperfeita.
    """
    out = pikepdf.Pdf.new()
    with pikepdf.open(a) as da, pikepdf.open(b) as db:
        pa, pb = list(da.pages), list(db.pages)
        if reverse_b:
            pb = list(reversed(pb))
        for i in range(max(len(pa), len(pb))):
            if i < len(pa):
                out.pages.append(pa[i])
            if i < len(pb):
                out.pages.append(pb[i])
        out.save(saida)
        return len(out.pages)


def extrair(entrada: str, indices: list[int], saida: str) -> int:
    """Extrai paginas (indices base 0) para um novo documento, na ordem dada."""
    out = pikepdf.Pdf.new()
    with pikepdf.open(entrada) as src:
        for i in indices:
            if i < 0 or i >= len(src.pages):
                raise IndexError(f"pagina {i} fora do intervalo 0..{len(src.pages)-1}")
            out.pages.append(src.pages[i])
        out.save(saida)
        return len(out.pages)


def remover(entrada: str, indices: set[int], saida: str) -> int:
    """Remove paginas por indice (base 0)."""
    with pikepdf.open(entrada) as src:
        manter = [i for i in range(len(src.pages)) if i not in indices]
    return extrair(entrada, manter, saida)


def girar(entrada: str, rotacoes: dict[int, int], saida: str) -> int:
    """Aplica rotacao relativa (90/180/270) por indice de pagina."""
    with pikepdf.open(entrada) as src:
        for i, graus in rotacoes.items():
            src.pages[i].rotate(graus, relative=True)
        src.save(saida)
        return len(src.pages)


def dividir_por_tamanho(entrada: str, max_bytes: int, dir_saida: str, prefixo: str) -> list[str]:
    """Divide em partes que caibam em max_bytes.

    Estrategia: acumula paginas ate estourar o limite, volta uma pagina e
    fecha a parte. Uma pagina que sozinha estoura o limite vira uma parte
    propria — melhor entregar uma parte grande demais do que falhar.

    Esta e a operacao mais sutil da v1: o tamanho final so e conhecido depois
    de serializar, entao nao ha como calcular sem tentar.
    """
    os.makedirs(dir_saida, exist_ok=True)
    partes: list[str] = []

    with pikepdf.open(entrada) as src:
        total = len(src.pages)
        inicio = 0
        while inicio < total:
            fim = inicio + 1
            melhor = None
            while fim <= total:
                temp = os.path.join(dir_saida, f".temp_{prefixo}.pdf")
                out = pikepdf.Pdf.new()
                for i in range(inicio, fim):
                    out.pages.append(src.pages[i])
                out.save(temp)
                tamanho = os.path.getsize(temp)
                if tamanho <= max_bytes or fim == inicio + 1:
                    melhor = (fim, tamanho)
                    if tamanho > max_bytes:
                        break  # pagina unica maior que o limite
                    fim += 1
                else:
                    break
            if melhor is None:
                raise RuntimeError("nao foi possivel fechar uma parte")
            fim_final, _ = melhor
            destino = os.path.join(dir_saida, f"{prefixo}_{len(partes)+1:02d}.pdf")
            out = pikepdf.Pdf.new()
            for i in range(inicio, fim_final):
                out.pages.append(src.pages[i])
            out.save(destino)
            partes.append(destino)
            inicio = fim_final

    temp = os.path.join(dir_saida, f".temp_{prefixo}.pdf")
    if os.path.exists(temp):
        os.remove(temp)
    return partes


# --------------------------------------------------------------- verificacao

def impressao_das_paginas(caminho: str) -> list[str]:
    """Impressao digital de cada pagina, estavel entre implementacoes.

    Nao usa o hash do arquivo: dois PDFs corretos podem ter bytes diferentes
    (ordem de objetos, compressao, data de criacao). O que precisa bater e o
    CONTEUDO de cada pagina, na ordem certa.
    """
    marcas = []
    with pikepdf.open(caminho) as pdf:
        for pagina in pdf.pages:
            h = hashlib.sha256()
            try:
                dados = pagina.obj.get("/Contents")
                if isinstance(dados, pikepdf.Array):
                    for item in dados:
                        h.update(bytes(item.read_bytes()))
                else:
                    h.update(bytes(dados.read_bytes()))
            except Exception as e:  # pragma: no cover
                h.update(f"ilegivel:{e}".encode())
            caixa = [float(v) for v in pagina.obj.get("/MediaBox", [0, 0, 0, 0])]
            giro = int(pagina.obj.get("/Rotate", 0))
            h.update(f"|{caixa}|{giro}".encode())
            marcas.append(h.hexdigest()[:16])
    return marcas


def main() -> int:
    corpus = sys.argv[1] if len(sys.argv) > 1 else "../test-corpus"
    destino = sys.argv[2] if len(sys.argv) > 2 else os.path.join(corpus, "expected")
    os.makedirs(destino, exist_ok=True)

    frente = os.path.join(corpus, "frente.pdf")
    verso = os.path.join(corpus, "verso.pdf")
    misto = os.path.join(corpus, "misto.pdf")
    grande = os.path.join(corpus, "grande.pdf")

    esperado: dict[str, object] = {}

    # entradas
    for nome, caminho in [("frente", frente), ("verso", verso), ("misto", misto), ("grande", grande)]:
        esperado[f"entrada_{nome}"] = {"paginas": len(impressao_das_paginas(caminho))}

    # 1. merge
    s = os.path.join(destino, "merge_frente_verso.pdf")
    n = merge([frente, verso], s)
    esperado["merge_frente_verso"] = {"paginas": n, "marcas": impressao_das_paginas(s)}

    # 2. interleave com verso invertido — o caso que importa
    s = os.path.join(destino, "interleave_rev.pdf")
    n = interleave(frente, verso, s, reverse_b=True)
    esperado["interleave_rev"] = {"paginas": n, "marcas": impressao_das_paginas(s)}

    # 3. interleave sem inverter
    s = os.path.join(destino, "interleave_dir.pdf")
    n = interleave(frente, verso, s, reverse_b=False)
    esperado["interleave_dir"] = {"paginas": n, "marcas": impressao_das_paginas(s)}

    # 4. contagens diferentes: 4 x 6
    s = os.path.join(destino, "interleave_desigual.pdf")
    n = interleave(frente, misto, s, reverse_b=False)
    esperado["interleave_desigual"] = {"paginas": n, "marcas": impressao_das_paginas(s)}

    # 5. extrair fora de ordem
    s = os.path.join(destino, "extrair_3120.pdf")
    n = extrair(misto, [3, 1, 2, 0], s)
    esperado["extrair_3120"] = {"paginas": n, "marcas": impressao_das_paginas(s)}

    # 6. remover pares
    s = os.path.join(destino, "remover_pares.pdf")
    n = remover(misto, {1, 3, 5}, s)
    esperado["remover_pares"] = {"paginas": n, "marcas": impressao_das_paginas(s)}

    # 7. girar
    s = os.path.join(destino, "girar.pdf")
    n = girar(frente, {0: 90, 2: 180}, s)
    esperado["girar"] = {"paginas": n, "marcas": impressao_das_paginas(s)}

    # 8. dividir por tamanho
    partes = dividir_por_tamanho(grande, 60 * 1024, os.path.join(destino, "partes"), "grande")
    esperado["dividir_60k"] = {
        "partes": len(partes),
        "paginas_por_parte": [len(impressao_das_paginas(p)) for p in partes],
        "bytes_por_parte": [os.path.getsize(p) for p in partes],
    }

    caminho_json = os.path.join(destino, "expected.json")
    with open(caminho_json, "w", encoding="utf-8") as f:
        json.dump(esperado, f, indent=2, ensure_ascii=False)

    print(f"referencia gerada em {destino}\n")
    for chave, valor in esperado.items():
        if "marcas" in str(valor):
            v = valor  # type: ignore[assignment]
            print(f"  {chave:24s} {v['paginas']} paginas")  # type: ignore[index]
        else:
            print(f"  {chave:24s} {valor}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
