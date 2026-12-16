// tests/exe_smoke.asm — Dual-Arch Freestanding EXE1 Smoke Binary (Ruby OS target)
// Proves full Chai Python 3 evaluation in a zero-OS strict-W^X EXE1 binary!

import "chai/lib.asm" as chai

export _start

region rodata, alloc, align=8
	smoke_src: byte "print(sum([x * x for x in range(10)]))", 0
	smoke_len = 38
	emit chai.rodata
end

region bss, write, nobits, align=16
	smoke_vm:   reserve u8[chai.CHAI_VM_SIZE]
	smoke_heap: reserve u8[262144]
	smoke_out:  reserve u8[256]
end

region text, exec, align=16
_start:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			addr @a0, smoke_vm
			addr @a1, smoke_heap
			movi @a2, 262144
			invoke chai.chai_init

			addr @a0, smoke_vm
			addr @a1, smoke_out
			movi @a2, 256
			invoke chai.chai_set_output

			addr @a0, smoke_vm
			addr @a1, smoke_src
			movi @a2, smoke_len
			movi @a3, 0
			invoke chai.chai_eval

			addr @a0, smoke_vm
			invoke chai.chai_destroy
		end
		ret
	end
	emit chai.text
end
