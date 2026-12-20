// chai/rt.asm — Minimal Portable 6-ABI Runtime Bridge (0 bytes on import)
// Provides:
//   - Indirect callback trampolines (<=4 GP args, portable across all 6 ABIs)
//   - Exact hardware 128-bit signed multiply overflow check for i48 (`i48_mul_checked`)
//   - IEEE-754 f64 arithmetic, conversions, comparisons (via portable Sapphire FP intrinsics),
//     and std/math/float64.asm wrappers (clobbering only ABI-volatile registers)

module_version 1, 0, 0

import "std/math/float64.asm" as mf
import "std/scan.asm" as scan

// hydro: function call1(fn_ptr: u64, a: u64): u64
// hydro: function call2(fn_ptr: u64, a: u64, b: u64): u64
// hydro: function call2_ret2(fn_ptr: u64, a: u64, b: u64): (u64, u64)
// hydro: function call3(fn_ptr: u64, a: u64, b: u64, c: u64): u64
// hydro: function call3_ret2(fn_ptr: u64, a: u64, b: u64, c: u64): (u64, u64)
// hydro: function call4(fn_ptr: u64, a: u64, b: u64, c: u64, d: u64): u64
// hydro: function simd_find_byte(ptr: *const u8, len: usize, b0: u8): (usize, bool)
// hydro: function simd_find_mem(hay: *const u8, hay_len: usize, nd_ptr: *const u8, nd_len: usize): (usize, bool)
// hydro: function simd_count_mem(hay: *const u8, hay_len: usize, nd_ptr: *const u8, nd_len: usize): usize
// hydro: function i48_mul_checked(a: i64, b: i64): (i64, u64)
// hydro: function f64_add(a: u64, b: u64): u64
// hydro: function f64_sub(a: u64, b: u64): u64
// hydro: function f64_mul(a: u64, b: u64): u64
// hydro: function f64_div(a: u64, b: u64): u64
// hydro: function f64_sqrt(a: u64): u64
// hydro: function f64_from_i64(a: i64): u64
// hydro: function f64_to_i64(a: u64): i64
// hydro: function f64_from_u64(a: u64): u64
// hydro: function f64_cmp_lt(a: u64, b: u64): bool
// hydro: function f64_cmp_le(a: u64, b: u64): bool
// hydro: function f64_cmp_gt(a: u64, b: u64): bool
// hydro: function f64_cmp_ge(a: u64, b: u64): bool
// hydro: function f64_cmp_eq(a: u64, b: u64): bool
// hydro: function f64_floor(a: u64): u64
// hydro: function f64_ceil(a: u64): u64
// hydro: function f64_trunc(a: u64): u64
// hydro: function f64_fmod(a: u64, b: u64): u64
// hydro: function f64_pow(x: u64, y: u64): u64
// hydro: function f64_sin(a: u64): u64
// hydro: function f64_cos(a: u64): u64
// hydro: function f64_tan(a: u64): u64
// hydro: function f64_exp(a: u64): u64
// hydro: function f64_log(a: u64): u64
// hydro: function f64_asin(a: u64): u64
// hydro: function f64_acos(a: u64): u64
// hydro: function f64_atan(a: u64): u64
// hydro: function f64_atan2(y: u64, x: u64): u64
// hydro: function f64_log2(a: u64): u64
// hydro: function f64_exp2(a: u64): u64
// hydro: function f64_tanh(a: u64): u64
// hydro: function f64_hypot(x: u64, y: u64): u64
// hydro: function f64_cbrt(a: u64): u64
// hydro: function gc_sweep_young_fast(vm: *u8, sf: *u64, io: *u64, free_cb: u64): u64
// hydro: function gc_alloc_uninit_fast(vm: *u8, bytes: u64, kind: u8): *u8
// hydro: function gc_alloc_leaf_fast(vm: *u8, bytes: u64, kind: u64, init_flags: u64): *u8
// hydro: function raw_alloc_fast(vm: *u8, bytes: u64): *u8
// hydro: function raw_free_fast(vm: *u8, ptr: *u8): bool
// hydro: function bi_add_u64(dst: *u64, a: *const u64, b: *const u64, n64: u64): u64
// hydro: function bi_sub_u64(dst: *u64, a: *const u64, b: *const u64, n64: u64): u64
// hydro: function bi_mul_set_u64(dst: *u64, b: *const u64, nb64: u64, aw: u64)
// hydro: function bi_mul_add_u64(dst: *u64, b: *const u64, nb64: u64, aw: u64)
// hydro: function bi_submul_u32(uj: *u32, v: *const u32, n: u64, qhat: u64): u64
// hydro: function bi_div2by1_u64(u1: u64, u0: u64, d: u64): (u64, u64)
// hydro: function bi_submul_u64(uj: *u64, v: *const u64, n64: u64, qhat: u64): u64
// hydro: function bi_shl_u32(dst: *u32, src: *const u32, nlimbs: u32, bit_sh: u64): u32
// hydro: function bi_shr_u32(dst: *u32, src: *const u32, last: u64, bit_sh: u64)
// hydro: function bi_div1_u32(dst: *u32, src: *const u32, nlimbs: u32, d: u64): u64
// hydro: function bi_mod1_u32(src: *const u32, nlimbs: u32, d: u64): u64

struct _GcHdr, layout=c
	next:  u64
	kind:  u8
	mark:  u8
	flags: u16
	aux:   u32
end
assert _GcHdr.SIZE == 16
assert _GcHdr.next == 0
assert _GcHdr.kind == 8
assert _GcHdr.mark == 9
assert _GcHdr.flags == 10
assert _GcHdr.aux == 12

// VmState / GcGenState offsets (mirrored by const assert(offsetof(...)) in src/core.hydro)
VM_OFF_BYTES_USED = 32
VM_OFF_MAX_MEMORY = 48
VM_OFF_IN_GC = 60
VM_OFF_GC_OBJECTS = 64
VM_OFF_SMALL_FREE = 656
VM_OFF_GC_GEN = 760
GG_OFF_YOUNG_BYTES = 32
GG_OFF_YOUNG_THRESH = 40
GG_OFF_MED_FREE = 112
GG_OFF_NURSERY_BUMP = 288
GG_OFF_NURSERY_LIMIT = 296

contract _cb1
	callback
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract _cb2
	callback
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract _cb2_ret2
	callback
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract _cb3
	callback
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract _cb3_ret2
	callback
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract _cb4
	callback
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

if_arch x86
	contract _mf1_cb
		callback
		inputs    xmm0
		outputs   xmm0
		clobbers  rax, rcx, rdx, r8, r9, r10, r11, xmm0..xmm5, flags
		stack_net 0
	end
	contract _mf2_cb
		callback
		inputs    xmm0, xmm1
		outputs   xmm0
		clobbers  rax, rcx, rdx, r8, r9, r10, r11, xmm0..xmm5, flags
		stack_net 0
	end
