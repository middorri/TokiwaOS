[BITS 16]
[ORG 0x7C00]

KERNEL_OFFSET equ 0x8000
KERNEL_SECTORS equ 16

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti

    mov [boot_drive], dl

    ; Set 80x25 text mode
    mov ax, 0x0003
    int 0x10

    ; Load kernel from disk
    xor ax, ax
    mov es, ax
    mov bx, KERNEL_OFFSET

    mov ah, 0x02
    mov al, KERNEL_SECTORS
    mov ch, 0
    mov cl, 2
    mov dh, 0
    mov dl, [boot_drive]
    int 0x13

    jc disk_error

    ; Jump to kernel
    jmp 0x0000:KERNEL_OFFSET

disk_error:
    mov si, error_msg

.print_error:
    lodsb
    test al, al
    jz .halt

    mov ah, 0x0E
    int 0x10
    jmp .print_error

.halt:
    cli
    hlt
    jmp .halt

boot_drive db 0
error_msg db 'Disk read error!', 0

times 510-($-$$) db 0
dw 0xAA55
