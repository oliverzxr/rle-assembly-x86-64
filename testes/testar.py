#!/usr/bin/env python3
"""Testes de caixa-preta do programa RLE. Apenas para verificar, NAO e parte do executavel."""
from pathlib import Path
import random
import resource
import signal
import subprocess
import tempfile
import time

PROGRAMA = Path(__file__).resolve().parents[1] / "rle"


def rle_referencia(dados: bytes) -> bytes:
    """Oráculo simples de testes: independente do código Assembly."""
    resultado = bytearray(b"RLE1")
    if not dados:
        return bytes(resultado)
    valor = dados[0]
    quantidade = 1
    for atual in dados[1:]:
        if atual == valor and quantidade < 255:
            quantidade += 1
        else:
            resultado.extend((quantidade, valor))
            valor, quantidade = atual, 1
    resultado.extend((quantidade, valor))
    return bytes(resultado)


def executar(*argumentos, deve_funcionar=True, preexec_fn=None):
    processo = subprocess.run(
        [str(PROGRAMA), *(str(a) for a in argumentos)],
        capture_output=True,
        timeout=30,
        preexec_fn=preexec_fn,
    )
    if (processo.returncode == 0) != deve_funcionar:
        raise AssertionError(
            f"comando inesperado: {[str(a) for a in argumentos]}\n"
            f"retorno={processo.returncode} stdout={processo.stdout!r} stderr={processo.stderr!r}"
        )
    return processo