elseif_arch aarch64
	contract _mf1_cb
		callback
		inputs    d0
		outputs   d0
		clobbers  x0..x3, x9..x11, v0..v6, flags
		stack_net 0
	end
	contract _mf2_cb
		callback
		inputs    d0, d1
		outputs   d0
		clobbers  x0..x3, x9..x11, v0..v6, flags
		stack_net 0
	end
end

contract _mf_call1
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract _mf_call2
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract call1
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract call2
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract call2_ret2
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract call3
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract call3_ret2
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
if_abi win64_x64
contract call4
	inputs    rcx, rdx, r8, r9
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
else
contract call4
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3, abi.arg4
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
end

contract i48_mul_checked
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract simd_find_byte
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract simd_find_mem
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract simd_count_mem
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract f64_add
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_sub
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_mul
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_div
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_sqrt
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_from_i64
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_to_i64
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_from_u64
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_cmp_lt
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_cmp_le
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_cmp_gt
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_cmp_ge
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_cmp_eq
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_floor
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_ceil
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_trunc
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_fmod
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_pow
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_sin
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_cos
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_tan
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_exp
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_log
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_asin
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_acos
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_atan
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_atan2
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_log2
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_exp2
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_tanh
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_hypot
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract f64_cbrt
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end
contract _cb2_vol
	callback
	inputs    abi.arg0, abi.arg1
	outputs   none
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract gc_sweep_young_fast
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract gc_alloc_uninit_fast
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end
contract gc_alloc_leaf_fast
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.arg0, abi.arg1, abi.arg2, abi.arg3, abi.t0, abi.t1, flags
	stack_max 0
	stack_net 0
end
contract raw_alloc_fast
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end
contract raw_free_fast
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end
contract bi_add_u64
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end
contract bi_sub_u64
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end
contract bi_mul_set_u64
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   none
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract bi_mul_add_u64
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   none
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract bi_submul_u32
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract bi_div2by1_u64
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract bi_submul_u64
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end
contract bi_shl_u32
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end
contract bi_shr_u32
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   none
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end
contract bi_div1_u32
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end
contract bi_mod1_u32
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_max 0
	stack_net 0
end

region rodata, align=8
	emit mf.rodata
	emit scan.rodata
end

region text, align=16

// ---- Portable Indirect Callbacks ----

align 4
call1:
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		if a0 == 0 then
			r0 = 0
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			invoke_ind @fn // advise:contract _cb1
		end
		ret
	end

align 4
call2:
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
			invoke_ind @fn // advise:contract _cb2
		end
		ret
	end

align 4
call2_ret2:
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, r0 @ abi.ret0, r1 @ abi.ret1
		if a0 == 0 then
			r0 = 0
			r1 = 0
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			a1 := a2
			invoke_ind @fn // advise:contract _cb2_ret2
		end
		ret
	end

align 4
call3:
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, r0 @ abi.ret0
		if a0 == 0 then
			r0 = 0
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			a1 := a2
			a2 := a3
			invoke_ind @fn // advise:contract _cb3
		end
		ret
	end

align 4
call3_ret2:
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, r0 @ abi.ret0, r1 @ abi.ret1
		if a0 == 0 then
			r0 = 0
			r1 = 0
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			a1 := a2
			a2 := a3
			invoke_ind @fn // advise:contract _cb3_ret2
		end
		ret
	end

align 4
call4:
if_abi win64_x64
	test rcx, rcx
	jnz .w64_ok
	xor eax, eax
	ret
.w64_ok:
	mov r10, rcx
	mov r11, [rsp + 40]
	mov rcx, rdx
	mov rdx, r8
	mov r8, r9
	mov r9, r11
	sub rsp, 40
	call r10 // advise:contract _cb4
	add rsp, 40
	ret
else
	do
		let fn @ abi.t0, a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4, r0 @ abi.ret0
		if a0 == 0 then
			r0 = 0
			ret
		end
		frame save abi.lr, align 16
			fn := a0
			a0 := a1
			a1 := a2
			a2 := a3
			a3 := a4
			invoke_ind @fn // advise:contract _cb4
		end
		ret
	end
end

// ---- Exact Hardware 128-bit Signed Multiply Overflow Check for i48 ----
// i48_mul_checked(a: i64, b: i64) -> (r0: product i64, r1: 0 if fits in i48 else 1)
align 4
i48_mul_checked:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0, r1 @ abi.ret1
		if_arch x86
			mov rax, @a0
			imul @a1
			mov r10, rax
			sar r10, 63
			cmp rdx, r10
			jne .ovf_x64
			mov r10, rax
			shl r10, 16
			sar r10, 16
			cmp r10, rax
			jne .ovf_x64
			xor edx, edx
			ret
		.ovf_x64:
			xor eax, eax
			mov edx, 1
			ret
		elseif_arch aarch64
			mul x9, @a0, @a1
			smulh x10, @a0, @a1
			asr x11, x9, #63
			cmp x10, x11
			b.ne .ovf_a64
			lsl x11, x9, #16
			asr x11, x11, #16
			cmp x11, x9
			b.ne .ovf_a64
			mov @r0, x9
			mov @r1, #0
			ret
		.ovf_a64:
			mov @r0, #0
			mov @r1, #1
			ret
		end
	end

// ---- Portable IEEE-754 Basic Ops (zero stack traffic, ABI-volatile FP regs) ----

align 4
f64_add:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_add(a0, a1)
		ret
	end

align 4
f64_sub:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_sub(a0, a1)
		ret
	end

align 4
f64_mul:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_mul(a0, a1)
		ret
	end

align 4
f64_div:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_div(a0, a1)
		ret
	end

align 4
f64_sqrt:
	do
		let a0 @ abi.arg0, r0 @ abi.ret0
		r0 = f64_sqrt(a0)
		ret
	end

align 4
f64_from_i64:
	do
		let a0 @ abi.arg0, r0 @ abi.ret0
		r0 = i64_to_f64(a0)
		ret
	end

align 4
f64_to_i64:
	do
		let a0 @ abi.arg0, r0 @ abi.ret0
		r0 = f64_to_i64(a0)
		ret
	end

align 4
f64_from_u64:
	do
		let a0 @ abi.arg0, r0 @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		if_arch x86
			xorpd xmm0, xmm0
			mov @t0, @a0
			test @t0, @t0
			js .u64_hi
			cvtsi2sd xmm0, @t0
			movq @r0, xmm0
			ret
		.u64_hi:
			mov @t1, @t0
			shr @t0, 1
			and @t1, 1
			or @t0, @t1
			cvtsi2sd xmm0, @t0
			addsd xmm0, xmm0
			movq @r0, xmm0
		elseif_arch aarch64
			ucvtf d0, @a0
			fmov @r0, d0
		end
		ret
	end

align 4
f64_cmp_lt:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_cmp_lt(a0, a1)
		ret
	end

align 4
f64_cmp_le:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_cmp_le(a0, a1)
		ret
	end

align 4
f64_cmp_gt:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_cmp_lt(a1, a0)
		ret
	end

