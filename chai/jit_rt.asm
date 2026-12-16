// chai/jit_rt.asm — 6-ABI Contract-Proven W^X JIT Bridge & Invocation Trampoline
// Targets: sysv_x64, win64_x64, darwin_x64, aapcs64, win64_a64, darwin_a64.
// Emits 0 bytes on import (`region text`).

module_version 1, 0, 0

// hydro: function jit_arch_id(): u32
// hydro: function jit_abi_is_win64(): u32
// hydro: function jit_host_alloc(fn_ptr: u64, size: u64): *u8
// hydro: function jit_host_write_begin(fn_ptr: u64, ptr: *u8, size: u64): i64
// hydro: function jit_host_seal(fn_ptr: u64, ptr: *u8, size: u64): i64
// hydro: function jit_host_free(fn_ptr: u64, ptr: *u8, size: u64): i64
// hydro: function jit_invoke(code_ptr: u64, vm: *u8, base_ptr: *u64, consts_ptr: *u64, entry_pc: u64): (i64, u64)

contract _jcb1
	callback
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract _jcb2
	callback
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract _jentry_cb
	callback
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract jit_arch_id
	inputs    none
	outputs   abi.ret0
	clobbers  abi.ret0
	stack_max 0
	stack_net 0
end

contract jit_abi_is_win64
	inputs    none
	outputs   abi.ret0
	clobbers  abi.ret0
	stack_max 0
	stack_net 0
end

contract jit_host_alloc
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract jit_host_write_begin
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract jit_host_seal
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract jit_host_free
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

if_abi win64_x64
	contract jit_invoke
		inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
		outputs   abi.ret0, abi.ret1
		clobbers  abi.volatile_gp, flags
		stack_net 0
	end
else
	contract jit_invoke
		inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3, abi.arg4
		outputs   abi.ret0, abi.ret1
		clobbers  abi.volatile_gp, flags
		stack_net 0
	end
end

region text, align=16

align 4
jit_arch_id:
if_arch aarch64
	do
		let r0 @ abi.ret0
		r0 = 1
		ret
	end
elseif_arch x86
	do
		let r0 @ abi.ret0
		r0 = 2
		ret
	end
end

align 4
jit_abi_is_win64:
if_abi win64_x64
	do
		let r0 @ abi.ret0
		r0 = 1
		ret
	end
else
	do
		let r0 @ abi.ret0
		r0 = 0
		ret
	end
end

align 4
jit_host_alloc:
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		if a0 == 0 then
			r0 = 0
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			invoke_ind @fn // advise:contract _jcb1
		end
		ret
	end

align 4
jit_host_write_begin:
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, r0 @ abi.ret0
		if a0 == 0 then
			r0 = -1
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			a1 := a2
			invoke_ind @fn // advise:contract _jcb2
		end
		ret
	end

align 4
jit_host_seal:
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, r0 @ abi.ret0
		if a0 == 0 then
			r0 = -1
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			a1 := a2
			invoke_ind @fn // advise:contract _jcb2
		end
		ret
	end

align 4
jit_host_free:
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, r0 @ abi.ret0
		if a0 == 0 then
			r0 = 0
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			a1 := a2
			invoke_ind @fn // advise:contract _jcb2
		end
		ret
	end

align 4
jit_invoke:
if_abi win64_x64
	mov r10, rcx
	mov r11, [rsp + 40]
	mov rcx, rdx
	mov rdx, r8
	mov r8, r9
	mov r9, r11
	sub rsp, 40
	call r10 // advise:contract _jentry_cb
	add rsp, 40
	ret
else
	do
		let fn @ abi.t0
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			a1 := a2
			a2 := a3
			a3 := a4
			invoke_ind @fn // advise:contract _jentry_cb
		end
		ret
	end
end
end
