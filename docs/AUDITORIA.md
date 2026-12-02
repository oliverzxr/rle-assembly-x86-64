# Validação técnica

A implementação utiliza Assembly x86-64, GNU assembler e chamadas de sistema Linux, sem libc. O formato RLE1 contém a assinatura `RLE1` e pares de um byte de quantidade (1–255) e um byte de valor.

## Execução em Linux

[GitHub Actions — 28/11/2026](https://github.com/oliverzxr/rle-assembly-x86-64/actions/runs/46170432175), commit `81d44aef7d094a48d304303a9ef5111fca6f8f92`: Ubuntu 24.04 x86-64. `make clean`, `make test` e `make demo` concluíram com sucesso. A [execução anterior](https://github.com/oliverzxr/rle-assembly-x86-64/actions/runs/46170308388) registra a saída detalhada:

- 23 entradas de ida e volta comparadas byte a byte e compressão verificada por codificador de referência; 4 decodificações independentes e 7 formatos inválidos.
- Proteção contra sobrescrita, links, argumentos incorretos, entrada ausente, falhas de leitura e escrita e limpeza nas condições testadas.
- `AAAAABBBCC` produziu `52 4c 45 31 05 41 03 42 02 43`; `entrada.txt` passou de 1.163 para 68 bytes e foi restaurado com igualdade confirmada por `cmp`.
- Arquivo vazio: 0 → 4 bytes; 255 repetições: 255 → 6; 256 repetições: 256 → 8; dados alternados: 4.096 → 8.196. Os tamanhos compactados incluem o cabeçalho.

## Limites

A assinatura não detecta toda corrupção nem truncamento entre pares. Escritas parciais são repetidas; `EINTR` é tratado como erro. A limpeza usa `unlink` no caminho, não verifica seu resultado e pressupõe diretório controlado. O programa não promete durabilidade após queda de energia. O CI demonstra o comportamento somente no ambiente e nos casos testados.
