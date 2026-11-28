# Leitura guiada de TODO o programa (`rle.s`)

**Objetivo:** conseguir justificar qualquer bloco que o professor apontar. Leia o arquivo fonte ao lado deste guia e execute o programa com um exemplo pequeno. Os números de linhas correspondem à versão atual de `rle.s`.

## 0. Entenda a execução antes das instruções

O executável recebe exatamente três parâmetros após o nome: modo, entrada e saída. Exemplo:

```bash
./rle c entrada.txt saida.rle
./rle d saida.rle recuperado.txt
```

A compressão cria um arquivo com os bytes `RLE1` seguidos por pares `[quantidade][byte]`. O byte da quantidade é um **número binário**, não o caractere `'5'`. `AAAAABBBCC` é codificado como `52 4C 45 31 05 41 03 42 02 43` (hexadecimal). Descompressão lê o cabeçalho e reconstrói esses pares.

**Invariantes principais:**

- Durante a compactação, `BL` é o valor do grupo atual e `R13B` é a quantidade (1–255).
- Durante a descompactação, `R13B` é a quantidade do par lido; o byte atual está em `AL` e `ECX` controla quantas repetições faltam.
- A saída de cada modo é criada do zero; arquivo existente não é substituído.
- A **única** memória de dados usada é fixa: buffers de 1, 2 e 255 bytes, descritores e um ponteiro.

## 1. Linhas 1–31: comentários, sintaxe e constantes

- Linhas 1–12: comentários sobre o projeto e a interface. Tudo que começa por `#` não vira instrução de máquina.
- `.intel_syntax noprefix` (14): instrui o GNU assembler a interpretar a sintaxe Intel. Assim `mov destino, origem` e os registradores não exigem `%`.
- `.global _start` (15): torna `_start` visível ao *linker* como ponto de entrada do executável.
- `.equ NOME, valor` (17–31): associa um nome a um valor no momento da montagem; **não reserva memória**. `READ`, `WRITE`, `OPEN`, `CLOSE`, `UNLINK` e `EXIT` são números de syscalls Linux x86-64.
- As flags `O_WRONLY` (1), `O_CREAT` (64) e `O_EXCL` (128) são combinadas com **OU bit a bit**, resultando em 193. `O_EXCL` faz a criação falhar se a saída já existir.
- `PERMISSOES = 0644` é escrito em **octal** (proprietário: leitura/escrita; grupo/outros: leitura, ainda sujeito ao `umask`).
- `MAX_CONTAGEM = 255` porque um byte tem 8 bits; `TAM_CABECALHO = 4` porque `RLE1` são quatro caracteres ASCII.

## 2. Linhas 33–56: dados do programa

- `.section .rodata` (33): área de dados constantes, como o cabeçalho e as mensagens.
- `cabecalho: .ascii "RLE1"` (34): guarda exatamente quatro bytes, **sem `\0` adicional**.
- `.ascii` (35–45) grava cada mensagem. O `\n` é quebra de linha.
- `.set tam_uso, . - msg_uso` (36) e similares: o símbolo `.` é a posição corrente na seção; subtrair o início da mensagem resulta no número de bytes da mensagem. `write` precisa desse tamanho.
- `.section .bss` (48): reserva espaço de dados inicialmente zerado sem guardar os bytes explicitamente no arquivo executável.
- `.lcomm byte_lido, 1` (49): um byte para cada leitura de `read`.
- `par, 2` (50): dois bytes do par RLE `[contagem, valor]`.
- `repetidos, MAX_CONTAGEM` (51): buffer de até 255 bytes na descompressão.
- `fd_entrada` e `fd_saida` (52–53): quatro bytes para cada identificador inteiro devolvido pelo Linux.
- `caminho_saida, 8` (54): ponteiro de 64 bits guardado para remover o destino se surgir um erro.
- `.section .text` (56): região do código executável.

## 3. Linhas 57–70: argumentos e escolha de modo

