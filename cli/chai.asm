// cli/chai.asm — Cross-Platform Standalone Chai Python 3 CLI
// Targets: sysv_x64, aapcs64 (Linux ELF64), darwin_a64, darwin_x64 (macOS Mach-O),
//          win64_x64, win64_a64 (Windows PE32+).
//
// Usage:
//   chai -c <code>           Execute Python code string
//   chai -m <mod> [args...]  Run library module as a script
//   chai -                   Read and execute Python from stdin
//   chai                      Interactive REPL on a tty, else read stdin
//   chai <script.py>         Read and execute Python file
//   Options: CPython 3.12-compatible flags (-c -m -i -B -E -I -O -q -s -S -P
//            -u -v -V -W -X -h -?) plus --disasm, --fuel <N>, --max-memory <N>,
//            --version, --help, and "--" end-of-options.

import "chai/lib.asm" as chai
import "chai/tls_host.asm" as tlshost
if_const cli_defined(CHAI_WINDOWS_CORE)
	import "windows_bridge.asm" as osio
	import "windows_bridge.asm" as osfs
	import "windows_bridge.asm" as osvm
	import "windows_bridge.asm" as ostime
	import "windows_bridge.asm" as osrand
	import "windows_bridge.asm" as winops
	org 0
	jmp main
elseif_abi win64
	org 0
	import "windows_host.asm" as windows
	import "windows_os.asm" as winops
	import "std/os/io.asm" as osio
	import "std/os/fs.asm" as osfs
	import "std/os/vm.asm" as osvm
	import "std/os/time.asm" as ostime
	import "std/crypto/random.asm" as osrand
	emit windows.header(entry_fn=main, memory_end=mem_end)
else
	import "std/host_exe.asm" as host
	import "std/os/io.asm" as osio
	import "std/os/fs.asm" as osfs
	import "std/os/proc.asm" as osproc
	import "std/os/net.asm" as osnet
	import "std/os/vm.asm" as osvm
	import "std/os/time.asm" as ostime
	import "std/crypto/random.asm" as osrand
	import "chai/os_host.asm" as oshost
	org host.ORG_BASE
	emit host.header_wx(entry=host._start, text_end=text_end, mem_end=mem_end)
	emit host.start_main(entry_fn=main)
end

STDIN_FD        = 0
STDOUT_FD       = 1
STDERR_FD       = 2
INIT_HEAP_BYTES = 1048576  // 1 MiB initial heap (grows dynamically via osvm.alloc_rw)

contract host_alloc_pages
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_free_pages
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_write_stdout
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_write_stderr
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_now_ms
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_mono_ns
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_read_file
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_write_file
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_os_dispatch
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_jit_alloc
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_jit_write_begin
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_jit_seal
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract host_jit_free
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract _write_fd
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract cstr_len
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.arg0, abi.t0, abi.t1, flags
	stack_max 0
	stack_net 0
end

contract cstr_eq
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.arg0, abi.arg1, abi.t0, abi.t1, flags
	stack_max 0
	stack_net 0
end

contract parse_u64
	inputs    abi.arg0
	outputs   abi.ret0, abi.ret1
	clobbers  abi.arg0, abi.arg1, abi.arg2, abi.t0, abi.t1, flags
	stack_max 0
	stack_net 0
end

contract read_all_fd
	inputs    abi.arg0
	outputs   abi.ret0, abi.ret1
	clobbers  abi.volatile, flags
	stack_net 0
end

contract write_cstr
	inputs    abi.arg0, abi.arg1
	outputs   none
	clobbers  abi.volatile, flags
	stack_net 0
end

contract push_argv_cstr
	inputs    abi.arg0, abi.s5
	outputs   none
	clobbers  abi.volatile, flags
	stack_net 0
end

contract _setup
	inputs none
	outputs abi.ret0
	clobbers abi.volatile_gp, flags
	stack_net 0
end

contract main
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

// ---- Host OS Callbacks ----

align 4
host_alloc_pages:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a0 := a1
			invoke osvm.alloc_rw
		end
		ret
	end

align 4
host_free_pages:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a0 := a1
			a1 := a2
			invoke osvm.free
		end
		ret
	end

align 4
host_mono_ns:
	do
		frame save abi.lr, align 16
			invoke ostime.clock_monotonic_ns
		end
		ret
	end

align 4
host_jit_alloc:
	do
		frame save abi.lr, align 16
			invoke osvm.jit_alloc
		end
		ret
	end

align 4
host_jit_write_begin:
	do
		let a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 = 0
			invoke osvm.jit_write_begin
		end
		ret
	end

align 4
host_jit_seal:
	do
		let a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 = 0
			invoke osvm.jit_seal
		end
		ret
	end

align 4
host_jit_free:
	do
		frame save abi.lr, align 16
			invoke osvm.jit_free
		end
		ret
	end

align 4
host_now_ms:
	do
		let r0 @ abi.ret0, t0 @ abi.t0
		frame save abi.lr, align 16
			invoke ostime.clock_realtime_ns
			if_arch aarch64
				movi @t0, 1000000
				udiv @r0, @r0, @t0
			elseif_arch x86
				xor edx, edx
				mov @t0, 1000000
				div @t0
			end
		end
		ret
	end

// host_write_file(path_cstr, data_ptr, data_len) -> 0 or -errno
align 4
host_write_file:
	do
		frame save abi.lr, align 16
			invoke osfs.write_file_all
		end
		ret
	end

