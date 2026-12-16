// bench/measure.asm — Tiny Dual-Arch Freestanding Timer & True Peak RSS Measurer
// Targets: aapcs64, sysv_x64 (Linux ELF64, ~8 KiB, zero libc, zero parent RSS inflation).
// Usage: bench_measure <exe> [args...]
// Emits to stderr: "__MEASURE__ <elapsed_ns> <ru_maxrss_kib> <exit_code>\n"

import "std/host_exe.asm" as host
import "std/abi/linux.asm" as sys
import "std/os/io.asm" as osio
import "std/os/time.asm" as ostime

SIGCHLD   = 17
STDERR_FD = 2

org host.ORG_BASE
emit host.header_wx(entry=host._start, text_end=text_end, mem_end=mem_end)
emit host.start_main(entry_fn=main)

// _divmod10(v) -> (q, rem)
align 4
_divmod10:
if_arch aarch64
	mov x2, #10
	udiv x1, x0, x2
	msub x2, x1, x2, x0
	mov x0, x1
	mov x1, x2
	ret
elseif_arch x86
	mov rax, rdi
	xor edx, edx
	mov rcx, 10
	div rcx
	ret
end

align 4
_sys_clone:
if_arch aarch64
	mov x0, #SIGCHLD
	mov x1, #0
	mov x2, #0
	mov x3, #0
	mov x4, #0
	mov x8, #sys.SYS_CLONE
	svc #0
	ret
elseif_arch x86
	mov rdi, SIGCHLD
	xor esi, esi
	xor edx, edx
	xor r10d, r10d
	xor r8d, r8d
	mov eax, sys.SYS_CLONE
	syscall
	ret
end

align 4
_sys_execve:
if_arch aarch64
	mov x8, #sys.SYS_EXECVE
	svc #0
	mov x0, #127
	mov x8, #sys.SYS_EXIT_GROUP
	svc #0
	ret
elseif_arch x86
	mov eax, sys.SYS_EXECVE
	syscall
	mov edi, 127
	mov eax, sys.SYS_EXIT_GROUP
	syscall
	ret
end

align 4
_sys_wait4:
if_arch aarch64
	mov x8, #sys.SYS_WAIT4
	svc #0
	ret
elseif_arch x86
	mov r10, rcx
	mov eax, sys.SYS_WAIT4
	syscall
	ret
end

// fmt_u64(val, dst) -> len
align 4
fmt_u64:
	do
		let v @ abi.s0, dst @ abi.s1, n @ abi.s2, q @ abi.t0, rem @ abi.t1
		let a0 @ abi.arg0, a1 @ abi.arg1, r0 @ abi.ret0, r1 @ abi.ret1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, locals(tmp: u8[32]), align 16
			v := a0
			dst := a1
			if v == 0 then
				rem = 48
				mem8[dst] = rem
				r0 = 1
				goto .done
			end
			n = 0
			while v >u 0 do
				a0 := v
				invoke _divmod10
				v := r0
				rem := r1
				rem += 48
				addr_stack @q, frame.tmp
				mem8[q + n] = rem
				n += 1
			end
			r0 = 0
			while r0 <u n do
				q := n
				q -= 1
				q -= r0
				addr_stack @rem, frame.tmp
				rem = mem8[rem + q]
				mem8[dst + r0] = rem
				r0 += 1
			end
		.done:
		end
		ret
	end

align 4
main:
	do
		let argc @ abi.s0, argv @ abi.s1, envp @ abi.s2, t0 @ abi.s3, pid @ abi.s4
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let r0 @ abi.ret0, p0 @ abi.t0, p1 @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, locals(st: u64, rusage: u8[144], out: u8[96]), align 16
			argc := a0
			argv := a1
			envp := a2
			if argc <u 2 then
				r0 = 2
				goto .exit
			end

			invoke ostime.clock_monotonic_ns
			t0 := r0

			invoke _sys_clone
			pid := r0

			if pid == 0 then
				a1 := argv
				a1 += 8
				a0 = mem64[a1]
				a2 := envp
				invoke _sys_execve
			end

			a0 := pid
			addr_stack @a1, frame.st
			a2 = 0
			addr_stack @a3, frame.rusage
			invoke _sys_wait4

			invoke ostime.clock_monotonic_ns
			r0 -= t0
			t0 := r0

			addr_stack @argv, frame.out
			addr @p0, prefix_str
			p1 = 0
			while p1 <u 12 do
				a0 = mem8[p0 + p1]
				mem8[argv + p1] = a0
				p1 += 1
			end
			argc = 12

			a0 := t0
			a1 := argv
			a1 += argc
			invoke fmt_u64
			argc += r0
			p0 = 32
			mem8[argv + argc] = p0
			argc += 1

			addr_stack @p0, frame.rusage
			a0 = mem64[p0 + 32]
			a1 := argv
			a1 += argc
			invoke fmt_u64
			argc += r0
			p0 = 32
			mem8[argv + argc] = p0
			argc += 1

			a0 = mem64[stack + frame.st]
			a0 >>= 8
			a0 &= 255
			a1 := argv
			a1 += argc
			invoke fmt_u64
			argc += r0
			p0 = 10
			mem8[argv + argc] = p0
			argc += 1

			movi @a0, STDERR_FD
			a1 := argv
			a2 := argc
			invoke osio.write_all
			r0 = 0
		.exit:
		end
		ret
	end

emit osio.text
emit ostime.text

align 8
prefix_str: byte "__MEASURE__ ", 0

align host.PAGE_SIZE
text_end:
emit host.footer
mem_end:
