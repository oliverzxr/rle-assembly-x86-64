# UFAL - Organizacao e Arquitetura de Computadores
# Projeto 03: Compactador RLE em Assembly x86-64 (Linux)
# Sintaxe Intel (GNU assembler: as). Sem libc, printf ou scanf.
# Convenção Linux x86-64: RAX=número da syscall; RDI,RSI,RDX=argumentos.
# O resultado é devolvido em RAX. SYS_READ retorna 0 no fim do arquivo.
#
# Formato RLE1: 4 bytes "RLE1" + pares [quantidade, valor].
# Cada quantidade vai de 1 a 255. Exemplo: AAAAABBBCC
# 52 4C 45 31 05 41 03 42 02 43 (hexadecimal)
#
# Uso: ./rle c entrada.txt saida.rle
#      ./rle d entrada.rle saida.txt

.intel_syntax noprefix
.global _start

.equ READ,    0
.equ WRITE,   1
.equ OPEN,    2
.equ CLOSE,   3
.equ UNLINK, 87
.equ EXIT,   60

# Flags de abertura Linux: 1 | 64 | 128 = 193 (criação exclusiva).
.equ O_WRONLY, 1
.equ O_CREAT,  64
.equ O_EXCL, 128
.equ FLAGS_SAIDA, O_WRONLY | O_CREAT | O_EXCL
.equ PERMISSOES, 0644        # Octal: rw-r--r--
.equ MAX_CONTAGEM, 255        # Um único byte representa 0..255; 0 é inválido.
.equ TAM_CABECALHO, 4

.section .rodata
cabecalho: .ascii "RLE1"
msg_uso: .ascii "Uso: ./rle c entrada.txt saida.rle\n     ./rle d entrada.rle saida.txt\n"
.set tam_uso, . - msg_uso
msg_arquivo: .ascii "Erro: nao foi possivel abrir a entrada ou criar a saida (ela ja existe?).\n"
.set tam_arquivo, . - msg_arquivo
msg_leitura: .ascii "Erro: falha de leitura.\n"
.set tam_leitura, . - msg_leitura
msg_escrita: .ascii "Erro: falha de escrita.\n"
.set tam_escrita, . - msg_escrita
msg_formato: .ascii "Erro: arquivo RLE invalido ou incompleto.\n"
.set tam_formato, . - msg_formato
msg_ok: .ascii "Concluido com sucesso!\n"
.set tam_ok, . - msg_ok

.section .bss
.lcomm byte_lido, 1            # Ultimo byte vindo do arquivo
.lcomm par, 2                  # [quantidade, valor] da compressao
.lcomm repetidos, MAX_CONTAGEM         # Expansao de um par na descompressao
.lcomm fd_entrada, 4
.lcomm fd_saida, 4
.lcomm caminho_saida, 8

.section .text
_start:
    mov rbp, rsp              # Pilha inicial: argc e ponteiros argv[0..3]
    cmp qword ptr [rbp], 4     # Programa + modo + entrada + saida
    jne erro_uso

    mov rsi, [rbp + 16]        # argv[1], modo c ou d
    mov r12b, [rsi]
    cmp r12b, 'c'
    je validar_modo
    cmp r12b, 'd'
    jne erro_uso
validar_modo:
    cmp byte ptr [rsi + 1], 0
    jne erro_uso

abrir_arquivos:
    mov eax, OPEN
    mov rdi, [rbp + 24]        # argv[2], arquivo de entrada
    xor esi, esi              # O_RDONLY
    xor edx, edx
    syscall
    test rax, rax
    js erro_arquivo
    mov [rip + fd_entrada], eax

    # Saida SEM sobrescrever arquivos existentes: evita perder a entrada.
    mov rdi, [rbp + 32]        # argv[3], arquivo de saida
    mov [rip + caminho_saida], rdi
    mov eax, OPEN
    mov esi, FLAGS_SAIDA
    mov edx, PERMISSOES
    syscall
    test rax, rax
    js erro_arquivo
    mov [rip + fd_saida], eax

    cmp r12b, 'c'
    je compactar
    jmp descompactar

# ======================== COMPACTACAO ========================
compactar:
    lea rsi, [rip + cabecalho]
    mov edx, TAM_CABECALHO
    call escrever              # Identificador "RLE1"

    call ler_byte
    test rax, rax
    jz sucesso                 # Arquivo vazio: so o cabecalho
    mov bl, [rip + byte_lido]  # BL = byte da sequencia atual
    mov r13b, 1                # R13B = quantidade atual

c_loop:
    call ler_byte
    test rax, rax
    jz c_fim
    mov al, [rip + byte_lido]
    cmp al, bl                 # Mudou o byte?
    jne c_novo_grupo
    cmp r13b, MAX_CONTAGEM              # A quantidade cabe em um byte?
    je c_novo_grupo
    inc r13b
    jmp c_loop