// host_os_dispatch(envp, op, args_ptr) -> i64
align 4
host_os_dispatch:
	do
		let op @ abi.arg1, args @ abi.arg2
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, t0 @ abi.t0
		if op == 35 then
			a0 := args
			tail_invoke tlshost.tls_connect
		elseif op == 36 then
			t0 := args
			a0 = mem64[t0]
			a1 = mem64[t0 + 8]
			a2 = mem64[t0 + 16]
			tail_invoke tlshost.tls_send
		elseif op == 37 then
			t0 := args
			a0 = mem64[t0]
			a1 = mem64[t0 + 8]
			a2 = mem64[t0 + 16]
			tail_invoke tlshost.tls_recv
		elseif op == 38 then
			a0 = mem64[args]
			tail_invoke tlshost.tls_close
		elseif op == 39 then
			a0 = mem64[args]
			tail_invoke tlshost.tls_cipher
		end
		tail_invoke _platform_dispatch
	end

if_const cli_defined(CHAI_WINDOWS_CORE)
	alias _platform_dispatch = winops.dispatch
elseif_abi win64
	alias _platform_dispatch = winops.dispatch
else
contract _platform_dispatch
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile_gp, flags
	stack_net 0
end
align 4
_platform_dispatch:
	do
		let envp @ abi.s0, op @ abi.s1, args @ abi.s2
		let out_p @ abi.s3, out_cap @ abi.s4, out_pos @ abi.s5
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4
		let r0 @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, abi.s5, locals(walker: u8[48], ent: u8[24]), align 16
			envp := a0
			op := a1
			args := a2
			if op == 1 then
				a0 = mem64[args + 0]
				invoke osfs.exists
			elseif op == 2 then
				a0 = mem64[args + 0]
				invoke osfs.is_dir
			elseif op == 3 then
				a0 = mem64[args + 0]
				invoke osfs.file_size
			elseif op == 4 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke osfs.mkdir
			elseif op == 5 then
				a0 = mem64[args + 0]
				invoke osfs.rmdir
			elseif op == 6 then
				a0 = mem64[args + 0]
				invoke osfs.remove
			elseif op == 7 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke osfs.rename
			elseif op == 8 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke osfs.getcwd
			elseif op == 9 then
				a0 = mem64[args + 0]
				invoke osfs.chdir
			elseif op == 10 then
				// listdir(path, out_buf, out_cap, scratch_16k) -> NUL-separated basenames
				out_p = mem64[args + 8]
				out_cap = mem64[args + 16]
				out_pos = 0
				addr_stack @a0, frame.walker
				a1 = mem64[args + 0]
				a2 = mem64[args + 24]
				movi @a3, 16384
				movi @a4, 1
				invoke osfs.dir_walk_init
				if r0 <s 0 then
					goto .done
				end
				repeat
					addr_stack @a0, frame.walker
					addr_stack @a1, frame.ent
					invoke osfs.dir_walk_next
					if r0 <=s 0 then
						break
					end
					// Extract basename from ent.path_ptr[0..ent.path_len]
					t0 = mem64[stack + frame.ent + 0]
					t1 = mem32[stack + frame.ent + 8]
					a3 := t1
					while a3 >u 0 do
						a0 := a3
						a0 -= 1
						a1 = mem8[t0 + a0]
						if a1 == 47 then
							break
						end
						if a1 == 92 then
							break
						end
						a3 -= 1
					end
					// basename is t0 + a3 .. t0 + t1 (length = t1 - a3)
					t0 += a3
					t1 -= a3
					a0 := out_pos
					a0 += t1
					a0 += 1
					if a0 <=u out_cap then
						a1 = 0
						while a1 <u t1 do
							a2 = mem8[t0 + a1]
							mem8[out_p + out_pos] = a2
							out_pos += 1
							a1 += 1
						end
						a2 = 0
						mem8[out_p + out_pos] = a2
						out_pos += 1
					end
				until out_pos >u out_cap
				addr_stack @a0, frame.walker
				invoke osfs.dir_walk_close
				r0 := out_pos
			elseif op == 11 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke osrand.fill_bytes
			elseif op == 12 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 := envp
				a3 = mem64[args + 16]
				invoke osproc.spawn_io
			elseif op == 13 then
				a0 = mem64[args + 0]
				a1 := envp
				a2 = mem64[args + 8]
				a3 = mem64[args + 16]
				invoke osproc.find_on_path
			elseif op == 14 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke osio.read
			elseif op == 15 then
				a0 = mem64[args + 0]
				invoke osio.isatty
			elseif op == 16 then
				movi @a0, STDERR_FD
				a1 = mem64[args + 0]
				a2 = mem64[args + 8]
				invoke osio.write_all
			elseif op == 20 then
				a0 = mem64[args + 0]
				invoke osnet.resolve_ipv4
			elseif op == 21 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke osnet.tcp_listen
			elseif op == 22 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke osnet.tcp_accept
			elseif op == 23 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke osnet.tcp_connect
			elseif op == 24 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke osnet.send_all
			elseif op == 25 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke osnet.recv_some
			elseif op == 26 then
				a0 = mem64[args + 0]
				invoke osnet.close
			elseif op == 27 then
				a0 = mem64[args + 0]
				invoke osnet.local_port
			elseif op == 28 then
				invoke osnet.udp_socket
			elseif op == 29 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke osnet.udp_bind
			elseif op == 30 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke osnet.set_nonblock
			elseif op == 50 then
				a0 := args
				a1 := envp
				invoke oshost.proc_spawn
			elseif op == 51 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke oshost.proc_wait
			elseif op == 52 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke oshost.proc_kill
			elseif op == 53 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke oshost.fd_write
			elseif op == 54 then
				a0 = mem64[args + 0]
				invoke oshost.fd_close
			elseif op == 55 then
				a0 := args
				invoke oshost.poll_wait
			elseif op == 56 then
				a0 = mem64[args + 0]
				invoke oshost.fd_create_temp
			elseif op == 57 then
				a0 = mem64[args + 0]
				invoke oshost.pipe_create
			elseif op == 58 then
				invoke oshost.get_pid
			elseif op == 59 then
				a0 = mem64[args + 0]
				invoke oshost.os_ids
			elseif op == 60 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke oshost.os_flock
			elseif op == 61 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke oshost.os_fcntl
			elseif op == 62 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke oshost.os_ioctl
			elseif op == 63 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke oshost.os_rusage
			elseif op == 64 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke oshost.os_rlimit
			elseif op == 65 then
				a0 = mem64[args + 0]
				invoke oshost.os_mmap
			elseif op == 66 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				invoke oshost.os_munmap
			else
				r0 = -1
			end
		.done:
		end
		ret
	end

