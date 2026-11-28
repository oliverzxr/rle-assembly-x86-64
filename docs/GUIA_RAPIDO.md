# Guia de estudo: entender TODO o RLE antes de apresentar

## 1) Primeiro, a ideia sem Assembly

RLE (*Run-Length Encoding*) significa **codificação por comprimento de sequência**. Em vez de guardar a mesma letra cinco vezes, guardamos quantas vezes ela aparece e qual é a letra.

```text
AAAAABBBCC  ->  5A 3B 2C
(5, A) (3, B) (2, C)
```

**Importante:** só contamos valores **consecutivos**. Em `ABA`, os três grupos são `(1,A)`, `(1,B)`, `(1,A)`: não há como juntar as duas letras A, porque estão separadas.

Na prática o programa grava um cabeçalho `RLE1` e depois pares binários. Comprimir é formar os pares; descomprimir é ler cada par e repetir o valor a quantidade indicada.

## 2) O fluxo inteiro do arquivo `rle.s`

```text
INICIO (_start)
    |--- recebe c/d, entrada e saida
    |--- abre entrada e cria saida nova
    |
    +--- c = COMPACTAR
    |      escreve 'RLE1'
    |      le primeiro byte
    |      enquanto ha mais bytes:
    |         se igual ao anterior e quantidade < 255: soma 1
    |         senao: escreve o par anterior e inicia outro
    |      grava o ultimo par
    |
    +--- d = DESCOMPACTAR
           confirma os quatro bytes 'RLE1'
           enquanto houver pares:
              le quantidade (deve ser 1...255)
              le valor
              repete valor [quantidade] vezes
              grava os bytes restaurados
```

A rotina `ler_byte` cuida de **ler do arquivo**; `escrever` cuida de **gravar no arquivo**. Elas são chamadas pelos dois modos.

## 3) Cinco trechos para saber apontar na tela

### A. `_start`: argumentos e arquivos

- `cmp qword ptr [rbp], 4`: o terminal deve receber 4 argumentos contando o nome do programa.
- `argv[1]` é `'c'` ou `'d'`; `argv[2]` é o caminho da entrada; `argv[3]`, o da saída.
- `OPEN` é uma chamada de sistema: o Linux devolve um identificador de arquivo (*file descriptor*).
- `FLAGS_SAIDA = 193` representa `O_WRONLY | O_CREAT | O_EXCL`. Por isso o programa **não substitui saídas já existentes**.

### B. `c_loop`: decisão da compressão

```asm
mov al, [rip + byte_lido]
cmp al, bl
jne c_novo_grupo
cmp r13b, 255
je c_novo_grupo
inc r13b
```

- `AL` contém o novo byte lido; `BL` contém o byte que está sendo contado.
- `CMP` compara; `JNE` desvia se for diferente.
- Se o grupo já tem 255 bytes, ele também é finalizado porque o contador só ocupa 1 byte.
- `INC` aumenta o contador enquanto o byte for igual.

### C. `gravar_par`: como a compressão guarda a informação

```asm
mov [rip + par], r13b
mov [rip + par + 1], bl
lea rsi, [rip + par]
mov edx, 2
call escrever
```

Isso coloca `[quantidade, valor]` na memória e pede à rotina `escrever` para gravar exatamente **2 bytes**.

### D. `d_repetir`: como recuperar o conteúdo

```asm
mov [rdi], al
inc rdi
dec ecx
jnz d_repetir
```

- `AL` é o byte que queremos reconstruir.
- `RDI` aponta para a próxima posição do buffer de saída.
- `ECX` é o número de repetições que faltam.
- `DEC` diminui; `JNZ` repete enquanto o resultado não chega a zero.
- A rotina `escrever` grava somente a quantidade preenchida no buffer, que tem capacidade de 255 bytes.

### E. `ler_byte` e `escrever`: contato direto com o sistema

**Linux x86-64** usa estes registradores para as syscalls:

| Registrador | Uso nesta chamada |
|---|---|
| `RAX` | Número da syscall e, depois, valor retornado |
| `RDI` | Primeiro argumento, como o identificador do arquivo |
| `RSI` | Segundo argumento, endereço de um buffer |
| `RDX` | Terceiro argumento, quantidade de bytes |

`READ = 0`, `WRITE = 1`, `OPEN = 2`, `CLOSE = 3`, `EXIT = 60` são números de chamadas de sistema, **não funções de biblioteca**. Na rotina `escrever`, o programa repete `WRITE` se o sistema gravar menos bytes do que foi solicitado.

## 4) O que os registradores fazem no NOSSO código

