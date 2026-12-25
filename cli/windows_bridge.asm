// Position-independent SysV core. The PE wrapper appends relative Win64
// entry offsets immediately after this section, in the order below.
region text, align=16
alloc_rw:
	mov eax, 0
	jmp _invoke_windows
free:
	mov eax, 1
	jmp _invoke_windows
remap:
	mov eax, 2
	jmp _invoke_windows
jit_alloc:
	mov eax, 3
	jmp _invoke_windows
jit_write_begin:
	mov eax, 4
	jmp _invoke_windows
jit_seal:
	mov eax, 5
	jmp _invoke_windows
jit_free:
	mov eax, 6
	jmp _invoke_windows
clock_monotonic_ns:
	mov eax, 7
	jmp _invoke_windows
clock_realtime_ns:
	mov eax, 8
	jmp _invoke_windows
open_ro:
	mov eax, 9
	jmp _invoke_windows
close:
	mov eax, 10
	jmp _invoke_windows
write_file_all:
	mov eax, 11
	jmp _invoke_windows
read:
	mov eax, 12
	jmp _invoke_windows
write_all:
	mov eax, 13
	jmp _invoke_windows
isatty:
	mov eax, 14
	jmp _invoke_windows
fill_bytes:
	mov eax, 15
	jmp _invoke_windows
dispatch:
	mov eax, 16
	jmp _invoke_windows
send_all:
	mov eax, 18
	jmp _invoke_windows
recv_some:
	mov eax, 19
// Host entries accept at most four integer arguments.
_invoke_windows:
	mov r9, rcx
	mov r8, rdx
	mov rdx, rsi
	mov rcx, rdi
	lea r11, [rel targets]
	add r11, [r11 + rax * 8]
	sub rsp, 40
	call r11
	add rsp, 40
	ret
	align 16
targets:
end