end

// host_read_file(vm_ptr, path_cstr, path_len) -> (raw_alloc_buf, len) or (0, -1)
// Includes EMFILE (-24) retry after GC collect!
align 4
host_read_file:
	do
		let vm_p @ abi.s0, path_p @ abi.s1, fd @ abi.s2, tmp_buf @ abi.s3, flen @ abi.s4
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		let r0 @ abi.ret0, r1 @ abi.ret1, t0 @ abi.t0, t1 @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, align 16
			vm_p := a0
			path_p := a1
			a0 := path_p
			invoke osfs.open_ro
			t0 = 0
			t0 -= 24
			if r0 == t0 then
				// EMFILE: run GC to reclaim finalizable handles and retry once
				a0 := vm_p
				invoke chai.chai_gc_collect
				a0 := path_p
				invoke osfs.open_ro
			end
			if r0 <s 0 then
				r0 = 0
				r1 = -1
				goto .done
			end
			fd := r0
			a0 := fd
			invoke read_all_fd
			tmp_buf := r0
			flen := r1
			a0 := fd
			invoke osfs.close
			if tmp_buf == 0 then
				r0 = 0
				r1 = -1
				goto .done
			end
			a0 := vm_p
			a1 := flen
			a1 += 1
			invoke chai.chai_raw_alloc
			if r0 == 0 then
				fd = 0
				goto .release
			end
			// Copy flen bytes from tmp_buf to r0
			t0 = 0
			while t0 <u flen do
				t1 = mem8[tmp_buf + t0]
				mem8[r0 + t0] = t1
				t0 += 1
			end
			t1 = 0
			mem8[r0 + flen] = t1
			// Free temporary osvm buffer allocated by read_all_fd
			fd := r0 // preserve returned raw_alloc buf in fd
		.release:
			movi @a1, 65536
			t0 := flen
			t0 += 4095
			while a1 <u t0 do
				a1 <<= 1
			end
			a0 := tmp_buf
			invoke osvm.free
			r0 := fd
			r1 := flen
			if fd == 0 then
				r1 = -1
			end
		.done:
		end
		ret
	end

align 4
_write_fd:
	do
		frame save abi.lr, align 16
			invoke osio.write_all
		end
		ret
	end

align 4
host_write_stdout:
	do
		let a0 @ abi.arg0
		frame save abi.lr, align 16
			movi @a0, STDOUT_FD
			invoke osio.write_all
		end
		ret
	end

align 4
host_write_stderr:
	do
		let a0 @ abi.arg0
		frame save abi.lr, align 16
			movi @a0, STDERR_FD
			invoke osio.write_all
		end
		ret
	end

// ---- Small Helpers ----

align 4
cstr_len:
	do
		let p @ abi.arg0, r0 @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		t0 := p
		r0 = 0
		repeat
			t1 = mem8[t0]
			if t1 == 0 then
				break
			end
			t0 += 1
			r0 += 1
		until t1 == 0
		ret
	end

align 4
cstr_eq:
	do
		let p1 @ abi.arg0, p2 @ abi.arg1, r0 @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		repeat
			t0 = mem8[p1]
			t1 = mem8[p2]
			if t0 ~= t1 then
				r0 = 0
				ret
			end
			if t0 == 0 then
				r0 = 1
				ret
			end
			p1 += 1
			p2 += 1
		until t0 == 0
		r0 = 1
		ret
	end

