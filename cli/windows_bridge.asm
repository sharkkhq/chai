// Position-independent SysV core. The PE wrapper appends relative Win64
// entry offsets immediately after this section, in the order below.
contract alloc_rw
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract free
	inputs abi.arg0, abi.arg1
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract remap
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract jit_alloc
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract jit_write_begin
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract jit_seal
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract jit_free
	inputs abi.arg0, abi.arg1
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract clock_monotonic_ns
	inputs none
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract clock_realtime_ns
	inputs none
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract open_ro
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract close
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract write_file_all
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract read
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract write_all
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract isatty
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract fill_bytes
	inputs abi.arg0, abi.arg1
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract dispatch
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract send_all
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract recv_some
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end

contract _invoke0
	inputs rax
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract _host0 // advise:abi win64_x64
	callback
	inputs none
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end

contract _invoke1
	inputs rax, abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract _host1 // advise:abi win64_x64
	callback
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end

contract _invoke2
	inputs rax, abi.arg0, abi.arg1
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract _host2 // advise:abi win64_x64
	callback
	inputs abi.arg0, abi.arg1
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end

contract _invoke3
	inputs rax, abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract _host3 // advise:abi win64_x64
	callback
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end

region text, align=16
alloc_rw:
	xor eax, eax
	jmp _invoke1
free:
	mov eax, 1
	jmp _invoke2
remap:
	mov eax, 2
	jmp _invoke3
jit_alloc:
	mov eax, 3
	jmp _invoke1
jit_write_begin:
	mov eax, 4
	jmp _invoke3
jit_seal:
	mov eax, 5
	jmp _invoke3
jit_free:
	mov eax, 6
	jmp _invoke2
clock_monotonic_ns:
	mov eax, 7
	jmp _invoke0
clock_realtime_ns:
	mov eax, 8
	jmp _invoke0
open_ro:
	mov eax, 9
	jmp _invoke1
close:
	mov eax, 10
	jmp _invoke1
write_file_all:
	mov eax, 11
	jmp _invoke3
read:
	mov eax, 12
	jmp _invoke3
write_all:
	mov eax, 13
	jmp _invoke3
isatty:
	mov eax, 14
	jmp _invoke1
fill_bytes:
	mov eax, 15
	jmp _invoke2
dispatch:
	mov eax, 16
	jmp _invoke3
send_all:
	mov eax, 18
	jmp _invoke3
recv_some:
	mov eax, 19
	jmp _invoke3

_invoke0:
	lea r11, [rel targets]
	add r11, [r11 + rax * 8]
	sub rsp, 40
	call r11 // advise:contract _host0
	add rsp, 40
	ret

_invoke1:
	mov rcx, rdi
	lea r11, [rel targets]
	add r11, [r11 + rax * 8]
	sub rsp, 40
	call r11 // advise:contract _host1
	add rsp, 40
	ret

_invoke2:
	mov rdx, rsi
	mov rcx, rdi
	lea r11, [rel targets]
	add r11, [r11 + rax * 8]
	sub rsp, 40
	call r11 // advise:contract _host2
	add rsp, 40
	ret

_invoke3:
	mov r8, rdx
	mov rdx, rsi
	mov rcx, rdi
	lea r11, [rel targets]
	add r11, [r11 + rax * 8]
	sub rsp, 40
	call r11 // advise:contract _host3
	add rsp, 40
	ret
	align 16
targets:
end