- `_start:` (57): rótulo, isto é, endereço para o qual o *linker* aponta a entrada.
- `mov rbp, rsp` (58): copia o topo da pilha inicial para `RBP` e usa a pilha como referência estável.
- `cmp qword ptr [rbp], 4` (59): `argc` no início da pilha vale 4: nome do programa, `c`/`d`, entrada e saída. `qword ptr` deixa explícito que lê 8 bytes.
- `jne erro_uso` (60): se `argc` for diferente de 4, desvia para o erro. `CMP` altera as flags; `JNE` consulta `ZF=0`.
- `mov rsi, [rbp+16]` (62): pega ponteiro para `argv[1]`. `argv[0]` está em `[rbp+8]`.
- `mov r12b, [rsi]` (63): salva o primeiro byte do modo em `R12B`, preservado pelas syscalls usadas.
- `cmp`, `je`, `jne` (64–67): aceita `c` ou `d`; rejeita inclusive o argumento vazio antes de acessar o próximo byte.
- `cmp byte ptr [rsi+1], 0` (69) e `jne` (70): depois de confirmar o primeiro byte, exigem o terminador; rejeitam, por exemplo, `cc`.

**Pergunta possível:** por que `[rbp+16]`? Na pilha de um processo Linux x86-64 recém-iniciado temos `argc` (8 bytes), ponteiro `argv[0]` (mais 8) e então ponteiro `argv[1]`.

## 4. Linhas 72–96: abertura dos arquivos

- `mov eax, OPEN` (73): carrega o número da syscall `open` em `RAX` (escrever em `EAX` zera a metade alta de `RAX`).
- `mov rdi, [rbp+24]` (74): ponteiro para o nome do arquivo de entrada (argv[2]); `open` recebe caminho em `RDI`.
- `xor esi, esi` (75): zera `RSI`, equivalente a `O_RDONLY=0`. `xor edx, edx` (76) zera o terceiro argumento, que não é usado nessa abertura.
- `syscall` (77): faz a chamada ao kernel; o retorno vai para `RAX` (descritor >=0 ou erro negativo).
- `test rax,rax` + `js` (78–79): verifica se o retorno é negativo sem modificá-lo; um erro desvia para `erro_arquivo`.
- `mov [rip+fd_entrada],eax` (80): salva o número do descritor em memória. `RIP` é o ponteiro da instrução atual; o endereçamento é relativo ao código e funciona em executáveis vinculados da forma usada aqui.
- A abertura da saída (83–91) funciona de maneira semelhante, mas exige `FLAGS_SAIDA=193` e passa `PERMISSOES=0644` para a criação. Também guarda um ponteiro do caminho para eventual limpeza.
- `cmp r12b,'c'`, `je compactar`, `jmp descompactar` (93–95): despacha o fluxo para um dos algoritmos.

**Pergunta possível:** por que não usar `fopen`? Porque isso exigiria uma função da biblioteca C; aqui usamos diretamente syscalls do Linux.

## 5. Linhas 97–137: compactação RLE

- `lea rsi,[rip+cabecalho]` (99): coloca em `RSI` o **endereço** do cabeçalho, não seus quatro bytes. `LEA` significa *Load Effective Address*.
- `mov edx, TAM_CABECALHO` e `call escrever` (100–101): escreve a assinatura `RLE1`.
- `call ler_byte` (103): lê o primeiro byte. `TEST` e `JZ` (104–105) identificam arquivo vazio (`read` devolve 0) e concluem só com o cabeçalho.
- `mov bl,[rip+byte_lido]` (106): copia o primeiro valor para `BL`, que passa a identificar o grupo em andamento.
- `mov r13b,1` (107): inicia contagem de uma ocorrência.
- `c_loop` (109–119): a cada novo byte, `call ler_byte`; se chegou ao fim, `jz c_fim`; senão `mov al,[...]` pega o valor atual. `cmp al,bl` + `jne c_novo_grupo` decide se a sequência mudou. Se não mudou, `cmp r13b,MAX_CONTAGEM` + `je` evita exceder 255. Caso contrário `inc r13b` e `jmp c_loop` recomeçam o processamento.
- `c_novo_grupo` (121–125): `call gravar_par` grava o grupo anterior; em seguida o byte recém-lido vira o valor do novo grupo (`BL`) com contagem 1. Isso também acontece se o grupo anterior chegou a 255, **mesmo quando o valor é igual**.
- `c_fim` (127–129): grava o último grupo (que não tinha próximo byte para disparar a gravação) e vai ao encerramento.
- `gravar_par` (131–137): coloca `R13B` no primeiro byte de `par` e `BL` no segundo; `LEA RSI` aponta para os dois bytes, `EDX=2` pede sua gravação, `CALL escrever` faz a syscall. `RET` devolve a execução ao ponto logo após a chamada.