// parse_u64(cstr) -> (r0: val, r1: 1 if valid non-empty decimal without overflow else 0)
align 4
parse_u64:
	do
		let p @ abi.arg0, cur @ abi.arg1, max10 @ abi.arg2, r0 @ abi.ret0, r1 @ abi.ret1, t0 @ abi.t0, t1 @ abi.t1
		cur := p
		t0 = mem8[cur]
		if t0 == 0 then
			r0 = 0
			r1 = 0
			ret
		end
		movi @max10, 1844674407370955161
		r0 = 0
		repeat
			t0 = mem8[cur]
			if t0 == 0 then
				r1 = 1
				ret
			end
			if t0 <u 48 then
				r0 = 0
				r1 = 0
				ret
			end
			if t0 >u 57 then
				r0 = 0
				r1 = 0
				ret
			end
			t0 -= 48
			if r0 >u max10 then
				r0 = 0
				r1 = 0
				ret
			end
			if r0 == max10 then
				if t0 >u 5 then
					r0 = 0
					r1 = 0
					ret
				end
			end
			t1 := r0
			r0 <<= 3
			t1 <<= 1
			r0 += t1
			r0 += t0
			cur += 1
		until t0 == 255
		r1 = 1
		ret
	end

// read_all_fd(fd) -> (buf_ptr, len)
align 4
read_all_fd:
	do
		let fd @ abi.s0, buf @ abi.s1, cap @ abi.s2, len @ abi.s3, ncap @ abi.s4
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		let r0 @ abi.ret0, r1 @ abi.ret1, t0 @ abi.t0
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, align 16
			fd := a0
			movi @cap, 65536
			a0 := cap
			invoke osvm.alloc_rw
			if r0 == 0 then
				r0 = 0
				r1 = 0
				goto .done
			end
			buf := r0
			len = 0
			repeat
				t0 := cap
				t0 -= len
				if t0 <u 4095 then
					ncap := cap
					ncap <<= 1
					a0 := buf
					a1 := cap
					a2 := ncap
					invoke osvm.remap
					if r0 == 0 then
						a0 := buf
						a1 := cap
						invoke osvm.free
						r0 = 0
						r1 = 0
						goto .done
					end
					buf := r0
					cap := ncap
					t0 := cap
					t0 -= len
				end
				a0 := fd
				a1 := buf
				a1 += len
				a2 := t0
				invoke osio.read
				if r0 <s 0 then
					a0 := buf
					a1 := cap
					invoke osvm.free
					r0 = 0
					r1 = 0
					goto .done
				elseif r0 == 0 then
					break
				end
				len += r0
			until r0 <=s 0
			r0 := buf
			r1 := len
		.done:
		end
		ret
	end

// write_cstr(fd, cstr)
align 4
write_cstr:
	do
		let fd @ abi.s0, s @ abi.s1
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		let r0 @ abi.ret0
		frame save abi.lr, abi.s0, abi.s1, align 16
			fd := a0
			s := a1
			a0 := s
			invoke cstr_len
			a2 := r0
			a1 := s
			a0 := fd
			invoke _write_fd
		end
		ret
	end

// push_argv_cstr(cstr) — append C string to sys.argv
align 4
push_argv_cstr:
	do
		let s @ abi.s0, vm_base @ abi.s5
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		let r0 @ abi.ret0
		frame save abi.lr, abi.s0, align 16
			s := a0
			a0 := s
			invoke cstr_len
			a2 := r0
			a1 := s
			a0 := vm_base
			invoke chai.chai_push_argv
		end
		ret
	end

align 4
_setup:
if_const cli_defined(CHAI_WINDOWS_CORE)
	lea rax, [rel winops.targets]
	add rax, [rax + 17 * 8]
	ret
elseif_abi win64
	do
		let result @ abi.ret0
		addr @result, cli_vm
		ret
	end
else
	do
		let a0 @ abi.arg0, result @ abi.ret0
		frame save abi.lr, align 16
			a0 = 1
			invoke oshost.sigpipe_set
			addr @result, cli_vm
		end
		ret
	end
end

// ---- Main Entry ----