| Registrador | Exemplo de papel |
|---|---|
| `RAX/AL` | Resultado de syscall / último byte lido |
| `RBX/BL` | Byte que está sendo contado ou base de endereço |
| `RCX/ECX` | Contador do laço de descompressão |
| `RDI` | Identificador do arquivo ou ponteiro para o buffer |
| `RSI` | Ponteiro para os bytes a ler/escrever |
| `RDX` | Quantidade de bytes |
| `R12B` | Modo `c` ou `d` |
| `R13B` | Quantidade de repetições (compressão/descompressão) |
| `RBP` | Base para acessar os argumentos iniciais da execução |

A aula apresentou `EAX`, `EBX`, `ECX`, `ESP` no modo **IA-32**. Neste projeto usamos a versão **x86-64**: os conceitos são os mesmos, mas alguns registradores e o modo de chamar o sistema operacional mudam.

## 5) Casos para conseguir raciocinar sem decorar

**Entrada `A`** → cabeçalho `RLE1` + par `(1,A)` = 6 bytes. O original tinha 1 byte, então **aumentou**.

**Entrada `AAAAA`** → cabeçalho + `(5,A)` = 6 bytes. O original tinha 5, ainda **aumentou** por causa do cabeçalho.

**Entrada `A` repetido 256 vezes** → cabeçalho + `(255,A)` + `(1,A)` = 8 bytes. Nenhum contador ultrapassa 255.

**Arquivo vazio** → só o cabeçalho `RLE1` = 4 bytes. A descompressão gera arquivo vazio.

**Entrada com `0x00`** → também funciona, porque o formato guarda bytes, não strings terminadas em zero.

## 6) Perguntas possíveis do professor

**Por que escolher RLE?** Permite usar comparação, loops, contadores, memória, arquivos e syscalls de maneira direta, sem uma interface gráfica escondendo o código.

**Por que `AAAAABBBCC` não diminui?** São 10 bytes originais. Há 3 grupos, 6 bytes de pares e mais 4 de cabeçalho, ou seja, **10 bytes**. É compressão sem perdas, não promessa de redução em toda entrada.

**O que diferencia `CMP`, `JNE` e `JNZ`?** `CMP` atualiza indicadores do processador com uma comparação. `JNE` salta se a comparação foi diferente (ZF=0). `JNZ` salta se o resultado anterior não é zero (ZF=0). Ambos consultam a mesma flag, mas usamos os mnemônicos onde fazem mais sentido.

**O que faz `CALL`?** Desvia para uma subrotina guardando o endereço de retorno na pilha. `RET` volta ao ponto seguinte à chamada.

**O que é um byte?** Unidade de 8 bits, com 256 valores possíveis (0 a 255). Aqui a quantidade usa um byte; zero é reservado como inválido.

**Por que existe o `RLE1`?** Identifica o formato e ajuda a rejeitar arquivos que não foram produzidos pelo programa. Não garante detectar toda corrupção: não temos checksum.

**Por que o programa usa `as` em vez de NASM?** Os dois podem montar Assembly x86. Aqui o código está na sintaxe Intel aceita pelo GNU assembler, selecionada por `.intel_syntax noprefix`.

**O que acontece se o destino já existir?** A abertura falha de propósito. É uma proteção para não destruir nenhum arquivo, inclusive se o usuário escolher o próprio original como saída.

**O programa é rápido?** Para arquivos pequenos e médios, funciona bem. Ele lê um byte por chamada de sistema para ser didático; uma versão otimizada leria blocos de milhares de bytes e armazenaria temporariamente mais dados.

**Qual a complexidade do algoritmo?** A compressão visita cada byte uma vez, então o **trabalho algorítmico é O(n)**. A descompressão processa cada par e escreve todos os bytes restaurados, O(m + n), com m = bytes do arquivo RLE e n = bytes recuperados. A memória extra usada pelo processamento é fixa (inclui um buffer de 255 bytes), portanto **O(1)** em relação ao tamanho dos arquivos.

**O que acontece se o arquivo compactado estiver incompleto?** Se faltar parte do cabeçalho ou faltar o segundo byte de um par, o programa informa erro e tenta remover o destino parcial. Não detecta necessariamente alterações que formem pares válidos.

## 7) Preparação em 30 minutos

1. **5 min**: explique `AAAAABBBCC → (5,A)(3,B)(2,C)` sem olhar.
2. **8 min**: abra `rle.s` e encontre `c_loop`, `gravar_par`, `d_repetir`, `ler_byte`, `escrever`.
3. **5 min**: rode `bash demonstracao.sh` no WSL e entenda cada linha da saída.
4. **7 min**: responda em voz alta as perguntas acima.
5. **5 min**: treine o roteiro de apresentação uma vez, cronometrando.

O essencial: **não precisa decorar todas as linhas (incluindo comentários e diretivas)**. Precisa conseguir explicar o fluxo todo e detalhar os trechos centrais. Se o professor apontar uma instrução, raciocine usando os registradores, a memória e as flags.