**Exemplo passo a passo (entrada `AAAB`):** depois de ler o primeiro A: `BL=A`, `R13B=1`. Lê o segundo A: `R13B=2`. Terceiro A: `R13B=3`. Lê B: `AL != BL` → grava `03 41`; reinicia com `BL=B`, `R13B=1`. `read` retorna 0 → grava `01 42`. Com o cabeçalho, o arquivo contém `52 4c 45 31 03 41 01 42`.

## 6. Linhas 139–180: descompactação RLE

- `xor r13d,r13d` (141): zera o índice do cabeçalho (R13). Ao escrever em `R13D`, a parte alta de `R13` também fica zero.
- `d_cabecalho` (143–153): lê um byte, exige que não seja fim de arquivo, pega o endereço do texto `RLE1` com `LEA RBX`, compara o byte recebido em `AL` com o esperado em `[RBX+R13]`. `JNE` rejeita assinatura errada. `INC R13D` avança índice e `JB` (salto *unsigned below*) continua enquanto índice for menor que 4.
- `d_proximo_par` (155–165): lê a quantidade. Se `read` retornar 0 **nesta posição**, o arquivo acabou corretamente; após salvar em `R13B`, `test r13b,r13b` impede quantidade zero. Lê o valor seguinte; fim de arquivo aqui é erro de par incompleto.
- `movzx ecx,r13b` (167): copia a contagem de 8 bits para `ECX` **preenchendo com zeros** (zero extension); evita lixo nos bits mais altos.
- `lea rdi,[rip+repetidos]` (168): aponta para o começo do buffer de expansão. `mov al,[rip+byte_lido]` (169) guarda o valor que será repetido.
- `d_repetir` (170–174): escreve `AL` na posição apontada por `RDI`, incrementa o ponteiro e decrementa `ECX`; `JNZ` repete até `ECX=0`.
- `lea rsi,...`, `movzx edx,r13b`, `call escrever` (176–178): grava **exatamente a contagem original** de bytes do buffer. `JMP d_proximo_par` tenta ler o próximo par.

**Exemplo (`RLE1 03 41 01 42` em hex):** após verificar o cabeçalho, lê `03` para `R13B`, depois `41` para `AL` (A). Enche o buffer com 3 letras A e escreve 3 bytes. Próximo par `01 42` produz B. O fim de arquivo ocorre na posição correta: antes da contagem de um novo par.

**Por que um buffer de 255 bytes?** O maior valor legal da contagem é 255, então todos os bytes de qualquer par cabem nesse espaço; não há alocação variável.

## 7. Linhas 181–212: leitura e escrita reais

**`ler_byte` (183–191):** `EAX=READ(0)`; `EDI` recebe o descritor; `RSI` recebe o endereço do buffer de um byte; `EDX=1` solicita no máximo um byte; `SYSCALL` faz a leitura. `TEST RAX,RAX` + `JS` detecta erro negativo. `RET` volta a quem chamou, com `RAX=1` (leu) ou `RAX=0` (EOF).

