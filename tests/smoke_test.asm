// tests/smoke_test.asm — Dual-Arch Host Executable Running M0 Core Verification Suite

import "std/host_exe.asm" as host
import "std/os/io.asm" as osio
import "std/mem.asm" as mem
import "std/fmt_float.asm" as fmtf
import "chai/rt.asm" as rt
import "chai/core.asm" as core
import "tests/m0_core_test.asm" as m0

org host.ORG_BASE

emit host.header_wx(entry=host._start, text_end=text_end, mem_end=mem_end)
emit host.start_main(entry_fn=main)

contract host_alloc_extra
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.t0, abi.t1, flags
	stack_max 0
	stack_net 0
end

contract main
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

align 4
host_alloc_extra:
	do
		let ctx @ abi.arg0, r0 @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		addr @t0, extra_used
		t1 = mem64[t0]
		if t1 ~= 0 then
			r0 = 0
			ret
		end
		t1 = 1
		mem64[t0] = t1
		r0 := ctx
		ret
	end

align 4
main:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4
		let r0 @ abi.ret0, rc @ abi.s0
		frame save abi.lr, abi.s0, align 16
			addr @a0, test_vm
			addr @a1, test_heap
			addr @a2, extra_heap
			movi @a3, 524288
			addr @a4, host_alloc_extra
			invoke m0.run_m0_tests
			rc := r0

			if rc == 0 then
				movi @a0, osio.STDOUT_FD
				addr @a1, msg_pass
				movi @a2, 24
				invoke osio.write_all
			else
				movi @a0, osio.STDOUT_FD
				addr @a1, msg_fail
				movi @a2, 24
				invoke osio.write_all
			end
			r0 := rc
		end
		ret
	end

emit core.text
emit rt.text
emit fmtf.text
emit mem.text
emit osio.text
emit m0.text

align 8
msg_pass: byte "PASS: chai m0_core_test\n", 0
msg_fail: byte "FAIL: chai m0_core_test\n", 0
emit m0.rodata
emit core.rodata
emit rt.rodata

align host.PAGE_SIZE
text_end:
emit host.footer

region bss, nobits
	align 16
	extra_used: reserve u64
	test_vm:    reserve u8[core.CHAI_VM_SIZE]
	test_heap:  reserve u8[65536]
	extra_heap: reserve u8[524288]
mem_end:
end
emit bss
