.intel_syntax noprefix
.section .text

/* Build-time policy.  Override with GNU as --defsym NAME=value. */
.ifndef MIN_ALLOCATION_SIZE
.set MIN_ALLOCATION_SIZE, 0x400000
.endif
.ifndef MAX_ALLOCATION_SIZE
.set MAX_ALLOCATION_SIZE, 0x2000000
.endif
.ifndef LOCAL_SEGMENT_ID
.set LOCAL_SEGMENT_ID, 1
.endif
.ifndef LOCAL_SEGMENT_MASK
.set LOCAL_SEGMENT_MASK, 0x1
.endif
.ifndef SOURCE_SEGMENT_MASK
.set SOURCE_SEGMENT_MASK, 0x4
.endif

/* Prefer the CPU-visible local segment for large display allocations that the
 * legacy KMD originally restricts to the aperture segment.  The original
 * segment stays in the supported masks as a fallback. */
.org 0x000
.global create_allocation_wrapper
create_allocation_wrapper:
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    push r14
    push r15
    sub rsp, 0x20
    mov rbx, rcx
    mov rsi, rdx
    .byte 0xe8
    .long 0x43524541
    mov r12d, eax
    test eax, eax
    js 9f

    mov r13d, dword ptr [rsi + 0x0c]
    mov r14, qword ptr [rsi + 0x10]
    test r14, r14
    je 9f
    test r13d, r13d
    je 9f
    cmp r13d, 0x40
    jbe 1f
    mov r13d, 0x40
1:
    xor r15d, r15d
2:
    mov rdi, r15
    imul rdi, rdi, 0x58
    add rdi, r14

    mov rax, qword ptr [rdi + 0x10]
    cmp rax, MIN_ALLOCATION_SIZE
    jb 8f
    cmp rax, MAX_ALLOCATION_SIZE
    ja 8f
    test dword ptr [rdi + 0x28], SOURCE_SEGMENT_MASK
    jz 8f
    test dword ptr [rdi + 0x2c], SOURCE_SEGMENT_MASK
    jz 8f

    mov eax, 1
    lock xadd qword ptr [rip + capture_create_count], rax
    mov rcx, rax
    and eax, 0x0f
    shl rax, 8
    lea rdx, [rip + capture_records]
    add rdx, rax
    inc rcx
    mov qword ptr [rdx + 0x00], rcx
    mov dword ptr [rdx + 0x08], r12d
    mov dword ptr [rdx + 0x0c], r13d
    mov qword ptr [rdx + 0x10], rsi
    mov qword ptr [rdx + 0x18], r14
    mov dword ptr [rdx + 0x20], r15d
    mov rax, qword ptr [rsi + 0x00]
    mov qword ptr [rdx + 0x28], rax
    mov eax, dword ptr [rsi + 0x08]
    mov dword ptr [rdx + 0x30], eax
    mov rax, qword ptr [rsi + 0x18]
    mov qword ptr [rdx + 0x38], rax

    mov r8, rdi
    lea r9, [rdx + 0x40]
    mov r10d, 0x0b
3:
    mov r11, qword ptr [r8]
    mov qword ptr [r9], r11
    add r8, 8
    add r9, 8
    dec r10d
    jne 3b

    mov dword ptr [rdi + 0x24], LOCAL_SEGMENT_ID
    or dword ptr [rdi + 0x28], LOCAL_SEGMENT_MASK
    or dword ptr [rdi + 0x2c], LOCAL_SEGMENT_MASK
    mov eax, dword ptr [rdi + 0x24]
    mov dword ptr [rdx + 0x98], eax
    mov eax, dword ptr [rdi + 0x28]
    mov dword ptr [rdx + 0x9c], eax
    mov eax, dword ptr [rdi + 0x2c]
    mov dword ptr [rdx + 0xa0], eax
    mov dword ptr [rdx + 0xa4], 1
8:
    inc r15d
    cmp r15d, r13d
    jb 2b
9:
    mov eax, r12d
    add rsp, 0x20
    pop r15
    pop r14
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    ret

/* Passive telemetry retained from the proved build.  No public reader or
 * kernel-memory capture driver is installed by this project. */
.org 0x200
.global setvidpn_capture_wrapper
setvidpn_capture_wrapper:
    mov r8, rdx
    lea r9, [rip + capture_last_set_raw]
    mov r10d, 0x48
4:
    mov r11, qword ptr [r8]
    mov qword ptr [r9], r11
    add r8, 8
    add r9, 8
    dec r10d
    jne 4b
    inc qword ptr [rip + capture_set_count]
    .byte 0xe9
    .long 0x5345544a

.org 0x400
.global capture_header
capture_header:
    .ascii "W7AE0001"
    .long 1
    .long 0x2000
capture_create_count:
    .quad 0
capture_set_count:
    .quad 0
    .quad 0
    .quad 0

.org 0x600
capture_records:
    .zero 0x1000
.org 0x1800
capture_last_set_raw:
    .zero 0x240
.org 0x2000