def principal():
    rng = random.Random(20261116)
    entradas = {
        "vazio": b"",
        "exemplo_professor": b"AAAAABBBCC",
        "uma_letra": b"X",
        "repeticoes_254": b"A" * 254,
        "repeticoes_255": b"A" * 255,
        "repeticoes_256": b"A" * 256,
        "repeticoes_511": b"A" * 511,
        "repeticoes_100000": b"Q" * 100_000,
        "alternados": b"AB" * 2_048,
        "todos_os_bytes": bytes(range(256)) * 24,
        "bytes_nulos": b"\x00\x00\x00\xff\xff\x00\x00" * 100,
        "digitos": b"11111122222AAAAA000000\n" * 100,
        "fronteiras": b"A" * 4095 + b"B" * 4097 + b"C" * 5001,
    }
    for tamanho in [1, 32, 100, 1023, 4095, 4096, 4097, 8192, 12_345, 50_000]:
        entradas[f"aleatorio_{tamanho}"] = rng.randbytes(tamanho)

    inicio = time.monotonic()
    with tempfile.TemporaryDirectory(prefix="oac_rle_v2_") as temporario:
        pasta = Path(temporario)
        for nome, original in entradas.items():
            fonte = pasta / (nome + ".txt")
            comprimido = pasta / (nome + ".rle")
            restaurado = pasta / (nome + ".restaurado")
            fonte.write_bytes(original)
            executar("c", fonte, comprimido)
            executar("d", comprimido, restaurado)
            atual = restaurado.read_bytes()
            assert atual == original, f"Falha de recuperacao: {nome}"
            assert comprimido.read_bytes() == rle_referencia(original), (
                f"Compressao diferente do formato de referencia: {nome}"
            )
            if nome == "exemplo_professor":
                assert comprimido.read_bytes() == bytes.fromhex("52 4c 45 31 05 41 03 42 02 43")
            print(f"OK compressao+descompressao {nome:25} {len(original):>7} -> {comprimido.stat().st_size:>7} bytes")

        # Decodificacoes independentes: os arquivos RLE abaixo foram
        # montados manualmente, nao pelo programa que estamos testando.
        independentes = {
            "exemplo": (b"RLE1\x05A\x03B\x02C", b"AAAAABBBCC"),
            "vazio": (b"RLE1", b""),
            "repeticoes_255mais1": (b"RLE1\xffA\x01A", b"A" * 256),
            "bytes_binarios": (b"RLE1\x02\x00\x03\xff", b"\x00\x00\xff\xff\xff"),
        }
        for nome, (codificado, esperado) in independentes.items():
            fonte = pasta / (nome + ".manual.rle")
            destino = pasta / (nome + ".manual.restaurado")
            fonte.write_bytes(codificado)
            executar("d", fonte, destino)
            assert destino.read_bytes() == esperado, f"Descompressao independente: {nome}"
            print("OK decodificacao independente", nome)

        # Formatos invalidos NAO devem deixar saida parcial no disco.
        incorretos = {
            "vazio_sem_assinatura": b"",
            "cabecalho_incompleto": b"RLE",
            "cabecalho_errado": b"RLA1\x01A",
            "quantidade_zero": b"RLE1\x00A",
            "par_incompleto": b"RLE1\x05",
            "par_incompleto_apos_dados": b"RLE1\x02B\x01C\x10",
            "quantidade_zero_apos_dados": b"RLE1\x02B\x00C",
        }
        for nome, bytes_ruins in incorretos.items():
            fonte = pasta / (nome + ".in")
            destino = pasta / (nome + ".out")
            fonte.write_bytes(bytes_ruins)
            executar("d", fonte, destino, deve_funcionar=False)
            assert not destino.exists(), f"Saida parcial nao removida: {nome}"
            print("OK arquivo invalido", nome)

        # Protecao: NUNCA sobrescrever arquivos preexistentes, inclusive links.
        fonte = pasta / "nao_apagar.txt"
        fonte.write_bytes(b"CONTEUDO ORIGINAL IMPORTANTE")
        antes = fonte.read_bytes()
        executar("c", fonte, fonte, deve_funcionar=False)
        assert fonte.read_bytes() == antes
        alias = pasta / "alias.txt"
        alias.symlink_to(fonte)
        executar("c", fonte, alias, deve_funcionar=False)
        assert fonte.read_bytes() == antes
        hardlink = pasta / "hardlink.txt"
        hardlink.hardlink_to(fonte)
        executar("c", fonte, hardlink, deve_funcionar=False)
        assert fonte.read_bytes() == antes
        print("OK protecao de arquivos existentes, symlink e hardlink")

        saida_existente = pasta / "saida_existente.rle"
        saida_existente.write_bytes(b"NAO SOBRESCREVER")
        executar("c", fonte, saida_existente, deve_funcionar=False)
        assert saida_existente.read_bytes() == b"NAO SOBRESCREVER"
        print("OK nao sobrescreve arquivos existentes")

        inexistente = pasta / "inexistente.txt"
        executar("c", inexistente, pasta / "saida_nova.rle", deve_funcionar=False)
        assert not (pasta / "saida_nova.rle").exists()
        executar("x", fonte, pasta / "novo.rle", deve_funcionar=False)
        executar("", fonte, pasta / "novo.rle", deve_funcionar=False)
        executar("cc", fonte, pasta / "novo.rle", deve_funcionar=False)
        executar("c", fonte, deve_funcionar=False)
        executar(deve_funcionar=False)
        print("OK argumentos incorretos e entrada ausente")

        # Linux permite abrir um diretorio para leitura, mas read falha com EISDIR.
        saida_leitura = pasta / "erro_leitura.rle"
        processo = executar("c", pasta, saida_leitura, deve_funcionar=False)
        assert b"falha de leitura" in processo.stderr
        assert not saida_leitura.exists(), "Saida apos erro de leitura nao removida"
        print("OK erro de leitura e limpeza")

        # Limita a saida a 4 bytes: o cabecalho cabe, o primeiro par nao.
        # Ignorar SIGXFSZ permite observar EFBIG no retorno da syscall write.
        def limitar_saida():
            signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
            resource.setrlimit(resource.RLIMIT_FSIZE, (4, 4))

        saida_escrita = pasta / "erro_escrita.rle"
        processo = executar("c", fonte, saida_escrita, deve_funcionar=False,
                            preexec_fn=limitar_saida)
        assert b"falha de escrita" in processo.stderr
        assert not saida_escrita.exists(), "Saida apos erro de escrita nao removida"
        print("OK erro de escrita e limpeza")

    print(f"\nRESULTADO: {len(entradas)} casos de ida e volta + formato de referencia, {len(independentes)} decodificacoes independentes, {len(incorretos)} formatos invalidos, verificacoes de seguranca, uso e erros de E/S.")
    print(f"Tempo dos testes: {time.monotonic() - inicio:.2f} s")
    print("TODOS OS TESTES PASSARAM")

if __name__ == "__main__":
    principal()