align 4
main:
	do
		let argc @ abi.s0, argv @ abi.s1, arg_i @ abi.s2, j @ abi.s3, arg @ abi.s4, vm_base @ abi.s5
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4
		let r0 @ abi.ret0, r1 @ abi.ret1, t0 @ abi.t0, t1 @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, abi.s5, locals(disasm: u64, fuel: u64, max_mem: u64, from_stdin: u64, file_path: u64, mod_name: u64, envp_p: u64, argv_start: u64, heap_ptr: u64, seed0: u64, seed1: u64, cli_flags: u64, cli_opt: u64, ver_cnt: u64, is_dash_c: u64, run_repl: u64, exit_code: u64, was_sys_exit: u64, stop_parse: u64, src_ptr: u64, src_len: u64), align 16
			argc := a0
			argv := a1
			mem64[stack + frame.envp_p] = a2
			invoke _setup
			vm_base := r0
			t0 = 0
			mem64[stack + frame.disasm] = t0
			mem64[stack + frame.fuel] = t0
			mem64[stack + frame.max_mem] = t0
			mem64[stack + frame.from_stdin] = t0
			mem64[stack + frame.file_path] = t0
			mem64[stack + frame.mod_name] = t0
			mem64[stack + frame.argv_start] = t0
			mem64[stack + frame.heap_ptr] = t0
			mem64[stack + frame.cli_flags] = t0
			mem64[stack + frame.cli_opt] = t0
			mem64[stack + frame.ver_cnt] = t0
			mem64[stack + frame.is_dash_c] = t0
			mem64[stack + frame.run_repl] = t0
			mem64[stack + frame.exit_code] = t0
			mem64[stack + frame.was_sys_exit] = t0
			mem64[stack + frame.stop_parse] = t0
			mem64[stack + frame.src_ptr] = t0
			mem64[stack + frame.src_len] = t0

			// ---- CPython 3.12 option parser ----
			arg_i = 1
			while arg_i <u argc do
				t0 := arg_i
				t0 <<= 3
				arg = mem64[argv + t0]
				t0 = mem8[arg]

				// Non-option: script path
				if t0 ~= 45 then
					mem64[stack + frame.argv_start] = arg_i
					mem64[stack + frame.file_path] = arg
					break
				end

				t1 = mem8[arg + 1]
				// Single "-": read script from stdin
				if t1 == 0 then
					t0 = 1
					mem64[stack + frame.from_stdin] = t0
					mem64[stack + frame.argv_start] = arg_i
					break
				end

				// Long options "--..."
				if t1 == 45 then
					t0 = mem8[arg + 2]
					if t0 == 0 then
						// "--": end of options
						arg_i += 1
						if arg_i <u argc then
							t0 := arg_i
							t0 <<= 3
							t0 = mem64[argv + t0]
							mem64[stack + frame.file_path] = t0
							mem64[stack + frame.argv_start] = arg_i
						end
						break
					end

					a0 := arg
					addr @a1, s_flag_ver
					invoke cstr_eq
					if r0 ~= 0 then
						movi @a0, STDOUT_FD
						addr @a1, msg_version
						invoke write_cstr
						r0 = 0
						goto .exit
					end

					a0 := arg
					addr @a1, s_flag_help
					invoke cstr_eq
					if r0 ~= 0 then
						movi @a0, STDOUT_FD
						addr @a1, msg_help
						invoke write_cstr
						r0 = 0
						goto .exit
					end

					a0 := arg
					addr @a1, s_flag_disasm
					invoke cstr_eq
					if r0 ~= 0 then
						t0 = 1
						mem64[stack + frame.disasm] = t0
						arg_i += 1
						continue
					end

					a0 := arg
					addr @a1, s_flag_fuel
					invoke cstr_eq
					if r0 ~= 0 then
						arg_i += 1
						if arg_i >=u argc then
							movi @a0, STDERR_FD
							addr @a1, msg_usage
							invoke write_cstr
							r0 = 2
							goto .exit
						end
						t0 := arg_i
						t0 <<= 3
						a0 = mem64[argv + t0]
						invoke parse_u64
						if r1 == 0 then
							movi @a0, STDERR_FD
							addr @a1, msg_usage
							invoke write_cstr
							r0 = 2
							goto .exit
						end
						mem64[stack + frame.fuel] = r0
						arg_i += 1
						continue
					end

					a0 := arg
					addr @a1, s_flag_maxmem
					invoke cstr_eq
					if r0 ~= 0 then
						arg_i += 1
						if arg_i >=u argc then
							movi @a0, STDERR_FD
							addr @a1, msg_usage
							invoke write_cstr
							r0 = 2
							goto .exit
						end
						t0 := arg_i
						t0 <<= 3
						a0 = mem64[argv + t0]
						invoke parse_u64
						if r1 == 0 then
							movi @a0, STDERR_FD
							addr @a1, msg_usage
							invoke write_cstr
							r0 = 2
							goto .exit
						end
						mem64[stack + frame.max_mem] = r0
						arg_i += 1
						continue
					end

					// Unknown long option
					movi @a0, STDERR_FD
					addr @a1, msg_unknown
					invoke write_cstr
					movi @a0, STDERR_FD
					a1 := arg
					invoke write_cstr
					movi @a0, STDERR_FD
					addr @a1, msg_nl
					invoke write_cstr
					r0 = 2
					goto .exit
				end

				// Short option cluster ("-abc")
				j = 1
				repeat
					t0 = mem8[arg + j]
					if t0 == 0 then
						break
					end

					if t0 == 86 then                  // V
						t1 = mem64[stack + frame.ver_cnt]
						t1 += 1
						mem64[stack + frame.ver_cnt] = t1
					elseif t0 == 104 then             // h
						movi @a0, STDOUT_FD
						addr @a1, msg_help
						invoke write_cstr
						r0 = 0
						goto .exit
					elseif t0 == 63 then              // ?
						movi @a0, STDOUT_FD
						addr @a1, msg_help
						invoke write_cstr
						r0 = 0
						goto .exit
					elseif t0 == 99 then              // c
						t1 := arg
						t1 += j
						t1 = mem8[t1 + 1]
						if t1 ~= 0 then
							t1 := arg
							t1 += j
							t1 += 1
							mem64[stack + frame.src_ptr] = t1
							t1 := arg_i
							t1 += 1
							mem64[stack + frame.argv_start] = t1
						else
							arg_i += 1
							if arg_i >=u argc then
								movi @a0, STDERR_FD
								addr @a1, msg_arg_c
								invoke write_cstr
								r0 = 2
								goto .exit
							end
							t1 := arg_i
							t1 <<= 3
							t1 = mem64[argv + t1]
							mem64[stack + frame.src_ptr] = t1
							t1 := arg_i
							t1 += 1
							mem64[stack + frame.argv_start] = t1
						end
						t1 = 1
						mem64[stack + frame.is_dash_c] = t1
						mem64[stack + frame.stop_parse] = t1
						a0 = mem64[stack + frame.src_ptr]
						invoke cstr_len
						mem64[stack + frame.src_len] = r0
						break
					elseif t0 == 109 then             // m
						t1 := arg
						t1 += j
						t1 = mem8[t1 + 1]
						if t1 ~= 0 then
							t1 := arg
							t1 += j
							t1 += 1
							mem64[stack + frame.mod_name] = t1
							t1 := arg_i
							t1 += 1
							mem64[stack + frame.argv_start] = t1
						else
							arg_i += 1
							if arg_i >=u argc then
								movi @a0, STDERR_FD
								addr @a1, msg_arg_m
								invoke write_cstr
								r0 = 2
								goto .exit
							end
							t1 := arg_i
							t1 <<= 3
							t1 = mem64[argv + t1]
							mem64[stack + frame.mod_name] = t1
							t1 := arg_i
							t1 += 1
							mem64[stack + frame.argv_start] = t1
						end
						t1 = 1
						mem64[stack + frame.stop_parse] = t1
						break
					elseif t0 == 105 then             // i
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 1
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 66 then              // B
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 2
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 69 then              // E
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 4
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 73 then              // I
						t1 = mem64[stack + frame.cli_flags]
						movi @a4, 92
						t1 |= a4
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 115 then             // s
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 16
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 83 then              // S
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 32
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 80 then              // P
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 64
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 113 then             // q
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 128
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 118 then             // v
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 256
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 117 then             // u
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 512
						mem64[stack + frame.cli_flags] = t1
					elseif t0 == 79 then              // O
						t1 = mem64[stack + frame.cli_opt]
						t1 += 1
						mem64[stack + frame.cli_opt] = t1
					elseif t0 == 87 then              // W
						t1 := arg
						t1 += j
						t1 = mem8[t1 + 1]
						if t1 == 0 then
							arg_i += 1
							if arg_i >=u argc then
								movi @a0, STDERR_FD
								addr @a1, msg_arg_w
								invoke write_cstr
								r0 = 2
								goto .exit
							end
						end
						break
					elseif t0 == 88 then              // X
						t1 := arg
						t1 += j
						t1 = mem8[t1 + 1]
						if t1 == 0 then
							arg_i += 1
							if arg_i >=u argc then
								movi @a0, STDERR_FD
								addr @a1, msg_arg_x
								invoke write_cstr
								r0 = 2
								goto .exit
							end
						end
						break
					else
						movi @a0, STDERR_FD
						addr @a1, msg_unknown_dash
						invoke write_cstr
						movi @a0, STDERR_FD
						a1 := arg
						a1 += j
						movi @a2, 1
						invoke _write_fd
						movi @a0, STDERR_FD
						addr @a1, msg_nl
						invoke write_cstr
						r0 = 2
						goto .exit
					end
					j += 1
				until t0 == 0

				// Deferred -V / -VV handling after scanning the cluster
				t0 = mem64[stack + frame.ver_cnt]
				if t0 ~= 0 then
					if t0 == 1 then
						movi @a0, STDOUT_FD
						addr @a1, msg_version
						invoke write_cstr
					else
						movi @a0, STDOUT_FD
						addr @a1, msg_version_full
						invoke write_cstr
					end
					r0 = 0
					goto .exit
				end
				t0 = mem64[stack + frame.stop_parse]
				if t0 ~= 0 then
					break
				end
				arg_i += 1
			end
		.parse_done:

			// ---- Interactive REPL vs piped stdin when no source was given ----
			t0 = mem64[stack + frame.src_ptr]
			if t0 == 0 then
				t0 = mem64[stack + frame.mod_name]
				if t0 == 0 then
					t0 = mem64[stack + frame.file_path]
					if t0 == 0 then
						t0 = mem64[stack + frame.from_stdin]
						if t0 == 0 then
							t0 = mem64[stack + frame.cli_flags]
							t0 &= 1
							if t0 ~= 0 then
								t0 = 1
								mem64[stack + frame.run_repl] = t0
							else
								movi @a0, STDIN_FD
								invoke osio.isatty
								if r0 ~= 0 then
									t0 = 1
									mem64[stack + frame.run_repl] = t0
								else
									t0 = 1
									mem64[stack + frame.from_stdin] = t0
								end
							end
						end
					end
				end
			end

			// ---- Load source from stdin or file (-c and -m skipped) ----
			t0 = mem64[stack + frame.src_ptr]
			if t0 == 0 then
				t0 = mem64[stack + frame.mod_name]
				if t0 == 0 then
					t0 = mem64[stack + frame.from_stdin]
					if t0 ~= 0 then
						movi @a0, STDIN_FD
						invoke read_all_fd
						if r0 == 0 then
							r0 = 1
							goto .exit
						end
						mem64[stack + frame.src_ptr] = r0
						mem64[stack + frame.src_len] = r1
					else
						t0 = mem64[stack + frame.file_path]
						if t0 ~= 0 then
							a0 := t0
							invoke osfs.open_ro
							if r0 <s 0 then
								movi @a0, STDERR_FD
								addr @a1, msg_open_err
								invoke write_cstr
								r0 = 1
								goto .exit
							end
							arg_i := r0
							a0 := arg_i
							invoke read_all_fd
							mem64[stack + frame.src_ptr] = r0
							mem64[stack + frame.src_len] = r1
							a0 := arg_i
							invoke osfs.close
							t0 = mem64[stack + frame.src_ptr]
							if t0 == 0 then
								r0 = 1
								goto .exit
							end
						end
					end
				end
			end

			// ---- Allocate 1 MiB initial heap ----
			movi @a0, INIT_HEAP_BYTES
			invoke osvm.alloc_rw
			if r0 == 0 then
				r0 = 1
				goto .exit
			end
			mem64[stack + frame.heap_ptr] = r0

			a0 := vm_base
			a1 = mem64[stack + frame.heap_ptr]
			movi @a2, INIT_HEAP_BYTES
			invoke chai.chai_init
			if r0 ~= 0 then
				r0 = 1
				goto .exit
			end

			// Wire OS hooks
			a0 := vm_base
			addr @a1, host_alloc_pages
			addr @a2, host_free_pages
			invoke chai.chai_set_page_hooks

			a0 := vm_base
			addr @a1, host_write_stdout
			addr @a2, host_write_stderr
			invoke chai.chai_set_write_hooks

			a0 := vm_base
			addr @a1, host_now_ms
			addr @a2, host_mono_ns
			invoke chai.chai_set_time_hooks

			a0 := vm_base
			addr @a1, host_read_file
			invoke chai.chai_set_read_file_hook

			a0 := vm_base
			addr @a1, host_write_file
			invoke chai.chai_set_write_file_hook

			a0 := vm_base
			a1 = mem64[stack + frame.envp_p]
			invoke chai.chai_set_host_ctx

			a0 := vm_base
			addr @a1, host_os_dispatch
			invoke chai.chai_set_host_ops_hook

			// Apply parsed CLI flags (before env vars are imported)
			a0 := vm_base
			a1 = mem64[stack + frame.cli_flags]
			a2 = mem64[stack + frame.cli_opt]
			invoke chai.chai_set_cli_flags

			if argc >u 0 then
				a0 = mem64[argv + 0]
				if a0 ~= 0 then
					invoke cstr_len
					a2 := r0
					a1 = mem64[argv + 0]
					a0 := vm_base
					invoke chai.chai_set_executable
				end
			end

			// Populate sys.argv
			t0 = mem64[stack + frame.is_dash_c]
			if t0 ~= 0 then
				addr @a0, s_flag_c
				invoke push_argv_cstr
				arg_i = mem64[stack + frame.argv_start]
				while arg_i <u argc do
					t0 := arg_i
					t0 <<= 3
					a0 = mem64[argv + t0]
					invoke push_argv_cstr
					arg_i += 1
				end
			else
				t0 = mem64[stack + frame.mod_name]
				if t0 ~= 0 then
					a0 := t0
					invoke push_argv_cstr
					arg_i = mem64[stack + frame.argv_start]
					while arg_i <u argc do
						t0 := arg_i
						t0 <<= 3
						a0 = mem64[argv + t0]
						invoke push_argv_cstr
						arg_i += 1
					end
				else
					arg_i = mem64[stack + frame.argv_start]
					if arg_i >u 0 then
						while arg_i <u argc do
							t0 := arg_i
							t0 <<= 3
							a0 = mem64[argv + t0]
							invoke push_argv_cstr
							arg_i += 1
						end
					else
						addr @a0, s_empty
						invoke push_argv_cstr
					end
				end
			end

			// sys.path[0] = directory containing the script (if any)
			t0 = mem64[stack + frame.file_path]
			if t0 ~= 0 then
				a1 := t0
				a2 := t0
				a3 = 0
				a4 = 0
				t1 = mem8[a2]
				while t1 ~= 0 do
					if t1 == 47 then
						a3 := a4
						a3 += 1
					elseif t1 == 92 then
						a3 := a4
						a3 += 1
					end
					a4 += 1
					a2 += 1
					t1 = mem8[a2]
				end
				if a3 >u 0 then
					a2 := a3
					a2 -= 1
					if a2 == 0 then
						a2 = 1
					end
					a0 := vm_base
					invoke chai.chai_prepend_sys_path
				end
			end

			// Populate os.environ
			arg_i = mem64[stack + frame.envp_p]
			while arg_i ~= 0 do
				a0 = mem64[arg_i]
				if a0 == 0 then
					break
				end
				invoke cstr_len
				a2 := r0
				a1 = mem64[arg_i]
				a0 := vm_base
				invoke chai.chai_set_env_entry
				arg_i += 8
			end

			// Wire cross-OS W^X JIT slab hooks (osvm.jit_alloc / jit_write_begin / jit_seal / jit_free)
			a0 := vm_base
			addr @a1, host_jit_alloc
			addr @a2, host_jit_write_begin
			addr @a3, host_jit_seal
			addr @a4, host_jit_free
			invoke chai.chai_set_jit_hooks

			// Seed SipHash-1-3 with OS CSPRNG
			addr_stack @a0, frame.seed0
			movi @a1, 16
			invoke osrand.fill_bytes
			if r0 >=s 0 then
				a0 := vm_base
				a1 = mem64[stack + frame.seed0]
				a2 = mem64[stack + frame.seed1]
				invoke chai.chai_set_hash_seed
			end

			t0 = mem64[stack + frame.max_mem]
			if t0 ~= 0 then
				a0 := vm_base
				a1 := t0
				invoke chai.chai_set_max_memory
			end

			t0 = mem64[stack + frame.fuel]
			if t0 ~= 0 then
				a0 := vm_base
				a1 := t0
				invoke chai.chai_set_fuel
			end

			// ---- Execute ----
			t0 = mem64[stack + frame.run_repl]
			if t0 ~= 0 then
				a0 := vm_base
				t0 = mem64[stack + frame.cli_flags]
				t0 >>= 7
				t0 &= 1
				a1 := t0
				invoke chai.chai_run_repl
				mem64[stack + frame.exit_code] = r0
				goto .cleanup
			end

			t0 = mem64[stack + frame.mod_name]
			if t0 ~= 0 then
				a0 := t0
				invoke cstr_len
				a2 := r0
				a1 = mem64[stack + frame.mod_name]
				a0 := vm_base
				invoke chai.chai_run_module
				t0 := r0
			else
				a0 := vm_base
				a1 = mem64[stack + frame.src_ptr]
				a2 = mem64[stack + frame.src_len]
				a3 = mem64[stack + frame.disasm]
				invoke chai.chai_eval
				t0 := r1
			end

			if t0 ~= 0 then
				a0 := vm_base
				invoke chai.chai_get_exit_code
				if r1 ~= 0 then
					mem64[stack + frame.exit_code] = r0
					t0 = 1
					mem64[stack + frame.was_sys_exit] = t0
				else
					a0 := vm_base
					a1 := vm_base
					a1 += chai.CHAI_VM_SIZE
					movi @a2, 4096
					invoke chai.chai_format_exception
					if r0 >u 0 then
						a2 := r0
						movi @a0, STDERR_FD
						a1 := vm_base
						a1 += chai.CHAI_VM_SIZE
						invoke _write_fd
					end
					t0 = 1
					mem64[stack + frame.exit_code] = t0
				end
			end

			// -i: inspect interactively after running the program (unless SystemExit)
			t0 = mem64[stack + frame.cli_flags]
			t0 &= 1
			if t0 ~= 0 then
				t0 = mem64[stack + frame.was_sys_exit]
				if t0 == 0 then
					a0 := vm_base
					movi @a1, 1
					invoke chai.chai_run_repl
					mem64[stack + frame.exit_code] = r0
				end
			end

		.cleanup:
			a0 := vm_base
			invoke chai.chai_destroy

			a0 = mem64[stack + frame.heap_ptr]
			if a0 ~= 0 then
				movi @a1, INIT_HEAP_BYTES
				invoke osvm.free
			end

			r0 = mem64[stack + frame.exit_code]
		.exit:
		end
		ret
	end