**`escrever` (195–212):** recebe `RSI` como ponteiro dos dados e `RDX` como quantidade desejada. `R8` registra o próximo endereço e `R9`, a quantidade restante. A cada iteração, se `R9=0`, retorna; senão faz `write(fd_saida,R8,R9)`. `RAX` contém bytes efetivamente escritos. `TEST RAX,RAX` + `JLE` trata zero ou retorno negativo como falha. `ADD R8,RAX` avança o ponteiro; `SUB R9,RAX` reduz o trabalho pendente. Isso lida com **gravações parciais** (o kernel pode aceitar menos bytes que os solicitados).

**Pergunta possível:** por que não basta chamar `write` uma única vez? Porque o contrato permite gravar só uma parte dos bytes e devolver quantos foram escritos.

## 8. Linhas 214–272: finalização e erros

- `sucesso` (215–228): fecha descritor de entrada e saída com `close`; verifica o resultado do fechamento da saída; prepara a mensagem de sucesso em `RSI`, tamanho em `EDX`, destino `STDOUT=1` em `EDI` e status 0 em `EBX`. Salta para a rotina comum de mensagem e saída.
- `erro_uso`, `erro_arquivo`, `erro_leitura`, `erro_escrita`, `erro_formato` (230–248): cada rótulo escolhe um texto (`LEA RSI`) e seu comprimento (`MOV EDX,tam_*`). Alguns erros ocorrem antes da criação da saída e não precisam removê-la; outros precisam.
- `erro_com_limpeza` (251–261): antes de fazer outras syscalls, guarda temporariamente `RSI` e `RDX` com `PUSH` (estavam apontando para a mensagem). Fecha a saída e chama `UNLINK` para remover o caminho criado. `POP` recupera mensagem e comprimento.
- `erro_sem_limpeza` (263–265): coloca `STDERR=2` em `EDI` e status de erro 1 em `EBX`.
- `mensagem_e_sair` (267–272): `WRITE` mostra a mensagem (`RDI`=destino, `RSI`=endereço, `RDX`=tamanho); `EXIT` termina o processo com `EBX` como status. O Linux fecha quaisquer descritores ainda abertos quando o processo termina. Em erro de `close` da saída, a limpeza tenta fechá-la novamente; o resultado dessa tentativa é ignorado.

**Cuidado:** o código não é um framework genérico de I/O nem tenta tratar toda interrupção de syscall com nova tentativa. O retorno de `unlink` não é verificado: a remoção da saída parcial é uma tentativa, não uma garantia. Se outro processo alterar o caminho durante a execução, essa limpeza pode atingir o novo objeto naquele caminho; use um diretório controlado. A assinatura não detecta corrupção estruturalmente válida nem truncamento exatamente entre pares.

## 9. Instruções, flags e detalhes que podem ser cobrados

| Instrução | O que você precisa dizer |
|---|---|
| `mov dst, src` | Copia o valor da origem para o destino. |
| `lea dst, [endereco]` | Calcula o endereço efetivo, sem ler o conteúdo daquele endereço. |
| `cmp a,b` | Atualiza flags como se calculasse `a-b`, sem salvar o resultado. |
| `test a,b` | Faz AND lógico para atualizar flags, sem armazenar o resultado. `test x,x` verifica zero/sinal. |
| `xor reg,reg` | Zera um registrador; também altera flags. |
| `je` / `jz` | Saltam se `ZF=1`. Iguais em condição; o contexto torna a intenção mais clara. |
| `jne` / `jnz` | Saltam se `ZF=0`. Iguais em condição. |
| `js` | Salta se `SF=1` (usado após retorno negativo de syscall). |
| `jb` | Salta se `CF=1` numa comparação sem sinal, ou seja, *below*. |
| `jle` | Salta se resultado for menor ou igual com sinal; no código detecta `write <= 0`. |
| `inc` / `dec` | Aumenta ou diminui 1, atualizando flags (exceto CF). |
| `call` / `ret` | Empilha o endereço de retorno e salta / retoma após a chamada. |
| `push` / `pop` | Empilha/desempilha um valor de 64 bits (pilha cresce para endereços menores). |
| `movzx` | Copia um valor menor para registrador maior zerando os bits altos. |
| `syscall` | Transfere controle ao kernel Linux com os argumentos convencionados; altera `RCX` e `R11`, além de retornar em `RAX`. |

