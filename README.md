# Compactador RLE em Assembly x86-64

Compactador e descompactador de arquivos criado como projeto de **Organização e Arquitetura de Computadores (UFAL)**. Implementação em Assembly x86-64, sintaxe Intel no GNU assembler (`as`), utilizando **syscalls do Linux**, sem `libc` ou bibliotecas de alto nível na lógica do programa.

**O que demonstra:** programação de baixo nível, registradores, memória, desvios condicionais, laços, manipulação de arquivos e testes automatizados.

> **English summary:** A lossless RLE file compressor/decompressor written in x86-64 Assembly for Linux, using raw system calls, with independent reference tests and GitHub Actions CI.

## Ideia do algoritmo

**RLE (*Run-Length Encoding*)** é uma compressão **sem perdas**: em sequências de bytes consecutivos iguais, guarda apenas a quantidade e o valor.

```text
Entrada:               AAAAABBBCC
Representação didática: (5,A) (3,B) (2,C)
Arquivo .rle em hex:    52 4C 45 31 05 41 03 42 02 43
                        └── RLE1 ──┘ └── pares binários ──┘
```

O formato `RLE1` é **um formato didático definido para este projeto**, não um padrão RLE universal. Cada par contém 1 byte de contagem (1–255) e 1 byte de valor (0–255). Sequências maiores que 255 são divididas em vários pares.

## Ambiente

Linux x86-64 (ou Ubuntu no WSL do Windows). Pré-requisitos: `binutils` (`as`/`ld`), `make` e `python3` 3.9 ou superior (somente para os testes), além de `bash` e ferramentas usuais para a demonstração.

```bash
sudo apt update
sudo apt install -y binutils make python3
make
```

## Executar

```bash
./rle c exemplos/exemplo_curto.txt exemplo.rle      # c = comprimir
./rle d exemplo.rle exemplo_recuperado.txt           # d = descomprimir
cmp exemplos/exemplo_curto.txt exemplo_recuperado.txt
```

Por segurança, o programa **não sobrescreve arquivos existentes**. Remova apenas as saídas criadas por você ou use nomes novos em execuções subsequentes.

Demonstração sem alterar arquivos pessoais:

```bash
make demo
```

## Testes

```bash
make test
```

O teste automatizado (Python, **externo ao programa Assembly**) verifica compressão comparada com um codificador de referência independente, restauração byte a byte, decodificação de arquivos montados manualmente, dados binários, sequências maiores que 255, arquivos inválidos e proteção contra sobrescrita e falhas de leitura/escrita com verificação de limpeza. Há também um workflow GitHub Actions para compilar, testar e executar a demonstração a cada push e pull request.

## Estrutura do repositório

```text
.gitattributes                Finais de linha consistentes
rle.s                         Código-fonte Assembly
Makefile                      Montagem, ligação e execução de testes
demonstracao.sh               Demonstração reproduzível
apresentacao.html             Slides offline (opcionais)
exemplos/                     Arquivos para testar
  exemplo_curto.txt
  entrada.txt
testes/testar.py               Testes automatizados
.github/workflows/tests.yml   Integração contínua
docs/                          Guia de estudo e roteiro
```

## Decisões e limitações

- Usa chamadas diretas ao kernel (`read`, `write`, `open`, `close`, `unlink`, `exit`), sem funções de C.
- Lê um byte por vez: privilegia a clareza para fins didáticos, **não é otimizado para arquivos grandes**.
- A quantidade ocupa um byte, portanto tem limite de 255 por par.
- Um cabeçalho de quatro bytes (`RLE1`) identifica o formato, mas **não é checksum**. Alterações que ainda formem pares válidos podem passar despercebidas.
- Arquivos sem repetições podem **ficar maiores** depois da codificação.
- Não sobrescreve uma saída preexistente e tenta remover a saída parcial após erros de leitura, escrita ou formato; a remoção pode falhar. Use um diretório controlado, pois a limpeza usa o caminho da saída.
- Uma interrupção de syscall (`EINTR`) é tratada como erro, sem nova tentativa. A assinatura não identifica truncamentos ocorridos exatamente entre pares nem corrupção que preserve a estrutura.
- O alvo é Linux x86-64; o binário resultante não roda nativamente no Windows PowerShell.

## Documentação para compreender e apresentar

- [Leitura guiada do código, bloco por bloco](docs/LEITURA_GUIADA.md)
- [Guia rápido dos conceitos](docs/GUIA_RAPIDO.md)
- [Roteiro da apresentação](docs/ROTEIRO_APRESENTACAO.md)
- [Plano de estudo até 02/12](docs/PLANO_ATE_02_12.md)
- [Auditoria e validação pendente](docs/AUDITORIA.md)

## Observação acadêmica

Projeto individual da disciplina de Organização e Arquitetura de Computadores. O objetivo é demonstrar o funcionamento de compressão sem perdas **e justificar as instruções Assembly**, incluindo leitura, escrita, flags, pilha e registradores.