c_novo_grupo:
    call gravar_par            # Salva o grupo anterior
    mov bl, [rip + byte_lido]
    mov r13b, 1
    jmp c_loop

c_fim:
    call gravar_par            # Nao perder o ultimo grupo
    jmp sucesso

gravar_par:
    mov [rip + par], r13b
    mov [rip + par + 1], bl
    lea rsi, [rip + par]
    mov edx, 2
    call escrever
    ret

# ======================= DESCOMPRESSAO =======================
descompactar:
    xor r13d, r13d            # Indice de 0 ate 3 no cabecalho

d_cabecalho:
    call ler_byte
    test rax, rax
    jz erro_formato
    lea rbx, [rip + cabecalho]
    mov al, [rip + byte_lido]
    cmp al, [rbx + r13]        # Verifica "RLE1" byte a byte
    jne erro_formato
    inc r13d
    cmp r13d, TAM_CABECALHO
    jb d_cabecalho

d_proximo_par:
    call ler_byte             # Primeiro byte do par: quantidade
    test rax, rax
    jz sucesso                 # Fim exato entre dois pares
    mov r13b, [rip + byte_lido]
    test r13b, r13b
    jz erro_formato            # Quantidade 0 e invalida

    call ler_byte             # Segundo byte do par: valor
    test rax, rax
    jz erro_formato            # Par incompleto

    movzx ecx, r13b
    lea rdi, [rip + repetidos]
    mov al, [rip + byte_lido]
d_repetir:
    mov [rdi], al              # Repete o byte na memoria
    inc rdi
    dec ecx
    jnz d_repetir

    lea rsi, [rip + repetidos]
    movzx edx, r13b
    call escrever              # Grava os bytes recuperados
    jmp d_proximo_par

# ======================= ENTRADA / SAIDA ======================
# Le exatamente 1 byte: RAX=1 (lido) ou RAX=0 (EOF).
ler_byte:
    mov eax, READ
    mov edi, [rip + fd_entrada]
    lea rsi, [rip + byte_lido]
    mov edx, 1
    syscall
    test rax, rax
    js erro_leitura
    ret

# Escreve RDX bytes a partir do endereco RSI.
# Repete WRITE se o sistema gravar apenas uma parte dos bytes.
escrever:
    mov r8, rsi               # Próximo endereço a escrever
    mov r9, rdx               # Bytes que ainda faltam
escrever_loop:
    test r9, r9
    jz escrever_fim
    mov eax, WRITE
    mov edi, [rip + fd_saida]
    mov rsi, r8
    mov rdx, r9
    syscall
    test rax, rax
    jle erro_escrita
    add r8, rax
    sub r9, rax
    jmp escrever_loop
escrever_fim:
    ret

# ===================== FIM E TRATAMENTO DE ERROS =====================
sucesso:
    mov eax, CLOSE
    mov edi, [rip + fd_entrada]
    syscall
    mov eax, CLOSE
    mov edi, [rip + fd_saida]
    syscall
    test rax, rax
    js erro_escrita            # Ex.: erro de gravacao tardio
    lea rsi, [rip + msg_ok]
    mov edx, tam_ok
    mov edi, 1                 # stdout
    xor ebx, ebx              # status 0
    jmp mensagem_e_sair

erro_uso:
    lea rsi, [rip + msg_uso]
    mov edx, tam_uso
    jmp erro_sem_limpeza
erro_arquivo:
    lea rsi, [rip + msg_arquivo]
    mov edx, tam_arquivo
    jmp erro_sem_limpeza
erro_leitura:
    lea rsi, [rip + msg_leitura]
    mov edx, tam_leitura
    jmp erro_com_limpeza
erro_escrita:
    lea rsi, [rip + msg_escrita]
    mov edx, tam_escrita
    jmp erro_com_limpeza
erro_formato:
    lea rsi, [rip + msg_formato]
    mov edx, tam_formato

# Se houve erro depois da abertura, apaga a saida incompleta.
erro_com_limpeza:
    push rsi
    push rdx
    mov eax, CLOSE
    mov edi, [rip + fd_saida]
    syscall
    mov eax, UNLINK
    mov rdi, [rip + caminho_saida]
    syscall
    pop rdx
    pop rsi

erro_sem_limpeza:
    mov edi, 2                 # stderr
    mov ebx, 1                # status de erro

mensagem_e_sair:
    mov eax, WRITE
    syscall                    # RSI=texto, RDX=tamanho, RDI=destino
    mov eax, EXIT
    mov edi, ebx
    syscall