**Sobre os registradores:** `RAX` tem 64 bits; `EAX`, 32; `AX`, 16; `AL`, 8. `R13B` são os 8 bits baixos de `R13`. Escrever em `EAX` zera os 32 bits altos de `RAX`; escrever em `AL` só altera 8 bits.

**Sobre pilha vs. memória:** `call gravar_par` empilha endereço de retorno, mas `par` fica em `.bss`, não na pilha. `PUSH` e `POP` guardam temporariamente os registradores em tratamento de erro.

## 10. Perguntas difíceis de professor

1. **RLE é sempre compressão efetiva?** Não. Com poucos bytes repetidos, há 2 bytes para cada byte de entrada, além do cabeçalho; pode crescer.
2. **Por que quantidade máxima 255?** Porque foi escolhido um campo de 8 bits; zero é rejeitado, deixando 255 valores úteis.
3. **O que acontece com 256 letras A?** Dois pares: `FF 41 01 41` após o cabeçalho.
4. **Como sabe onde acaba um par?** O formato usa dois bytes por par, sem delimitador; EOF é válido apenas antes de ler uma nova quantidade.
5. **E se o arquivo tiver byte 0?** É dado binário, não terminador de string; valor zero é permitido. Somente quantidade zero é inválida.
6. **Por que comparar com arquivo de referência?** Um teste simples de compressão + descompressão pode deixar passar erros simétricos; o teste independente verifica o formato externo.
7. **O que é `rip+nome`?** Endereçamento relativo ao contador de instruções. Permite encontrar dados associados ao programa.
8. **Qual a diferença `mov`/`lea`?** `mov reg,[addr]` lê conteúdo; `lea reg,[addr]` calcula endereço.
9. **Qual a complexidade?** Compressão O(n) no número de bytes lidos; descompressão O(m+n) considerando bytes codificados e restaurados; memória extra O(1).
10. **Por que `BL`, `R13B` e `ECX`?** Um mantém o valor corrente, outro a contagem do par, outro o contador do laço que expande bytes.
11. **Por que `call` e não copiar o código?** Reuso de leitura/escrita e retorno, evitando duplicação.
12. **É um padrão oficial de arquivo RLE?** Não. É um formato didático próprio com cabeçalho `RLE1`.
13. **`RLE1` garante integridade?** Não; valida estrutura básica, mas não protege contra toda modificação; faltaria checksum, por exemplo.
14. **O que `O_EXCL` resolve?** Impede sobrescrita acidental da saída e ajuda a proteger a entrada.
15. **O que melhoraria numa versão comercial?** Bufferizar leitura e escrita, lidar com `EINTR`, suporte multiplataforma e formato mais robusto; mas isso aumentaria a complexidade da apresentação.
16. **`x86-64` é a mesma coisa que IA-32 das aulas?** É a extensão de 64 bits da família x86; regras e registradores têm diferenças, e aqui usamos a convenção de syscalls Linux de 64 bits.

## 11. Exercício de defesa (não pule)

Abra `rle.s` e responda **sem olhar o guia**:

- Mostre onde `argc` é verificado e explique de onde vêm os ponteiros `argv`.
- Mostre onde se evita sobrescrever o arquivo de saída.
- Mostre onde o programa faz a contagem de A em `AAAAABBBCC`.
- Mostre como a contagem 255 é tratada.
- Mostre os bytes escritos quando encontra o fim de arquivo.
- Mostre onde valida o cabeçalho.
- Explique por que `JNZ` repete o byte na descompressão.
- Explique exatamente os argumentos passados ao kernel numa syscall `READ` e `WRITE`.
- Mostre como uma escrita parcial é tratada.
- Mostre como um arquivo RLE inválido dispara a limpeza da saída.

Se alguma resposta não sair, volte ao bloco exato. **Seu objetivo é conseguir explicar o fluxo e cada instrução relevante, não decorar as falas.**