align 4
f64_cmp_ge:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_cmp_le(a1, a0)
		ret
	end

align 4
f64_cmp_eq:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0
		r0 = f64_cmp_eq(a0, a1)
		ret
	end

// ---- Shared std/math/float64.asm Trampolines (ABI-volatile FP regs) ----

align 4
_mf_call1:
	do
		let fn @ abi.arg0, x @ abi.arg1, r0 @ abi.ret0
		if_arch x86
			// Stack: 8 (ret) + 40 (32 shadow + 8 align) = 48 -> 16B aligned
			sub rsp, 40
			movq xmm0, @x
			call @fn // advise:contract _mf1_cb
			movq @r0, xmm0
			add rsp, 40
		elseif_arch aarch64
			stp x29, x30, [sp, #-16]!
			fmov d0, @x
			blr @fn // advise:contract _mf1_cb
			fmov @r0, d0
			ldp x29, x30, [sp], #16
		end
		ret
	end

align 4
_mf_call2:
	do
		let fn @ abi.arg0, x @ abi.arg1, y @ abi.arg2, r0 @ abi.ret0
		if_arch x86
			// Stack: 8 (ret) + 40 (32 shadow + 8 align) = 48 -> 16B aligned
			sub rsp, 40
			movq xmm0, @x
			movq xmm1, @y
			call @fn // advise:contract _mf2_cb
			movq @r0, xmm0
			add rsp, 40
		elseif_arch aarch64
			stp x29, x30, [sp, #-16]!
			fmov d0, @x
			fmov d1, @y
			blr @fn // advise:contract _mf2_cb
			fmov @r0, d0
			ldp x29, x30, [sp], #16
		end
		ret
	end

align 4
f64_floor:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.floor_f64
		tail_invoke _mf_call1
	end

align 4
f64_ceil:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.ceil_f64
		tail_invoke _mf_call1
	end

align 4
f64_trunc:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.trunc_f64
		tail_invoke _mf_call1
	end

align 4
f64_fmod:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		a2 := a1
		a1 := a0
		addr @a0, mf.fmod_f64
		tail_invoke _mf_call2
	end

align 4
f64_pow:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		a2 := a1
		a1 := a0
		addr @a0, mf.pow_f64
		tail_invoke _mf_call2
	end

align 4
f64_sin:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.sin_f64
		tail_invoke _mf_call1
	end

align 4
f64_cos:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.cos_f64
		tail_invoke _mf_call1
	end

align 4
f64_tan:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.tan_f64
		tail_invoke _mf_call1
	end

align 4
f64_exp:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.exp_f64
		tail_invoke _mf_call1
	end

align 4
f64_log:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.log_f64
		tail_invoke _mf_call1
	end

align 4
f64_asin:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.asin_f64
		tail_invoke _mf_call1
	end

align 4
f64_acos:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.acos_f64
		tail_invoke _mf_call1
	end

align 4
f64_atan:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.atan_f64
		tail_invoke _mf_call1
	end

align 4
f64_atan2:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		a2 := a1
		a1 := a0
		addr @a0, mf.atan2_f64
		tail_invoke _mf_call2
	end

align 4
f64_log2:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.log2_f64
		tail_invoke _mf_call1
	end

align 4
f64_exp2:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.exp2_f64
		tail_invoke _mf_call1
	end

align 4
f64_tanh:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.tanh_f64
		tail_invoke _mf_call1
	end

align 4
f64_hypot:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		a2 := a1
		a1 := a0
		addr @a0, mf.hypot_f64
		tail_invoke _mf_call2
	end

align 4
f64_cbrt:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		a1 := a0
		addr @a0, mf.cbrt_f64
		tail_invoke _mf_call1
	end

// ---- GP-Clean Silicon-Accelerated std/scan.asm Wrappers (NEON asimd / SSE2) ----

align 4
simd_find_byte:
	do
		let p @ abi.arg0, n @ abi.arg1, needle @ abi.arg2
		let r0 @ abi.ret0, r1 @ abi.ret1, t0 @ abi.t0, t1 @ abi.t1
		// Fast scalar loop for < 16 bytes (zero SIMD save/restore overhead on short strings!)
		if n <u 16 then
			t0 = 0
			while t0 <u n do
				t1 = mem8[p + t0]
				if t1 == needle then
					r0 := t0
					r1 = 1
					ret
				end
				t0 += 1
			end
			r0 := n
			r1 = 0
			ret
		end
		if_arch x86
			sub rsp, 136
			movdqu [rsp + 32], xmm0
			movdqu [rsp + 48], xmm1
			movdqu [rsp + 64], xmm2
			movdqu [rsp + 80], xmm3
			movdqu [rsp + 96], xmm4
			movdqu [rsp + 112], xmm5
			call scan.find_byte
			movdqu xmm5, [rsp + 112]
			movdqu xmm4, [rsp + 96]
			movdqu xmm3, [rsp + 80]
			movdqu xmm2, [rsp + 64]
			movdqu xmm1, [rsp + 48]
			movdqu xmm0, [rsp + 32]
			add rsp, 136
		elseif_arch aarch64
			stp x29, x30, [sp, #-128]!
			stp q0, q1, [sp, #16]
			stp q2, q3, [sp, #48]
			stp q4, q5, [sp, #80]
			str q6, [sp, #112]
			bl scan.find_byte
			ldr q6, [sp, #112]
			ldp q4, q5, [sp, #80]
			ldp q2, q3, [sp, #48]
			ldp q0, q1, [sp, #16]
			ldp x29, x30, [sp], #128
		end
		ret
	end

align 4
simd_find_mem:
	do
		let hay @ abi.arg0, hlen @ abi.arg1, ndp @ abi.arg2, nlen @ abi.arg3
		let r0 @ abi.ret0, r1 @ abi.ret1
		if nlen == 0 then
			r0 = 0
			r1 = 1
			ret
		end
		if nlen == 1 then
			ndp = mem8[ndp]
			tail_invoke simd_find_byte
		end
		if hlen <u nlen then
			r0 := hlen
			r1 = 0
			ret
		end
		if_arch x86
			// Stack: 8 (ret) + 184 (32 shadow + 24 MemNeedle + 8 pad + 96 xmm0..5 + 24 saved s0/s1/pad) = 192 (16B aligned!)
			push rbx
			push r12
			sub rsp, 168
			mov rbx, @hay
			mov r12, @hlen
			// mem_needle_init(&nd [rsp+32], ndp, nlen)
			if_abi win64_x64
				lea rcx, [rsp + 32]
				mov rdx, r8
				mov r8, r9
			else
				lea rdi, [rsp + 32]
				mov rsi, rdx
				mov rdx, rcx
			end
			call scan.mem_needle_init
			movdqu [rsp + 64], xmm0
			movdqu [rsp + 80], xmm1
			movdqu [rsp + 96], xmm2
			movdqu [rsp + 112], xmm3
			movdqu [rsp + 128], xmm4
			movdqu [rsp + 144], xmm5
			if_abi win64_x64
				mov rcx, rbx
				mov rdx, r12
				lea r8, [rsp + 32]
			else
				mov rdi, rbx
				mov rsi, r12
				lea rdx, [rsp + 32]
			end
			call scan.find_mem
			movdqu xmm5, [rsp + 144]
			movdqu xmm4, [rsp + 128]
			movdqu xmm3, [rsp + 112]
			movdqu xmm2, [rsp + 96]
			movdqu xmm1, [rsp + 80]
			movdqu xmm0, [rsp + 64]
			add rsp, 168
			pop r12
			pop rbx
		elseif_arch aarch64
			stp x29, x30, [sp, #-192]!
			stp x19, x20, [sp, #16]
			mov x19, x0
			mov x20, x1
			// mem_needle_init(&nd [sp+32], ndp=x2, nlen=x3)
			add x0, sp, #32
			mov x1, x2
			mov x2, x3
			bl scan.mem_needle_init
			stp q0, q1, [sp, #64]
			stp q2, q3, [sp, #96]
			stp q4, q5, [sp, #128]
			stp q6, q7, [sp, #160]
			mov x0, x19
			mov x1, x20
			add x2, sp, #32
			bl scan.find_mem
			ldp q6, q7, [sp, #160]
			ldp q4, q5, [sp, #128]
			ldp q2, q3, [sp, #96]
			ldp q0, q1, [sp, #64]
			ldp x19, x20, [sp, #16]
			ldp x29, x30, [sp], #192
		end
		ret
	end

align 4
simd_count_mem:
	do
		let hay @ abi.arg0, hlen @ abi.arg1, ndp @ abi.arg2, nlen @ abi.arg3
		let r0 @ abi.ret0
		if nlen == 0 then
			r0 = 0
			ret
		end
		if hlen <u nlen then
			r0 = 0
			ret
		end
		if_arch x86
			push rbx
			push r12
			push r13
			push r14
			sub rsp, 168
			mov rbx, @hay
			mov r12, @hlen
			mov r13, @nlen
			xor r14d, r14d
			if_abi win64_x64
				lea rcx, [rsp + 32]
				mov rdx, r8
				mov r8, r9
			else
				lea rdi, [rsp + 32]
				mov rsi, rdx
				mov rdx, rcx
			end
			call scan.mem_needle_init
			movdqu [rsp + 64], xmm0
			movdqu [rsp + 80], xmm1
			movdqu [rsp + 96], xmm2
			movdqu [rsp + 112], xmm3
			movdqu [rsp + 128], xmm4
			movdqu [rsp + 144], xmm5
		.cnt_x_lp:
			cmp r12, r13
			jb .cnt_x_done
			if_abi win64_x64
				mov rcx, rbx
				mov rdx, r12
				lea r8, [rsp + 32]
			else
				mov rdi, rbx
				mov rsi, r12
				lea rdx, [rsp + 32]
			end
			call scan.find_mem
			test rdx, rdx
			jz .cnt_x_done
			inc r14
			add rax, r13
			add rbx, rax
			sub r12, rax
			jmp .cnt_x_lp
		.cnt_x_done:
			mov rax, r14
			movdqu xmm5, [rsp + 144]
			movdqu xmm4, [rsp + 128]
			movdqu xmm3, [rsp + 112]
			movdqu xmm2, [rsp + 96]
			movdqu xmm1, [rsp + 80]
			movdqu xmm0, [rsp + 64]
			add rsp, 168
			pop r14
			pop r13
			pop r12
			pop rbx
		elseif_arch aarch64
			stp x29, x30, [sp, #-208]!
			stp x19, x20, [sp, #16]
			stp x21, x22, [sp, #32]
			mov x19, x0
			mov x20, x1
			mov x21, x3
			mov x22, #0
			add x0, sp, #48
			mov x1, x2
			mov x2, x3
			bl scan.mem_needle_init
			stp q0, q1, [sp, #80]
			stp q2, q3, [sp, #112]
			stp q4, q5, [sp, #144]
			stp q6, q7, [sp, #176]
		.cnt_a_lp:
			cmp x20, x21
			b.lo .cnt_a_done
			mov x0, x19
			mov x1, x20
			add x2, sp, #48
			bl scan.find_mem
			cbz x1, .cnt_a_done
			add x22, x22, #1
			add x0, x0, x21
			add x19, x19, x0
			sub x20, x20, x0
			b .cnt_a_lp
		.cnt_a_done:
			mov x0, x22
			ldp q6, q7, [sp, #176]
			ldp q4, q5, [sp, #144]
			ldp q2, q3, [sp, #112]
			ldp q0, q1, [sp, #80]
			ldp x21, x22, [sp, #32]
			ldp x19, x20, [sp, #16]
			ldp x29, x30, [sp], #208
		end
		ret
	end

// ---- Zero-Spill Young-Gen Sweep & BigInt Hardware-Carry Kernels ----

align 16
gc_sweep_young_fast:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let r0 @ abi.ret0
		let t0 @ abi.t0, t1 @ abi.t1
		let cur @ abi.s0, sf @ abi.s1, old_head @ abi.s2, freed @ abi.s3, free_cb @ abi.s4
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, locals(vm_p: u64, io_p: u64), align 16
			mem64[stack + frame.vm_p] = a0
			sf := a1
			mem64[stack + frame.io_p] = a2
			free_cb := a3
			cur = mem64[a2]
			old_head = mem64[a2 + 8]
			freed = 0
			if cur == 0 then
				goto .sw_done
			end
			.sw_lp:
			a0 = mem64[cur + _GcHdr.next]
			t0 = mem8[cur + _GcHdr.mark]
			if t0 == 0 then
				t0 = mem16[cur + _GcHdr.flags]
				movi @t1, 0x2000
				t0 &= t1
				if t0 ~= 0 then
					a1 := cur
					a1 -= 16
					t0 = mem64[a1]
					t0 &= -16
					if t0 <=u 208 then
						freed += t0
						t0 >>= 4
						t0 -= 2
						t1 = mem64[sf + t0 * 8]
						mem64[cur] = t1
						mem64[sf + t0 * 8] = a1
						cur := a0
						if cur ~= 0 then
							goto .sw_lp
						end
						goto .sw_done
					elseif t0 <=u 528 then
						a2 = mem64[stack + frame.vm_p]
						a2 = mem64[a2 + VM_OFF_GC_GEN]
						if a2 ~= 0 then
							freed += t0
							a2 += GG_OFF_MED_FREE
							t0 >>= 4
							t0 -= 14
							t1 = mem64[a2 + t0 * 8]
							mem64[cur] = t1
							mem64[a2 + t0 * 8] = a1
							cur := a0
							if cur ~= 0 then
								goto .sw_lp
							end
							goto .sw_done
						end
					end
				else
					// Fast inline sweep for small GC_LIST(3)/GC_DICT(5)/GC_SET(14)/GC_FROZENSET(15) (sub-ptr at +16)
					// and GC_INSTANCE(10) (ext_slots sub-ptr at +48, verified by const assert(offsetof(PyInstance, ext_slots) == 48))!
					t0 = mem8[cur + _GcHdr.kind]
					match t0
					when 3, 5, 14, 15, 10 then
						if t0 == 10 then
							a2 = mem64[cur + 48]
						else
							a2 = mem64[cur + 16]
						end
						a1 := cur
						a1 -= 16
						t0 = mem64[a1]
						t0 &= -16
						if t0 <=u 208 then
							if a2 == 0 then
								freed += t0
								t0 >>= 4
								t0 -= 2
								t1 = mem64[sf + t0 * 8]
								mem64[cur] = t1
								mem64[sf + t0 * 8] = a1
								cur := a0
								if cur ~= 0 then
									goto .sw_lp
								end
								goto .sw_done
							end
							a3 := a2
							a3 -= 16
							t1 = mem64[a3]
							t1 &= -16
							if t1 <=u 208 then
								freed += t0
								freed += t1
								// Push cur onto small_free
								t0 >>= 4
								t0 -= 2
								a1 = mem64[sf + t0 * 8]
								mem64[cur] = a1
								a1 := cur
								a1 -= 16
								mem64[sf + t0 * 8] = a1
								// Push sub-buffer (a2, blk=a3, sz=t1) onto small_free
								t1 >>= 4
								t1 -= 2
								t0 = mem64[sf + t1 * 8]
								mem64[a2] = t0
								mem64[sf + t1 * 8] = a3
								cur := a0
								if cur ~= 0 then
									goto .sw_lp
								end
								goto .sw_done
							elseif t1 <=u 528 then
								a1 = mem64[stack + frame.vm_p]
								a1 = mem64[a1 + VM_OFF_GC_GEN]
								if a1 ~= 0 then
									freed += t0
									freed += t1
									// Push sub-buffer (a2, blk=a3, sz=t1) onto gg.med_free
									a1 += GG_OFF_MED_FREE
									t1 >>= 4
									t1 -= 14
									t1 <<= 3
									a1 += t1
									t1 = mem64[a1]
									mem64[a2] = t1
									mem64[a1] = a3
									// Push cur onto small_free
									t0 >>= 4
									t0 -= 2
									a1 = mem64[sf + t0 * 8]
									mem64[cur] = a1
									a1 := cur
									a1 -= 16
									mem64[sf + t0 * 8] = a1
									cur := a0
									if cur ~= 0 then
										goto .sw_lp
									end
									goto .sw_done
								end
							end
						end
					end
				end
				// Single-pass non-leaf free while cur is hot in L1! Advance cur = nxt first so cur survives the call!
				a1 := cur
				cur := a0
				a0 = mem64[stack + frame.vm_p]
				invoke_ind @free_cb // advise:contract _cb2_vol
				if cur ~= 0 then
					goto .sw_lp
				end
				goto .sw_done
			else
				t0 = 0
				mem8[cur + _GcHdr.mark] = t0
				t0 = mem16[cur + _GcHdr.flags]
				movi @t1, 0x4000
				t0 |= t1
				mem16[cur + _GcHdr.flags] = t0
				mem64[cur + _GcHdr.next] = old_head
				old_head := cur
				cur := a0
				if cur ~= 0 then
					goto .sw_lp
				end
			end
			.sw_done:
			a2 = mem64[stack + frame.io_p]
			mem64[a2 + 8] = old_head
			r0 := freed
		end
		ret
	end

align 16
gc_alloc_uninit_fast:
	do
		let vm @ abi.arg0, bytes @ abi.arg1, kind @ abi.arg2, aux @ abi.arg3
		let ret @ abi.ret0, tmp0 @ abi.t0, tmp1 @ abi.t1
		if bytes >u 512 then
			goto .af_fail
		end
		tmp0 = mem32[vm + VM_OFF_IN_GC]
		if tmp0 ~= 0 then
			goto .af_fail
		end
		aux = mem64[vm + VM_OFF_GC_GEN]
		if aux == 0 then
			goto .af_fail
		end
		tmp0 = mem64[aux + GG_OFF_YOUNG_BYTES]
		tmp1 = mem64[aux + GG_OFF_YOUNG_THRESH]
		if tmp0 >=u tmp1 then
			goto .af_fail
		end
		// block_sz = max((bytes + 31) & ~15, 32)
		tmp0 = bytes
		tmp0 += 31
		tmp0 &= -16
		if tmp0 <u 32 then
			tmp0 = 32
		end
		// u64-wrap-safe max_memory check
		tmp1 = mem64[vm + VM_OFF_MAX_MEMORY]
		if tmp1 ~= 0 then
			if tmp0 >u tmp1 then
				goto .af_fail
			end
			tmp1 -= tmp0
			bytes = mem64[vm + VM_OFF_BYTES_USED]
			if bytes >u tmp1 then
				goto .af_fail
			end
		end
		// Select small_free (32..208) or gg.med_free (224..528)
		if tmp0 <=u 208 then
			bytes = vm
			bytes += VM_OFF_SMALL_FREE
			tmp1 = tmp0
			tmp1 >>= 4
			tmp1 -= 2
		else
			bytes = aux
			bytes += GG_OFF_MED_FREE
			tmp1 = tmp0
			tmp1 >>= 4
			tmp1 -= 14
		end
		tmp1 <<= 3
		bytes += tmp1
		tmp1 = mem64[bytes]
		if tmp1 == 0 then
			goto .af_fail
		end
		tmp1 += 16
		// GcHdr: next@0, kind@8, mark@9=0, flags@10=0, aux@12=0
		kind &= 0xFF
		mem64[tmp1 + 8] = kind
		kind = mem64[tmp1]
		mem64[bytes] = kind
		kind = mem64[vm + VM_OFF_BYTES_USED]
		kind += tmp0
		mem64[vm + VM_OFF_BYTES_USED] = kind
		kind = mem64[aux + GG_OFF_YOUNG_BYTES]
		kind += tmp0
		mem64[aux + GG_OFF_YOUNG_BYTES] = kind
		kind = mem64[vm + VM_OFF_GC_OBJECTS]
		mem64[tmp1] = kind
		mem64[vm + VM_OFF_GC_OBJECTS] = tmp1
		ret = tmp1
		ret
		.af_fail:
		ret = 0
		ret
	end

align 16
gc_alloc_leaf_fast:
	do
		let vm @ abi.arg0, bytes @ abi.arg1, kind @ abi.arg2, init_flags @ abi.arg3
		let ret @ abi.ret0, tmp0 @ abi.t0, tmp1 @ abi.t1
		if bytes >u 496 then
			goto .alf_fail
		end
		vm = mem64[vm + VM_OFF_GC_GEN]
		if vm == 0 then
			goto .alf_fail
		end
		// aligned = max((bytes + 15) & -16, 16)
		bytes += 15
		bytes &= -16
		if bytes <u 16 then
			bytes = 16
		end
		// When in_gc != 0 or nursery disabled/exhausted, bump == 0 and limit == 0,
		// so next = aligned >= 16 >u 0 catches all disabled/in-GC cases in ONE branch!
		tmp0 = mem64[vm + GG_OFF_NURSERY_BUMP]
		tmp1 = mem64[vm + GG_OFF_NURSERY_LIMIT]
		// Encode GC_FLAG_NURSERY (0x1000) | aligned (bits 4..8) into init_flags before reusing bytes for next
		init_flags |= bytes
		init_flags |= 0x1000
		bytes += tmp0
		if bytes <u tmp0 then
			goto .alf_fail
		end
		if bytes >u tmp1 then
			goto .alf_fail
		end
		mem64[vm + GG_OFF_NURSERY_BUMP] = bytes
		// GcHdr: next@0=0, kind@8, mark@9=0, flags@10=init_flags, aux@12=0
		kind &= 0xFF
		init_flags &= 0xFFFF
		init_flags <<= 16
		kind |= init_flags
		tmp1 = 0
		mem64[tmp0] = tmp1
		mem64[tmp0 + 8] = kind
		ret = tmp0
		ret
		.alf_fail:
		ret = 0
		ret
	end

align 16
raw_alloc_fast:
	do
		let vm @ abi.arg0, bytes @ abi.arg1, slot @ abi.arg2, gg @ abi.arg3
		let ret @ abi.ret0, tmp0 @ abi.t0, tmp1 @ abi.t1
		if bytes >u 512 then
			goto .raf_fail
		end
		tmp0 = mem32[vm + VM_OFF_IN_GC]
		if tmp0 ~= 0 then
			goto .raf_fail
		end
		gg = mem64[vm + VM_OFF_GC_GEN]
		if gg == 0 then
			goto .raf_fail
		end
		// block_sz = max((bytes + 31) & ~15, 32)
		tmp0 = bytes
		tmp0 += 31
		tmp0 &= -16
		if tmp0 <u 32 then
			tmp0 = 32
		end
		// u64-wrap-safe max_memory check
		tmp1 = mem64[vm + VM_OFF_MAX_MEMORY]
		if tmp1 ~= 0 then
			if tmp0 >u tmp1 then
				goto .raf_fail
			end
			tmp1 -= tmp0
			slot = mem64[vm + VM_OFF_BYTES_USED]
			if slot >u tmp1 then
				goto .raf_fail
			end
		end
		// Select small_free (32..208) or gg.med_free (224..528)
		if tmp0 <=u 208 then
			slot = vm
			slot += VM_OFF_SMALL_FREE
			tmp1 = tmp0
			tmp1 >>= 4
			tmp1 -= 2
		else
			slot = gg
			slot += GG_OFF_MED_FREE
			tmp1 = tmp0
			tmp1 >>= 4
			tmp1 -= 14
		end
		tmp1 <<= 3
		slot += tmp1
		tmp1 = mem64[slot]
		if tmp1 == 0 then
			goto .raf_fail
		end
		tmp1 += 16
		bytes = mem64[tmp1]
		mem64[slot] = bytes
		bytes = mem64[vm + VM_OFF_BYTES_USED]
		bytes += tmp0
		mem64[vm + VM_OFF_BYTES_USED] = bytes
		bytes = mem64[gg + GG_OFF_YOUNG_BYTES]
		bytes += tmp0
		mem64[gg + GG_OFF_YOUNG_BYTES] = bytes
		ret = tmp1
		ret
		.raf_fail:
		ret = 0
		ret
	end

align 16
raw_free_fast:
	do
		let vm @ abi.arg0, ptr @ abi.arg1, blk @ abi.arg2, slot @ abi.arg3
		let ret @ abi.ret0, sz @ abi.t0, tmp @ abi.t1
		if ptr == 0 then
			ret = 1
			ret
		end
		blk = ptr
		blk -= 16
		sz = mem64[blk]
		sz &= -16
		if sz <=u 208 then
			slot = vm
			slot += VM_OFF_SMALL_FREE
			tmp = sz
			tmp >>= 4
			tmp -= 2
		elseif sz <=u 528 then
			slot = mem64[vm + VM_OFF_GC_GEN]
			if slot == 0 then
				ret = 0
				ret
			end
			slot += GG_OFF_MED_FREE
			tmp = sz
			tmp >>= 4
			tmp -= 14
		else
			ret = 0
			ret
		end
		tmp <<= 3
		slot += tmp
		tmp = mem64[vm + VM_OFF_BYTES_USED]
		if tmp >=u sz then
			tmp -= sz
		else
			tmp = 0
		end
		mem64[vm + VM_OFF_BYTES_USED] = tmp
		tmp = mem64[slot]
		mem64[ptr] = tmp
		mem64[slot] = blk
		ret = 1
		ret
	end

align 16
bi_add_u64:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		if_arch aarch64
			cbz x3, .ba_a64_zero
			cmn xzr, xzr
		.ba_a64_lp:
			ldr x9, [x1], #8
			ldr x10, [x2], #8
			adcs x9, x9, x10
			str x9, [x0], #8
			sub x3, x3, #1
			cbnz x3, .ba_a64_lp
			cset x0, cs
			b .ba_a64_end
		.ba_a64_zero:
			mov x0, #0
		.ba_a64_end:
		elseif_arch x86
			test @a3, @a3
			jz .ba_x64_zero
			clc
		.ba_x64_lp:
			mov r10, [@a1]
			mov r11, [@a2]
			adc r10, r11
			mov [@a0], r10
			lea @a1, [@a1 + 8]
			lea @a2, [@a2 + 8]
			lea @a0, [@a0 + 8]
			dec @a3
			jnz .ba_x64_lp
			setc al
			movzx eax, al
			jmp .ba_x64_end
		.ba_x64_zero:
			xor eax, eax
		.ba_x64_end:
		end
		ret
	end

align 16
bi_sub_u64:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		if_arch aarch64
			cbz x3, .bs_a64_zero
			cmp xzr, xzr
		.bs_a64_lp:
			ldr x9, [x1], #8
			ldr x10, [x2], #8
			sbcs x9, x9, x10
			str x9, [x0], #8
			sub x3, x3, #1
			cbnz x3, .bs_a64_lp
			cset x0, cc
			b .bs_a64_end
		.bs_a64_zero:
			mov x0, #0
		.bs_a64_end:
		elseif_arch x86
			test @a3, @a3
			jz .bs_x64_zero
			clc
		.bs_x64_lp:
			mov r10, [@a1]
			mov r11, [@a2]
			sbb r10, r11
			mov [@a0], r10
			lea @a1, [@a1 + 8]
			lea @a2, [@a2 + 8]
			lea @a0, [@a0 + 8]
			dec @a3
			jnz .bs_x64_lp
			setc al
			movzx eax, al
			jmp .bs_x64_end
		.bs_x64_zero:
			xor eax, eax
		.bs_x64_end:
		end
		ret
	end

align 16
bi_mul_set_u64:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		if_arch aarch64
			// x0 = dst, x1 = b, x2 = nb64, x3 = aw; x4 = carry, x5 = idx
			mov x4, #0
			cbz x2, .ms_a64_end
			mov x5, #0
		.ms_a64_lp:
			ldr x9, [x1, x5, lsl #3]
			mul x10, x9, x3
			umulh x11, x9, x3
			adds x10, x10, x4
			adc x4, x11, xzr
			str x10, [x0, x5, lsl #3]
			add x5, x5, #1
			cmp x5, x2
			b.lo .ms_a64_lp
		.ms_a64_end:
			str x4, [x0, x2, lsl #3]
		elseif_arch x86
			push rbx
			push rbp
			push r12
			push r13
			push r14
			mov rbx, @a0
			mov r12, @a1
			mov r13, @a2
			mov r14, @a3
			xor ebp, ebp
			xor r10d, r10d
			test r13, r13
			jz .ms_x64_end
		.ms_x64_lp:
			mov rax, [r12 + r10 * 8]
			mul r14
			add rax, rbp
			adc rdx, 0
			mov [rbx + r10 * 8], rax
			mov rbp, rdx
			inc r10
			cmp r10, r13
			jb .ms_x64_lp
		.ms_x64_end:
			mov [rbx + r13 * 8], rbp
			pop r14
			pop r13
			pop r12
			pop rbp
			pop rbx
		end
		ret
	end

align 16
bi_mul_add_u64:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		if_arch aarch64
			// x0 = dst, x1 = b, x2 = nb64, x3 = aw; x4 = carry, x5 = idx
			mov x4, #0
			cbz x2, .ma_a64_end
			mov x5, #0
		.ma_a64_lp:
			ldr x9, [x1, x5, lsl #3]
			mul x10, x9, x3
			umulh x11, x9, x3
			ldr x12, [x0, x5, lsl #3]
			adds x10, x10, x12
			adc x11, x11, xzr
			adds x10, x10, x4
			adc x4, x11, xzr
			str x10, [x0, x5, lsl #3]
			add x5, x5, #1
			cmp x5, x2
			b.lo .ma_a64_lp
		.ma_a64_end:
			str x4, [x0, x2, lsl #3]
		elseif_arch x86
			push rbx
			push rbp
			push r12
			push r13
			push r14
			mov rbx, @a0
			mov r12, @a1
			mov r13, @a2
			mov r14, @a3
			xor ebp, ebp
			xor r10d, r10d
			test r13, r13
			jz .ma_x64_end
		.ma_x64_lp:
			mov rax, [r12 + r10 * 8]
			mul r14
			add rax, rbp
			adc rdx, 0
			add [rbx + r10 * 8], rax
			adc rdx, 0
			mov rbp, rdx
			inc r10
			cmp r10, r13
			jb .ma_x64_lp
		.ma_x64_end:
			mov [rbx + r13 * 8], rbp
			pop r14
			pop r13
			pop r12
			pop rbp
			pop rbx
		end
		ret
	end

align 16
bi_submul_u32:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, r0 @ abi.ret0
		if_arch aarch64
			// x0 = uj, x1 = v, x2 = n, x3 = qhat; x4 = borrow, x5 = idx
			mov x4, #0
			cbz x2, .sm_a64_end
			mov x5, #0
		.sm_a64_lp:
			ldr w9, [x1, x5, lsl #2]
			madd x9, x9, x3, x4
			ldr w10, [x0, x5, lsl #2]
			mov w11, w9
			sub x10, x10, x11
			str w10, [x0, x5, lsl #2]
			lsr x4, x9, #32
			add x4, x4, x10, lsr #63
			add x5, x5, #1
			cmp x5, x2
			b.lo .sm_a64_lp
		.sm_a64_end:
			mov x0, x4
		elseif_arch x86
			push rbx
			push rbp
			push r12
			push r13
			push r14
			mov rbx, @a0
			mov r12, @a1
			mov r13, @a2
			mov r14, @a3
			xor ebp, ebp
			xor r10d, r10d
			test r13, r13
			jz .sm_x64_end
		.sm_x64_lp:
			mov eax, [r12 + r10 * 4]
			imul rax, r14
			add rax, rbp
			mov r11d, eax
			shr rax, 32
			mov edx, [rbx + r10 * 4]
			sub rdx, r11
			mov [rbx + r10 * 4], edx
			shr rdx, 63
			add rax, rdx
			mov rbp, rax
			inc r10
			cmp r10, r13
			jb .sm_x64_lp
		.sm_x64_end:
			mov @r0, rbp
			pop r14
			pop r13
			pop r12
			pop rbp
			pop rbx
		end
		ret
	end

align 16
bi_div2by1_u64:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		if_arch aarch64
			// x0 = u1, x1 = u0, x2 = d (u1 < d, d >= 2^63); returns x0 = q, x1 = r
			lsr x3, x2, #32          // d1 = d >> 32
			mov w4, w2               // d0 = d & 0xFFFFFFFF
			lsr x5, x1, #32          // un1 = u0 >> 32
			mov w6, w1               // un0 = u0 & 0xFFFFFFFF

			// High 32-bit quotient digit: q1 = floor(u1 / d1), rhat = u1 % d1
			udiv x7, x0, x3
			msub x8, x7, x3, x0
		.dv1_ref:
			lsr x9, x7, #32
			cbnz x9, .dv1_dec
			lsr x9, x8, #32
			cbnz x9, .dv1_done
			mul x10, x7, x4          // q1 * d0
			lsl x11, x8, #32
			orr x11, x11, x5         // (rhat << 32) | un1
			cmp x10, x11
			b.ls .dv1_done
		.dv1_dec:
			sub x7, x7, #1
			add x8, x8, x3
			b .dv1_ref
		.dv1_done:
			// un21 = (u1 << 32) + un1 - q1 * d  (exact, 0 <= un21 < d)
			lsl x9, x0, #32
			add x9, x9, x5
			mul x10, x7, x2
			sub x9, x9, x10

			// Low 32-bit quotient digit: q0 = floor(un21 / d1), rhat = un21 % d1
			udiv x11, x9, x3
			msub x12, x11, x3, x9
		.dv0_ref:
			lsr x13, x11, #32
			cbnz x13, .dv0_dec
			lsr x13, x12, #32
			cbnz x13, .dv0_done
			mul x14, x11, x4         // q0 * d0
			lsl x15, x12, #32
			orr x15, x15, x6         // (rhat << 32) | un0
			cmp x14, x15
			b.ls .dv0_done
		.dv0_dec:
			sub x11, x11, #1
			add x12, x12, x3
			b .dv0_ref
		.dv0_done:
			lsl x7, x7, #32
			orr x0, x7, x11          // q = (q1 << 32) | q0
			lsl x9, x9, #32
			add x9, x9, x6           // (un21 << 32) + un0
			mul x10, x11, x2         // q0 * d
			sub x1, x9, x10          // r = (un21 << 32) + un0 - q0 * d
		elseif_arch x86
			// u1 = @a0, u0 = @a1, d = @a2; div reads rdx:rax, writes rax = q, rdx = r
			mov r10, @a1
			mov r11, @a2
			mov rdx, @a0
			mov rax, r10
			div r11
		end
		ret
	end

align 16
bi_submul_u64:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, r0 @ abi.ret0
		if_arch aarch64
			// x0 = uj, x1 = v, x2 = n64, x3 = qhat; x4 = borrow, x5 = idx
			mov x4, #0
			cbz x2, .sm64_a64_end
			mov x5, #0
		.sm64_a64_lp:
			ldr x6, [x1, x5, lsl #3]
			mul x7, x6, x3
			umulh x8, x6, x3
			adds x7, x7, x4
			adc x8, x8, xzr
			ldr x9, [x0, x5, lsl #3]
			subs x9, x9, x7
			str x9, [x0, x5, lsl #3]
			cinc x4, x8, lo
			add x5, x5, #1
			cmp x5, x2
			b.lo .sm64_a64_lp
		.sm64_a64_end:
			mov x0, x4
		elseif_arch x86
			push rbx
			push rbp
			push r12
			push r13
			push r14
			mov rbx, @a0
			mov r12, @a1
			mov r13, @a2
			mov r14, @a3
			xor ebp, ebp
			xor r10d, r10d
			test r13, r13
			jz .sm64_x64_end
		.sm64_x64_lp:
			mov rax, [r12 + r10 * 8]
			mul r14
			add rax, rbp
			adc rdx, 0
			sub [rbx + r10 * 8], rax
			adc rdx, 0
			mov rbp, rdx
			inc r10
			cmp r10, r13
			jb .sm64_x64_lp
		.sm64_x64_end:
			mov @r0, rbp
			pop r14
			pop r13
			pop r12
			pop rbp
			pop rbx
		end
		ret
	end

align 16
bi_shl_u32:
	do
		if_arch aarch64
			// x0 = dst, x1 = src, w2 = nlimbs, x3 = bit_sh (1..31); returns w0 = carry
			mov w2, w2
			mov w9, #0
			cbz x2, .bshl_a64_done
			mov w4, #32
			sub w4, w4, w3
		.bshl_a64_lp:
			ldr w10, [x1], #4
			lsl w11, w10, w3
			orr w11, w11, w9
			str w11, [x0], #4
			lsr w9, w10, w4
			sub x2, x2, #1
			cbnz x2, .bshl_a64_lp
		.bshl_a64_done:
			mov w0, w9
		elseif_arch x86
			if_abi win64_x64
				mov r10, rcx
				mov r11, rdx
				mov edx, r8d
				mov rcx, r9
			else
				mov r10, rdi
				mov r11, rsi
				mov edx, edx
			end
			xor eax, eax
			test rdx, rdx
			jz .bshl_x64_done
			xor r9d, r9d
		.bshl_x64_lp:
			mov eax, [r11]
			mov r8d, eax
			shld eax, r9d, cl
			mov [r10], eax
			mov r9d, r8d
			add r11, 4
			add r10, 4
			dec rdx
			jnz .bshl_x64_lp
			xor eax, eax
			shld eax, r9d, cl
		.bshl_x64_done:
		end
		ret
	end

align 16
bi_shr_u32:
	do
		if_arch aarch64
			cbz x2, .bshr_a64_done
			mov w4, #32
			sub w4, w4, w3
			ldr w9, [x1], #4
		.bshr_a64_lp:
			ldr w10, [x1], #4
			lsr w9, w9, w3
			lsl w11, w10, w4
			orr w9, w9, w11
			str w9, [x0], #4
			mov w9, w10
			sub x2, x2, #1
			cbnz x2, .bshr_a64_lp
		.bshr_a64_done:
		elseif_arch x86
			if_abi win64_x64
				mov r10, rcx
				mov r11, rdx
				mov rdx, r8
				mov rcx, r9
			else
				mov r10, rdi
				mov r11, rsi
			end
			test rdx, rdx
			jz .bshr_x64_done
			xor r8d, r8d
			mov eax, [r11]
		.bshr_x64_lp:
			mov r9d, [r11 + r8 * 4 + 4]
			shrd eax, r9d, cl
			mov [r10 + r8 * 4], eax
			mov eax, r9d
			inc r8
			cmp r8, rdx
			jb .bshr_x64_lp
		.bshr_x64_done:
		end
		ret
	end

align 16
bi_div1_u32:
	do
		if_arch aarch64
			// x0 = dst, x1 = src, w2 = nlimbs, x3 = d; returns x0 = rem
			mov x4, #0
			mov w2, w2
			cbz x2, .bd1_a64_done
		.bd1_a64_lp:
			sub x2, x2, #1
			ldr w9, [x1, x2, lsl #2]
			orr x9, x9, x4, lsl #32
			udiv x10, x9, x3
			msub x4, x10, x3, x9
			str w10, [x0, x2, lsl #2]
			cbnz x2, .bd1_a64_lp
		.bd1_a64_done:
			mov x0, x4
		elseif_arch x86
			if_abi win64_x64
				mov r10d, r8d
				mov r11, r9
				mov r8, rcx
				mov r9, rdx
			else
				mov r8, rdi
				mov r9, rsi
				mov r10d, edx
				mov r11, rcx
			end
			xor edx, edx
			test r10, r10
			jz .bd1_x64_done
		.bd1_x64_lp:
			dec r10
			shl rdx, 32
			mov eax, [r9 + r10 * 4]
			or rax, rdx
			xor edx, edx
			div r11
			mov [r8 + r10 * 4], eax
			test r10, r10
			jnz .bd1_x64_lp
		.bd1_x64_done:
			mov rax, rdx
		end
		ret
	end

align 16
bi_mod1_u32:
	do
		if_arch aarch64
			// x0 = src, w1 = nlimbs, x2 = d; returns x0 = rem
			mov x3, #0
			mov w1, w1
			cbz x1, .bm1_a64_done
		.bm1_a64_lp:
			sub x1, x1, #1
			ldr w9, [x0, x1, lsl #2]
			orr x9, x9, x3, lsl #32
			udiv x10, x9, x2
			msub x3, x10, x2, x9
			cbnz x1, .bm1_a64_lp
		.bm1_a64_done:
			mov x0, x3
		elseif_arch x86
			if_abi win64_x64
				mov r9, rcx
				mov r10d, edx
				mov r11, r8
			else
				mov r9, rdi
				mov r10d, esi
				mov r11, rdx
			end
			xor edx, edx
			test r10, r10
			jz .bm1_x64_done
		.bm1_x64_lp:
			dec r10
			shl rdx, 32
			mov eax, [r9 + r10 * 4]
			or rax, rdx
			xor edx, edx
			div r11
			test r10, r10
			jnz .bm1_x64_lp
		.bm1_x64_done:
			mov rax, rdx
		end
		ret
	end

emit mf.text
emit scan.text
emit scan.text_simd
end
