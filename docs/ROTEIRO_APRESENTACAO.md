# Roteiro: apresentação do compactador RLE (5–6 minutos)

O objetivo é **demonstrar domínio** do assunto, que é o critério de avaliação descrito pelo professor. Os seis slides opcionais de `apresentacao.html` dão apoio visual (funcionam offline), mas a apresentação também pode usar só o código e o terminal.

## 0:00–0:45 — O problema

> "Eu escolhi o projeto 03, que é um compactador de texto com o algoritmo RLE, em Assembly x86-64. A ideia é simples: quando um mesmo byte aparece várias vezes seguidas, em vez de guardar cada ocorrência, eu guardo a quantidade e o próprio byte. O programa também descompacta e recupera o arquivo original."

Use o slide 1 e depois o arquivo `exemplos/exemplo_curto.txt`, que contém `AAAAABBBCC`.

## 0:45–1:30 — Como o RLE funciona

No slide 2, mostre:

```text
AAAAABBBCC  →  (5,A) (3,B) (2,C)
             →  5A3B2C (representacao para humanos)
```

> "O arquivo real é binário. Os quatro bytes iniciais identificam o formato como RLE1 e depois cada grupo ocupa dois bytes. Isso evita ambiguidades com textos que já têm números. Como a quantidade usa um byte, o máximo por grupo é 255."

## 1:30–3:00 — Demonstração ao vivo

Use os slides 3–4 para falar do formato e do fluxo. Em seguida, no terminal **Ubuntu/WSL**, dentro da pasta do projeto:

```bash
make
bash demonstracao.sh
```

O script exibe o exemplo pequeno em hexadecimal, demonstra uma compressão com ganho real, recupera o conteúdo e executa `cmp` para conferir que os arquivos são iguais. Se o professor quiser, mostre manualmente:

```bash
./rle c exemplos/entrada.txt teste.rle
./rle d teste.rle restaurado.txt
cmp exemplos/entrada.txt restaurado.txt && echo "identicos"
wc -c exemplos/entrada.txt teste.rle restaurado.txt
```

**Atenção:** a saída não pode existir previamente; para repetir manualmente, escolha novos nomes, como `teste2.rle` e `restaurado2.txt`.

## 3:00–4:45 — Código que comprova domínio

O slide 5 resume a lógica; abra `rle.s` e aponte, nesta ordem:

1. **`_start`** — valida o modo e abre os arquivos com as syscalls do Linux.
2. **`c_loop`** — `CMP` e `JNE` verificam se o byte mudou; `INC` aumenta a contagem; ao chegar em 255, cria um novo grupo.
3. **`gravar_par`** — coloca quantidade/valor em dois bytes e chama `escrever`.
4. **`d_repetir`** — o `DEC ECX` e `JNZ` repetem o valor até recuperar a sequência original.
5. **`ler_byte` e `escrever`** — fazem E/S usando `READ` e `WRITE`, sem biblioteca C.

> "A diferença entre compactar e descompactar está em agrupar valores repetidos ou expandir a quantidade de cada grupo. Para fazer isso em Assembly, usei registradores, comparações, saltos, memória e chamadas de sistema, que são justamente conceitos vistos na disciplina."

## 4:45–5:30 — Resultados e limitações

> "Testei o programa com texto, arquivos vazios, bytes binários e sequências com mais de 255 repetições. Nos testes de ida e volta, os conteúdos foram recuperados exatamente. Só que RLE não diminui todo arquivo: se os bytes forem muito diferentes, a representação pode ficar maior. Minha prioridade foi ter uma implementação funcional e fácil de acompanhar, por isso a leitura é feita byte a byte."

Use o slide 6 para mostrar os números do exemplo testado (1.163 → 68 → 1.163 bytes). Encerre com: **"É isso, professor. Posso mostrar qualquer parte do código ou repetir algum teste."**

## Se vierem perguntas

- **Por que 255?** Um byte de contagem tem 256 valores possíveis; usamos 1 a 255 e rejeitamos 0.
- **Por que o arquivo começa com RLE1?** É uma assinatura para identificar o formato.
- **O conteúdo é perdido?** Não: todos os bytes são reconstruídos a partir dos pares, dentro das entradas válidas.
- **Qual o custo?** Processamento algorítmico linear em relação aos bytes lidos/escritos, memória auxiliar fixa.
- **Por que não usar NASM?** `as` também aceita sintaxe Intel com `.intel_syntax noprefix`; ambos montam código x86.
- **Por que Linux/WSL?** Usamos a interface de chamadas de sistema do Linux, não a API do Windows.

## Checklist do dia

- [ ] Envio e apresentação individual confirmados com o professor.
- [ ] Nome/matrícula no `README.md`.
- [ ] Ubuntu/WSL e `make` funcionando.
- [ ] `make test` aprovando no computador que vai ser usado.
- [ ] `bash demonstracao.sh` executado antes de entrar na sala.
- [ ] Conheço os cinco rótulos do código acima, sem depender de ler um texto decorado.

## Perguntas para explicar o código ao vivo

- **Como o modo chega ao programa?** Em `_start`, a pilha inicial contém `argc` e os ponteiros de `argv`; o código exige quatro argumentos contando o nome do programa e aceita somente `c` ou `d` seguido de byte zero.
- **O que acontece ao ler o 256º byte igual?** Quando `R13B` já vale 255, o código grava o par anterior e inicia outro com contagem 1. Não incrementa o contador além de 255.
- **Por que `movzx` na descompressão?** Copia a contagem de 8 bits para `ECX` ou `EDX` e zera os bits superiores, evitando que resíduos participem da contagem ou do tamanho de escrita.
- **Como funcionam `call` e `ret`?** `call` guarda o endereço de retorno na pilha e desvia; `ret` retira esse endereço e retoma a execução. `gravar_par` usa `escrever` para evitar duplicação.
- **Quais registradores usa uma syscall?** `RAX` indica a operação e recebe o retorno; nos casos de leitura e escrita, `RDI` é o descritor, `RSI` o endereço e `RDX` o tamanho. `syscall` altera `RCX` e `R11`.
- **E se `write` gravar apenas parte?** `escrever` avança o endereço em `R8`, reduz os bytes restantes em `R9` e chama `write` novamente. Retorno zero ou negativo é erro; `EINTR` não é repetido.
- **O cabeçalho comprova a integridade?** Não. Ele e as contagens verificam parte da estrutura; uma alteração que mantenha pares válidos, inclusive um corte entre pares, pode não ser detectada.
- **O que garante a comparação no teste?** Para cada entrada testada, compara o resultado recuperado byte a byte com o original e compara a saída compactada com um codificador independente. Não prova comportamento para toda entrada possível.
- **A saída parcial sempre desaparece em caso de erro?** O programa tenta removê-la com `unlink`, mas não verifica o retorno. A limpeza pressupõe que ninguém altere o caminho durante a execução.

A execução de CI de 28/11 confirmou os resultados acima em Linux x86-64. Repita `make test` e `make demo` no computador da apresentação; o CI não substitui esse ensaio.
