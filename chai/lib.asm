// chai/lib.asm — Chai Python 3 Runtime Public Embedding API
// Zero-byte-on-import (`region rodata` + `region text`) with zero-byte `alias` exports.
// Freestanding, OS-agnostic, zero libc, zero mutable global state.
//
// hydro: const CHAI_VM_SIZE: u64 = 768
// hydro: const CHAI_STATUS_OK: i32 = 0
// hydro: const CHAI_STATUS_SYNTAX_ERR: i32 = 1
// hydro: const CHAI_STATUS_RUNTIME_ERR: i32 = 2
// hydro: const CHAI_STATUS_FUEL: i32 = 3
// hydro: const CHAI_STATUS_OOM: i32 = 4
//
// hydro: function chai_init(vm: *u8, heap_ptr: *u8, heap_bytes: u64): i32
// hydro: function chai_eval(vm: *u8, src_ptr: *const u8, src_len: u64, disasm_only: u32): (u64, i32)
// hydro: function chai_destroy(vm: *u8)
// hydro: function chai_set_host_ctx(vm: *u8, ctx: u64)
// hydro: function chai_set_host_native_hook(vm: *u8, fn_ptr: u64)
// hydro: function chai_register_native(vm: *u8, name_ptr: *const u8, name_len: u64, native_id: u32): i32
// hydro: function chai_call_global(vm: *u8, name_ptr: *const u8, name_len: u64, args: *const u64, argc: u32): (u64, i32)
// hydro: function chai_set_page_hooks(vm: *u8, alloc_fn: u64, free_fn: u64)
// hydro: function chai_set_write_hooks(vm: *u8, write_fn: u64, write_err_fn: u64)
// hydro: function chai_set_output(vm: *u8, buf: *u8, cap: u64)
// hydro: function chai_get_output_len(vm: *const u8): u64
// hydro: function chai_set_fuel(vm: *u8, fuel_limit: u64)
// hydro: function chai_set_max_memory(vm: *u8, max_bytes: u64)
// hydro: function chai_set_hash_seed(vm: *u8, k0: u64, k1: u64)
// hydro: function chai_gc_collect(vm: *u8)
// hydro: function chai_format_exception(vm: *u8, dst: *u8, cap: u64): u64

module_version 1, 0, 0

import "layout.asm" as layout
import "std/mem.asm" as mem
import "std/fmt_float.asm" as fmtf
import "std/crypto/sha256.asm" as sha256
import "std/crypto/sha512.asm" as sha512
import "std/crypto/sha3.asm" as sha3
import "std/crypto/blake2b.asm" as blake2b
import "std/crypto/blake2s.asm" as blake2s
import "std/crypto/pbkdf2.asm" as pbkdf2
import "std/enc/bitstream.asm" as bitstream
import "std/enc/codec.asm" as codec
import "std/enc/range_coder.asm" as range_coder
import "std/enc/transforms.asm" as transforms
import "std/hash/crc.asm" as crc_mod
import "std/hash/crc32.asm" as crc32_mod
import "std/compress/deflate.asm" as deflate
import "std/compress/gzip.asm" as gzip_mod
import "std/compress/bzip2.asm" as bzip2_mod
import "std/compress/lzma.asm" as lzma_mod
import "std/unicode.asm" as unicode
import "chai/rt.asm" as rt
import "chai/jit_rt.asm" as jrt
import "chai/core.asm" as core
import "chai/bigint.asm" as bi
import "chai/lexer.asm" as lex
import "chai/parser.asm" as par
import "chai/comp.asm" as comp
import "chai/cbc.asm" as cbc
import "chai/vm.asm" as vm
import "chai/re_vm.asm" as re_vm
import "chai/stdlib.asm" as stdlib
import "chai/jit_a64.asm" as jita64
import "chai/jit_x64.asm" as jitx64

CHAI_VM_SIZE            = layout.VM_SIZE
CHAI_STATUS_OK          = 0
CHAI_STATUS_SYNTAX_ERR  = 1
CHAI_STATUS_RUNTIME_ERR = 2
CHAI_STATUS_FUEL        = 3
CHAI_STATUS_OOM         = 4
CHAI_EXC_TYPE           = 3
CHAI_EXC_VALUE          = 4
CHAI_EXC_RUNTIME        = 11