emit chai.text
emit tlshost.text
if_const cli_defined(CHAI_WINDOWS_CORE)
elseif_abi win64
else
	emit osio.text
	emit osfs.text
	emit osproc.text
	emit osnet.text
	emit osvm.text
	emit osvm.text_jit
	emit ostime.text
	emit osrand.text
	emit oshost.text
end

align 8
s_flag_ver:    byte "--version", 0
s_flag_help:   byte "--help", 0
s_flag_disasm: byte "--disasm", 0
s_flag_fuel:   byte "--fuel", 0
s_flag_maxmem: byte "--max-memory", 0
s_flag_c:      byte "-c", 0
s_empty:       byte 0
msg_version:   byte "Python 3.12.0 (Chai)\n", 0
msg_version_full: byte "Python 3.12.0 (Chai 0.4.0, Sapphire native JIT)\n", 0
msg_usage:     byte "usage: chai [options] [-c cmd | -m mod | file | -] [arg] ...\n", 0
msg_unknown:   byte "Unknown option: ", 0
msg_unknown_dash: byte "Unknown option: -", 0
msg_nl:        byte "\n", 0
msg_arg_c:     byte "Argument expected for the -c option\n", 0
msg_arg_m:     byte "Argument expected for the -m option\n", 0
msg_arg_w:     byte "Argument expected for the -W option\n", 0
msg_arg_x:     byte "Argument expected for the -X option\n", 0
msg_open_err:  byte "chai: could not open script\n", 0
msg_help:      byte "usage: python3 [option] ... [-c cmd | -m mod | file | -] [arg] ...\n\nOptions and arguments (and corresponding environment variables):\n-c cmd     : program passed in as string (terminates option list)\n-m mod     : run library module as a script (terminates option list)\n-B         : don't write .pyc files on import\n-E         : ignore PYTHON* environment variables\n-i         : inspect interactively after running script\n-I         : isolate Python from the user's environment\n-O         : optimize generated bytecode (may be used more than once)\n-P         : don't prepend a potentially unsafe path to sys.path\n-q         : don't print version and copyright messages on interactive startup\n-s         : don't add user site directory to sys.path\n-S         : don't imply 'import site' on initialization\n-u         : force the stdout and stderr streams to be unbuffered\n-v         : verbose mode\n-V, --version  : print the Python version number and exit\n-h, --help     : print this help message and exit\n--disasm       : disassemble compiled bytecode\n--fuel N       : set instruction fuel limit\n--max-memory N : set heap memory limit\n", 0
emit chai.rodata
emit tlshost.rodata
if_const cli_defined(CHAI_WINDOWS_CORE)
	emit winops.text
elseif_abi win64
	emit windows.footer
else
	emit oshost.rodata
	align host.PAGE_SIZE
text_end:
	emit host.footer
end

if_const cli_defined(CHAI_WINDOWS_CORE) == 0
region bss, nobits
	align 16
	cli_vm:      reserve u8[chai.CHAI_VM_SIZE]
	reserve u8[4096]
	align 4096
mem_end:
end
emit bss
end
