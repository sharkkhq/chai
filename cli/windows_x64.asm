// Keep the VM, generated JIT code and six-argument codecs on one ABI.
org 0
import "chai/layout.asm" as layout
import "windows_host.asm" as windows
import "windows_os.asm" as winops
import "std/os/io.asm" as osio
import "std/os/net.asm" as osnet
import "std/os/fs.asm" as osfs
import "std/os/vm.asm" as osvm
import "std/os/time.asm" as ostime
import "std/crypto/random.asm" as osrand
emit windows.header(entry_fn=run_core, memory_end=mem_end)

// The embedded image is verified separately with CHAI_WINDOWS_CORE.
contract core_entry // advise:abi sysv_x64
	callback
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract run_core
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
run_core:
	push rdi
	push rsi
	sub rsp, 168
	movdqu [rsp], xmm6
	movdqu [rsp + 16], xmm7
	movdqu [rsp + 32], xmm8
	movdqu [rsp + 48], xmm9
	movdqu [rsp + 64], xmm10
	movdqu [rsp + 80], xmm11
	movdqu [rsp + 96], xmm12
	movdqu [rsp + 112], xmm13
	movdqu [rsp + 128], xmm14
	movdqu [rsp + 144], xmm15
	mov rdi, rcx
	mov rsi, rdx
	mov rdx, r8
	call core_entry
	movdqu xmm6, [rsp]
	movdqu xmm7, [rsp + 16]
	movdqu xmm8, [rsp + 32]
	movdqu xmm9, [rsp + 48]
	movdqu xmm10, [rsp + 64]
	movdqu xmm11, [rsp + 80]
	movdqu xmm12, [rsp + 96]
	movdqu xmm13, [rsp + 112]
	movdqu xmm14, [rsp + 128]
	movdqu xmm15, [rsp + 144]
	add rsp, 168
	pop rsi
	pop rdi
	ret

align 16
core_entry:
	incbin "../build/chai_windows_core.bin"
targets:
	qword osvm.alloc_rw-targets, osvm.free-targets, osvm.remap-targets
	qword osvm.jit_alloc-targets, osvm.jit_write_begin-targets, osvm.jit_seal-targets, osvm.jit_free-targets
	qword ostime.clock_monotonic_ns-targets, ostime.clock_realtime_ns-targets
	qword osfs.open_ro-targets, osfs.close-targets, osfs.write_file_all-targets
	qword osio.read-targets, osio.write_all-targets, osio.isatty-targets
	qword osrand.fill_bytes-targets, winops.dispatch-targets, cli_vm-targets
	qword osnet.send_all-targets, osnet.recv_some-targets
emit windows.footer
region bss, nobits
cli_vm:
	reserve u8[layout.VM_SIZE + 4096]
	align 4096
mem_end:
end
emit bss
