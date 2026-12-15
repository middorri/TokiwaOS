[BITS 16]
[ORG 0x8000]

kernel_start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    cld
    sti

    call clear_screen

    mov si, welcome_msg
    call print

shell:
    mov si, prompt
    call print

    call read_line
    call execute_command

    jmp shell


; -------------------------
; Screen output
; -------------------------

print:
    lodsb
    test al, al
    jz .done

    call putchar
    jmp print

.done:
    ret


putchar:
    mov ah, 0x0E
    mov bh, 0
    mov bl, 0x07
    int 0x10
    ret


newline:
    mov al, 13
    call putchar

    mov al, 10
    call putchar
    ret


clear_screen:
    mov ax, 0x0003
    int 0x10
    ret


; -------------------------
; Keyboard input
; -------------------------

read_line:
    mov di, buffer
    xor cx, cx

.loop:
    xor ah, ah
    int 0x16

    cmp al, 13
    je .done

    cmp al, 8
    je .backspace

    cmp al, 32
    jb .loop

    cmp cx, 78
    jae .loop

    mov [di], al
    inc di
    inc cx

    call putchar
    jmp .loop

.backspace:
    cmp cx, 0
    je .loop

    dec cx
    dec di

    mov al, 8
    call putchar

    mov al, ' '
    call putchar

    mov al, 8
    call putchar

    jmp .loop

.done:
    mov byte [di], 0
    call newline
    ret


; -------------------------
; Command execution
; -------------------------

execute_command:
    mov si, buffer

    ; Empty input
    cmp byte [si], 0
    je .done

    ; help
    mov si, buffer
    mov di, cmd_help
    call strcmp
    je .help

    ; clear
    mov si, buffer
    mov di, cmd_clear
    call strcmp
    je .clear

    ; info
    mov si, buffer
    mov di, cmd_info
    call strcmp
    je .info

    ; halt
    mov si, buffer
    mov di, cmd_halt
    call strcmp
    je .halt

    ; echo
    mov si, buffer
    mov di, cmd_echo
    call starts_with
    je .echo

    ; calc
    mov si, buffer
    mov di, cmd_calc
    call starts_with
    je .calc

    mov si, unknown_msg
    call print
    jmp .done

.help:
    mov si, help_msg
    call print
    jmp .done

.clear:
    call clear_screen
    jmp .done

.info:
    mov si, info_msg
    call print
    jmp .done

.halt:
    cli
    hlt
    jmp .halt

.echo:
    mov si, buffer + 5
    call print
    call newline
    jmp .done

.calc:
    call calculate
    jmp .done

.done:
    ret


; -------------------------
; String comparison
; -------------------------

strcmp:
.loop:
    mov al, [si]
    mov bl, [di]

    cmp al, bl
    jne .different

    test al, al
    jz .equal

    inc si
    inc di
    jmp .loop

.different:
    mov ax, 1
    ret

.equal:
    xor ax, ax
    ret


; Check whether SI starts with the string at DI.
; The prefix must be followed by a space or NUL.

starts_with:
.loop:
    mov al, [di]

    test al, al
    jz .prefix_end

    cmp al, [si]
    jne .different

    inc si
    inc di
    jmp .loop

.prefix_end:
    cmp byte [si], ' '
    je .equal

    cmp byte [si], 0
    je .equal

.different:
    mov ax, 1
    ret

.equal:
    xor ax, ax
    ret


; -------------------------
; Calculator
; Syntax: calc 10 + 5
; Supports + - * /
; -------------------------

calculate:
    mov si, buffer + 5

    ; Skip spaces
    call skip_spaces

    call parse_number
    jc .error

    mov [number1], ax

    call skip_spaces

    mov al, [si]
    mov [operator], al

    cmp al, '+'
    je .operator_ok
    cmp al, '-'
    je .operator_ok
    cmp al, '*'
    je .operator_ok
    cmp al, '/'
    je .operator_ok

    jmp .error

.operator_ok:
    inc si
    call skip_spaces

    call parse_number
    jc .error

    mov [number2], ax

    mov ax, [number1]
    mov bx, [number2]

    cmp byte [operator], '+'
    je .addition

    cmp byte [operator], '-'
    je .subtraction

    cmp byte [operator], '*'
    je .multiplication

    cmp byte [operator], '/'
    je .division

.error:
    mov si, calc_error
    call print
    ret

.addition:
    add ax, bx
    jmp .result

.subtraction:
    cmp ax, bx
    jb .error

    sub ax, bx
    jmp .result

.multiplication:
    mul bx
    cmp dx, 0
    jne .error
    jmp .result

.division:
    cmp bx, 0
    je .error

    xor dx, dx
    div bx

.result:
    call print_number
    call newline
    ret


skip_spaces:
.loop:
    cmp byte [si], ' '
    jne .done

    inc si
    jmp .loop

.done:
    ret


parse_number:
    xor ax, ax
    xor cx, cx

.loop:
    mov bl, [si]

    cmp bl, '0'
    jb .done

    cmp bl, '9'
    ja .done

    sub bl, '0'

    ; AX = AX * 10
    mov dx, 10
    mul dx

    test dx, dx
    jnz .error

    xor bh, bh
    add ax, bx

    jc .error

    inc si
    inc cx
    jmp .loop

.done:
    cmp cx, 0
    je .error

    clc
    ret

.error:
    stc
    ret


; -------------------------
; Print unsigned number
; -------------------------

print_number:
    mov bx, 10
    xor cx, cx

    cmp ax, 0
    jne .convert

    mov al, '0'
    call putchar
    ret

.convert:
    xor dx, dx
    div bx

    push dx
    inc cx

    test ax, ax
    jnz .convert

.print:
    pop dx
    mov al, dl
    add al, '0'
    call putchar

    loop .print
    ret


; -------------------------
; Data
; -------------------------

welcome_msg db '-----------------------------',13,10
            db '          TOKIWA OS',13,10
            db '-----------------------------',13,10
            db 'Type help for commands.',13,10,13,10,0

prompt      db 'tokiwa> ',0

cmd_help    db 'help',0
cmd_clear   db 'clear',0
cmd_info    db 'info',0
cmd_halt    db 'halt',0
cmd_echo    db 'echo',0
cmd_calc    db 'calc',0

help_msg    db 'Commands:',13,10
            db '  help        Show commands',13,10
            db '  clear       Clear screen',13,10
            db '  info        OS information',13,10
            db '  echo TEXT   Print text',13,10
            db '  calc A + B  Calculate',13,10
            db '  halt        Stop CPU',13,10,0

info_msg    db 'Tokiwa OS',13,10
            db 'Architecture: x86',13,10
            db 'Execution mode: 16-bit real mode',13,10
            db 'Interface: BIOS text mode',13,10,0

unknown_msg db 'Unknown command. Type help.',13,10,0
calc_error  db 'Invalid calculation.',13,10,0

operator    db 0
number1     dw 0
number2     dw 0

buffer      times 80 db 0
