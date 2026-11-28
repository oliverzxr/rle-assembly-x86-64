# Auditoria — 23/11/2026

## Alterações

- A validação do modo verifica o primeiro byte antes de acessar o segundo, evitando leitura além do terminador de um argumento vazio. O formato RLE1 e o fluxo principal foram preservados.
- Os testes incluem modos vazio e com mais de um caractere, falha de leitura em diretório e falha de escrita por limite de tamanho (`RLIMIT_FSIZE`), verificando a tentativa de remoção da saída parcial. Esses casos de E/S requerem Linux.
- O workflow também executa a demonstração; `.gitattributes` fixa LF para fontes, scripts e exemplos, evitando mudanças no conteúdo dos exemplos em checkouts Windows.
- Os guias corrigem o nome das flags e a quantidade realmente gravada, explicam os registradores destruídos por `syscall` e apresentam os limites da limpeza e da detecção de corrupção.

## Limitações e validação pendente

A revisão estática indica que compressão, descompressão e E/S usam Assembly x86-64 e syscalls Linux sem biblioteca de alto nível. A assinatura e os pares validam a estrutura, mas não detectam toda corrupção nem truncamento entre pares. Escritas parciais são repetidas; `EINTR` é tratado como erro. A limpeza usa `unlink` no caminho, não verifica o resultado e pressupõe diretório controlado. O projeto não promete durabilidade após queda de energia.

Nesta auditoria, o Windows não tinha WSL, `make`, Docker ou Podman disponíveis; não foi possível compilar nem executar o binário, testes de integração ou demonstração. A sintaxe Python foi verificada com `python -m py_compile`; o codificador de referência em Python produziu 10 bytes para o exemplo curto e 68 bytes para `entrada.txt` (1.163 bytes). Isso não valida a implementação Assembly.

Antes da apresentação, em Linux x86-64 com binutils, make e Python 3.9+:

```sh
make clean
make test
make demo
```

Confirme os resultados no computador da apresentação e verifique as exigências exatas de entrega com o professor. Os testes de falha de E/S, inclusive seu comportamento no ambiente real, também permanecem sem validação até essa execução.