alias chai_eval             = vm.vm_eval
alias chai_run_module       = vm.vm_run_module
alias chai_format_exception = vm.vm_format_exception
alias chai_destroy          = core.core_destroy
alias chai_set_host_ctx     = core.core_set_host_ctx
alias chai_set_host_native_hook = core.core_set_host_native_hook
alias chai_call_global      = vm.vm_call_global
alias chai_set_page_hooks   = core.core_set_page_hooks
alias chai_set_write_hooks  = core.core_set_write_hooks
alias chai_set_output       = core.core_set_output
alias chai_get_output_len   = core.core_get_output_len
alias chai_set_fuel         = core.core_set_fuel
alias chai_set_max_memory   = core.core_set_max_memory
alias chai_set_hash_seed    = core.core_set_hash_seed
alias chai_set_time_hooks   = core.core_set_time_hooks
alias chai_set_read_file_hook = core.core_set_read_file_hook
alias chai_set_write_file_hook = core.core_set_write_file_hook
alias chai_set_host_ops_hook  = core.core_set_host_ops_hook
alias chai_set_cpy_load_hook  = core.core_set_cpy_load_hook
alias chai_set_executable     = core.core_set_executable
alias chai_push_argv        = core.core_push_argv
alias chai_set_env_entry    = core.core_set_env_entry
alias chai_set_jit_hooks    = core.core_set_jit_hooks
alias chai_set_host_dispatch = core.core_set_host_dispatch
alias chai_new_module       = core.core_new_module
alias chai_register_native  = vm.vm_register_host_native
alias chai_raise            = core.core_raise_bytes
alias chai_val_from_i48     = core.val_from_i48
alias chai_val_as_i64       = core.val_as_i64
alias chai_val_from_f64_bits = core.val_from_f64_bits
alias chai_str_new_bytes    = core.str_new_bytes
alias chai_raw_alloc        = core.raw_alloc
alias chai_gc_collect       = core.gc_collect
alias chai_set_cli_flags    = core.core_set_cli_flags
alias chai_prepend_sys_path = core.core_prepend_sys_path
alias chai_run_repl         = vm.vm_run_repl
alias chai_get_exit_code    = vm.vm_get_exit_code

contract _chai_bind_jit
	inputs    abi.arg0
	outputs   none
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

contract chai_init
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

region rodata
	emit rt.rodata
	emit re_vm.rodata
	emit stdlib.rodata
	emit vm.rodata
	emit comp.rodata
	emit par.rodata
	emit lex.rodata
	emit bi.rodata
	emit core.rodata
	emit sha512.rodata
	emit codec.rodata
	emit crc_mod.rodata
	emit crc32_mod.rodata
	emit deflate.rodata
	emit bzip2_mod.rodata
	emit unicode.rodata
	emit unicode.rodata_props
end

region text

align 4
_chai_bind_jit:
if_arch aarch64
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			addr @a1, jita64.jit_compile_a64
			invoke core.core_set_jit_compiler
		end
		ret
	end
elseif_arch x86
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			addr @a1, jitx64.jit_compile_x64
			invoke core.core_set_jit_compiler
		end
		ret
	end
end

align 4
chai_init:
	do
		let vm_p @ abi.s0
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, r0 @ abi.ret0
		frame save abi.lr, abi.s0, align 16
			vm_p := a0
			invoke core.core_init
			if r0 ~= 0 then
				goto .done
			end
			a0 := vm_p
			invoke vm.vm_init_builtins
			a0 := vm_p
			addr @a1, vm.vm_custom_hash_cb
			addr @a2, vm.vm_custom_eq_cb
			invoke core.core_set_custom_hooks
			a0 := vm_p
			addr @a1, stdlib.stdlib_load_module
			addr @a2, stdlib.stdlib_call_native
			invoke core.core_set_stdlib_hooks
			// Register Tier-1 JIT helper callbacks
			a0 := vm_p
			a1 = 0
			addr @a2, vm.vm_jit_load_global
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 1
			addr @a2, vm.vm_jit_store_global
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 2
			addr @a2, vm.vm_jit_get_iter
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 3
			addr @a2, vm.vm_jit_for_iter
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 4
			addr @a2, vm.vm_jit_binop
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 5
			addr @a2, vm.vm_jit_cmp
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 6
			addr @a2, vm.vm_jit_get_attr
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 7
			addr @a2, vm.vm_jit_set_attr
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 8
			addr @a2, vm.vm_jit_get_subscr
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 9
			addr @a2, vm.vm_jit_set_subscr
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 10
			addr @a2, vm.vm_jit_call_gen
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 11
			addr @a2, vm.vm_jit_list_append
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 12
			addr @a2, vm.vm_jit_build_seq
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 13
			addr @a2, vm.vm_jit_del_subscr
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 14
			addr @a2, vm.vm_jit_slow_op
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 15
			addr @a2, vm.vm_jit_for_iter_u2
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 16
			addr @a2, vm.vm_jit_load_method
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 17
			addr @a2, vm.vm_jit_call_method
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 18
			addr @a2, vm.vm_jit_fast_exc
			invoke core.core_set_jit_helper
			a0 := vm_p
			a1 = 19
			addr @a2, vm.vm_jit_call_kw
			invoke core.core_set_jit_helper
			a0 := vm_p
			invoke _chai_bind_jit
			r0 = 0
		.done:
		end
		ret
	end

	if_arch aarch64
		emit jita64.text
	elseif_arch x86
		emit jitx64.text
	end
	emit jrt.text
	emit re_vm.text
	emit stdlib.text
	emit vm.text
	emit cbc.text
	emit comp.text
	emit par.text
	emit lex.text
	emit bi.text
	emit core.text
	emit sha256.text
	emit sha512.text
	emit sha3.text
	emit blake2b.text
	emit blake2s.text
	emit pbkdf2.text
	emit bitstream.text
	emit codec.text
	emit range_coder.text
	emit transforms.text
	emit crc_mod.text
	emit crc32_mod.text
	emit deflate.text
	emit gzip_mod.text
	emit bzip2_mod.text
	emit lzma_mod.text
	emit unicode.text
	emit unicode.text_props
	emit fmtf.text
	emit mem.text
	emit rt.text
end
