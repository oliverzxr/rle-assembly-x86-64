# Auditoria — 23/11/2026

## Alterações

- A validação do modo verifica o primeiro byte antes de acessar o segundo, evitando leitura além do terminador de um argumento vazio. O formato RLE1 e o fluxo principal foram preservados.
- Os testes incluem modos vazio e com mais de um caractere, falha de leitura em diretório e falha de escrita por limite de tamanho (`RLIMIT_FSIZE`), verificando a tentativa de remoção da saída parcial. Esses casos de E/S requerem Linux.
- O workflow também executa a demonstração; `.gitattributes` fixa LF para fontes, scripts e exemplos, evitando mudanças no conteúdo dos exemplos em checkouts Windows.
- Os guias corrigem o nome das flags e a quantidade realmente gravada, explicam os registradores destruídos por `syscall` e apresentam os limites da limpeza e da detecção de corrupção.

## Limitações e validação na auditoria inicial

A revisão estática indica que compressão, descompressão e E/S usam Assembly x86-64 e syscalls Linux sem biblioteca de alto nível. A assinatura e os pares validam a estrutura, mas não detectam toda corrupção nem truncamento entre pares. Escritas parciais são repetidas; `EINTR` é tratado como erro. A limpeza usa `unlink` no caminho, não verifica o resultado e pressupõe diretório controlado. O projeto não promete durabilidade após queda de energia.

Nesta auditoria, o Windows não tinha WSL, `make`, Docker ou Podman disponíveis; não foi possível compilar nem executar o binário, testes de integração ou demonstração. A sintaxe Python foi verificada com `python -m py_compile`; o codificador de referência em Python produziu 10 bytes para o exemplo curto e 68 bytes para `entrada.txt` (1.163 bytes). Isso não valida a implementação Assembly.

Para repetir no computador da apresentação, em Linux x86-64 com binutils, make e Python 3.9+:

```sh
make clean
make test
make demo
```

Confirme os resultados no computador da apresentação e verifique as exigências exatas de entrega com o professor. Os testes de falha de E/S foram posteriormente validados no CI, conforme a seção seguinte.

## Validação Linux — 28/11/2026

[GitHub Actions, execução 1](https://github.com/oliverzxr/rle-assembly-x86-64/actions/runs/46170308388), commit `ad8ecef54e682c81060212b9263f7ebb3570979d`: Ubuntu 24.04.5, arquitetura `x86_64` confirmada no runner. `make clean`, `make test` (incluindo `as --64` e `ld`) e `make demo` concluíram com sucesso.

- 23 entradas de ida e volta foram comparadas byte a byte e a compactação foi conferida com um codificador de referência; 4 decodificações independentes e 7 formatos inválidos passaram.
- Passaram os testes de proteção contra sobrescrita, links, argumentos incorretos, entrada ausente, falhas de leitura e escrita e limpeza nas condições testadas.
- O exemplo `AAAAABBBCC` produziu `52 4c 45 31 05 41 03 42 02 43`. O arquivo `exemplos/entrada.txt` passou de 1.163 para 68 bytes e o arquivo descompactado voltou a 1.163 bytes, com `cmp` confirmando igualdade.
- Casos extremos incluem vazio (0 → 4 bytes), sequências de 255 (255 → 6) e 256 (256 → 8) bytes e dados alternados (4.096 → 8.196). Os tamanhos incluem o cabeçalho.

O CI demonstra o comportamento no ambiente e nos casos testados, não a detecção de toda corrupção nem a execução no computador da apresentação. O GitHub avisou que `actions/checkout@v4` usa Node 20, atualmente executado sob Node 24; acompanhar eventual atualização do workflow.
