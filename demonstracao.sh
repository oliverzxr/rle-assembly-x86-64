#!/usr/bin/env bash
# Demonstra o programa sem apagar ou sobrescrever arquivos do usuario.
set -euo pipefail
cd "$(dirname "$0")"
make >/dev/null
TEMP="$(mktemp -d)"
trap 'rm -rf "$TEMP"' EXIT

printf '\n=== 1) EXEMPLO DO PROFESSOR ===\n'
./rle c exemplos/exemplo_curto.txt "$TEMP/curto.rle"
printf 'Original: ' && cat exemplos/exemplo_curto.txt && printf '\n'
printf 'Comprimido em hexadecimal:\n'
od -An -tx1 -v "$TEMP/curto.rle"
./rle d "$TEMP/curto.rle" "$TEMP/curto_restaurado.txt"
cmp exemplos/exemplo_curto.txt "$TEMP/curto_restaurado.txt"
printf 'Resultado: texto restaurado exatamente!\n'

printf '\n=== 2) ARQUIVO COM MUITAS REPETICOES ===\n'
./rle c exemplos/entrada.txt "$TEMP/compactado.rle"
./rle d "$TEMP/compactado.rle" "$TEMP/restaurado.txt"
printf 'Tamanhos (em bytes):\n'
wc -c exemplos/entrada.txt "$TEMP/compactado.rle" "$TEMP/restaurado.txt"
cmp exemplos/entrada.txt "$TEMP/restaurado.txt"
printf '\nComparacao byte a byte: ARQUIVOS IDENTICOS!\n'

printf '\n=== 3) OBSERVACAO IMPORTANTE ===\n'
printf 'RLE funciona melhor quando existem longas sequencias de bytes iguais.\n'
printf 'Com poucos bytes repetidos, o arquivo comprimido pode crescer.\n'
