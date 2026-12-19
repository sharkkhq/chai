// chai/os_host.asm — Portable Cross-OS Process, Pipe, Tempfile & Poll Host Bridge
// Targets: sysv_x64, aapcs64, darwin_a64 (and darwin_x64).
// Emits 0 bytes on import. Regions: rodata, text.
//
// Public API (wired into cli/chai.asm and cli/chai_dyn.asm as host_os_dispatch 50..66):
//   50: proc_spawn(args_ptr: *const u64, host_envp: *const u64) -> pid or -errno
//   51: proc_wait(pid: i64, nohang: i64) -> exit(0..255) | -2(running) | -1(err) | -(sig)-1000
//   52: proc_kill(pid: i64, sig: i64) -> 0 or -errno
//   53: fd_write(fd: i64, buf: *const u8, len: usize) -> bytes written or -errno
//   54: fd_close(fd: i64) -> 0 or -errno
//   55: poll_wait(args_ptr: *const u64) -> ready count or -errno
//   56: fd_create_temp(path_cstr: *const u8) -> fd or -errno
//   57: pipe_create(out_fds_ptr: *i64) -> 0 or -errno
//   58: get_pid() -> pid
//   59: os_ids(out_buf: *u64) -> 0 (stores [uid, euid, gid, egid, ppid])
//   60: os_flock(fd: i64, op: i64) -> 0 or -errno
//   61: os_fcntl(fd: i64, cmd: i64, arg: i64) -> ret or -errno
//   62: os_ioctl(fd: i64, req: i64, arg: u64) -> ret or -errno
//   63: os_rusage(who: i64, out_buf: *u8) -> 0 or -errno
//   64: os_rlimit(res: i64, is_set: i64, lim_buf: *u64) -> 0 or -errno
//   65: os_mmap(req_buf: *const u64) -> ptr or -errno
//   66: os_munmap(addr: u64, length: u64) -> 0 or -errno
//
// NOTE: osio/osfs/osproc regions are deliberately NOT emitted here because
//       cli/chai.asm and cli/chai_dyn.asm already emit them into the CLI image.
//       ospoll.text IS emitted inside region text.

module_version 1, 0, 0

import "std/os/io.asm" as osio
import "std/os/fs.asm" as osfs
import "std/os/proc.asm" as osproc
import "std/os/poll.asm" as ospoll

if_abi linux
	import "std/abi/linux.asm" as sys
	_AT_FDCWD     = sys.AT_FDCWD
	_O_WRONLY     = sys.O_WRONLY
	_O_CREAT_TEMP = sys.O_RDWR | sys.O_CREAT | sys.O_EXCL
elseif_abi darwin
	import "std/abi/darwin.asm" as dar
	_AT_FDCWD     = dar.AT_FDCWD
	_O_WRONLY     = dar.O_WRONLY
	_O_CREAT_TEMP = dar.O_RDWR | dar.O_CREAT | dar.O_EXCL
else
	assert 0
end

if_arch x86
	bits 64
end

assert ospoll.Poller.SIZE <= 16
assert ospoll.PollEvent.SIZE == 16

_MODE_0600   = 0x180
_POLL_MAX_EV = 64

// ============================================================================
// Contracts
// ============================================================================

// hydro: function proc_spawn(args_ptr: *const u64, host_envp: *const u64): i64
contract proc_spawn
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function proc_wait(pid: i64, nohang: i64): i64
contract proc_wait
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function proc_kill(pid: i64, sig: i64): i64
contract proc_kill
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function fd_write(fd: i64, buf: *const u8, len: usize): i64
contract fd_write
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function fd_close(fd: i64): i64
contract fd_close
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function poll_wait(args_ptr: *const u64): i64
contract poll_wait
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function fd_create_temp(path_cstr: *const u8): i64
contract fd_create_temp
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function pipe_create(out_fds_ptr: *i64): i64
contract pipe_create
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function sigpipe_set(ignore: u64): i64
contract sigpipe_set
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function get_pid(): i64
contract get_pid
	inputs    none
	outputs   abi.ret0
	clobbers  abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function os_ids(out_buf: *u64): i64
contract os_ids
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function os_flock(fd: i64, op: i64): i64
contract os_flock
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function os_fcntl(fd: i64, cmd: i64, arg: i64): i64
contract os_fcntl
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function os_ioctl(fd: i64, req: i64, arg: u64): i64
contract os_ioctl
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function os_rusage(who: i64, out_buf: *u8): i64
contract os_rusage
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function os_rlimit(res: i64, is_set: i64, lim_buf: *u64): i64
contract os_rlimit
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function os_mmap(req_buf: *const u64): i64
contract os_mmap
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// hydro: function os_munmap(addr: u64, length: u64): i64
contract os_munmap
	inputs    abi.arg0, abi.arg1
	outputs   abi.ret0
	clobbers  abi.volatile_gp, abi.syscall_clobbers, flags
	stack_net 0
end

// ============================================================================
// Read-Only Data Region
// ============================================================================

region rodata, align=8
_dev_null_path:
	byte "/dev/null", 0
end

// ============================================================================
// Code Region
// ============================================================================

region text, align=16
	emit ospoll.text

// ---- op 50: proc_spawn(args_ptr, host_envp) -> pid or -errno ----
// args[0]=exe_cstr, args[1]=argv_p, args[2]=envp_p (or 0), args[3]=cwd_cstr (or 0),
// args[4]=pipe_flags (1:in, 2:out, 4:err, 8:err->out, 16:in=null, 32:out=null, 64:err=null),
// args[5]=out_fds (*i64[3] -> [stdin_wfd, stdout_rfd, stderr_rfd])
align 16
proc_spawn:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let r0 @ abi.ret0
		let t0 @ abi.t0, t1 @ abi.t1
		let args_s @ abi.s0, envp_s @ abi.s1, flags_s @ abi.s2, pid_s @ abi.s3
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, locals(pair: i32[2], in_r: i64, in_w: i64, out_r: i64, out_w: i64, err_r: i64, err_w: i64), align 16
			args_s := a0
			envp_s := a1
			flags_s = mem64[args_s + 32]

			t0 = -1
			mem64[stack + frame.in_r] = t0
			mem64[stack + frame.in_w] = t0
			mem64[stack + frame.out_r] = t0
			mem64[stack + frame.out_w] = t0
			mem64[stack + frame.err_r] = t0
			mem64[stack + frame.err_w] = t0

			// Pipe stdin (bit 0)
			t0 := flags_s
			t0 &= 1
			if t0 ~= 0 then
				addr_stack @a0, frame.pair
				invoke osproc.pipe_create
				if r0 <s 0 then
					pid_s := r0
					goto .err_close
				end
				t0 = mem32[stack + frame.pair + 0]
				t0 = sext32(t0)
				mem64[stack + frame.in_r] = t0
				t0 = mem32[stack + frame.pair + 4]
				t0 = sext32(t0)
				mem64[stack + frame.in_w] = t0
			end

			// Pipe stdout (bit 1)
			t0 := flags_s
			t0 &= 2
			if t0 ~= 0 then
				addr_stack @a0, frame.pair
				invoke osproc.pipe_create
				if r0 <s 0 then
					pid_s := r0
					goto .err_close
				end
				t0 = mem32[stack + frame.pair + 0]
				t0 = sext32(t0)
				mem64[stack + frame.out_r] = t0
				t0 = mem32[stack + frame.pair + 4]
				t0 = sext32(t0)
				mem64[stack + frame.out_w] = t0
			end

			// Pipe stderr (bit 2, unless merged into stdout via bit 3)
			t0 := flags_s
			t0 &= 8
			if t0 == 0 then
				t0 := flags_s
				t0 &= 4
				if t0 ~= 0 then
					addr_stack @a0, frame.pair
					invoke osproc.pipe_create
					if r0 <s 0 then
						pid_s := r0
						goto .err_close
					end
					t0 = mem32[stack + frame.pair + 0]
					t0 = sext32(t0)
					mem64[stack + frame.err_r] = t0
					t0 = mem32[stack + frame.pair + 4]
					t0 = sext32(t0)
					mem64[stack + frame.err_w] = t0
				end
			end

			invoke osproc.fork
			pid_s := r0
			if pid_s <s 0 then
				goto .err_close
			end

			if pid_s == 0 then
				// ---- CHILD PROCESS ----
				a0 = mem64[args_s + 24]
				if a0 ~= 0 then
					invoke osfs.chdir
					if r0 <s 0 then
						a0 = 127
						invoke osproc.exit
					end
				end

				// Wire stdin
				t0 := flags_s
				t0 &= 1
				if t0 ~= 0 then
					a0 = mem64[stack + frame.in_r]
					a1 = 0
					invoke osproc.dup2
					if r0 <s 0 then
						a0 = 127
						invoke osproc.exit
					end
				else
					t0 := flags_s
					t0 &= 16
					if t0 ~= 0 then
						addr @a0, _dev_null_path
						invoke osfs.open_ro
						if r0 >=s 0 then
							pid_s := r0
							if pid_s ~= 0 then
								a0 := pid_s
								a1 = 0
								invoke osproc.dup2
								if pid_s >s 2 then
									a0 := pid_s
									invoke osfs.close
								end
							end
						end
					end
				end

				// Wire stdout
				t0 := flags_s
				t0 &= 2
				if t0 ~= 0 then
					a0 = mem64[stack + frame.out_w]
					a1 = 1
					invoke osproc.dup2
					if r0 <s 0 then
						a0 = 127
						invoke osproc.exit
					end
				else
					t0 := flags_s
					t0 &= 32
					if t0 ~= 0 then
						movi @a0, _AT_FDCWD
						addr @a1, _dev_null_path
						movi @a2, _O_WRONLY
						a3 = 0
						invoke osfs.openat
						if r0 >=s 0 then
							pid_s := r0
							if pid_s ~= 1 then
								a0 := pid_s
								a1 = 1
								invoke osproc.dup2
								if pid_s >s 2 then
									a0 := pid_s
									invoke osfs.close
								end
							end
						end
					end
				end

				// Wire stderr
				t0 := flags_s
				t0 &= 8
				if t0 ~= 0 then
					a0 = 1
					a1 = 2
					invoke osproc.dup2
					if r0 <s 0 then
						a0 = 127
						invoke osproc.exit
					end
				else
					t0 := flags_s
					t0 &= 4
					if t0 ~= 0 then
						a0 = mem64[stack + frame.err_w]
						a1 = 2
						invoke osproc.dup2
						if r0 <s 0 then
							a0 = 127
							invoke osproc.exit
						end
					else
						t0 := flags_s
						t0 &= 64
						if t0 ~= 0 then
							movi @a0, _AT_FDCWD
							addr @a1, _dev_null_path
							movi @a2, _O_WRONLY
							a3 = 0
							invoke osfs.openat
							if r0 >=s 0 then
								pid_s := r0
								if pid_s ~= 2 then
									a0 := pid_s
									a1 = 2
									invoke osproc.dup2
									if pid_s >s 2 then
										a0 := pid_s
										invoke osfs.close
									end
								end
							end
						end
					end
				end

				// Close all pipe fds > 2 in child
				a0 = mem64[stack + frame.in_r]
				if a0 >s 2 then
					invoke osfs.close
				end
				a0 = mem64[stack + frame.in_w]
				if a0 >s 2 then
					invoke osfs.close
				end
				a0 = mem64[stack + frame.out_r]
				if a0 >s 2 then
					invoke osfs.close
				end
				a0 = mem64[stack + frame.out_w]
				if a0 >s 2 then
					invoke osfs.close
				end
				a0 = mem64[stack + frame.err_r]
				if a0 >s 2 then
					invoke osfs.close
				end
				a0 = mem64[stack + frame.err_w]
				if a0 >s 2 then
					invoke osfs.close
				end

				// Restore SIGPIPE to SIG_DFL for child process (CPython _posixsubprocess parity)
				a0 = 0
				invoke sigpipe_set

				// Exec target program
				a0 = mem64[args_s + 0]
				a1 = mem64[args_s + 8]
				a2 = mem64[args_s + 16]
				if a2 == 0 then
					a2 := envp_s
				end
				invoke osproc.execve
				a0 = 127
				invoke osproc.exit
			end

			// ---- PARENT PROCESS ----
			a0 = mem64[stack + frame.in_r]
			if a0 >=s 0 then
				invoke osfs.close
			end
			a0 = mem64[stack + frame.out_w]
			if a0 >=s 0 then
				invoke osfs.close
			end
			a0 = mem64[stack + frame.err_w]
			if a0 >=s 0 then
				invoke osfs.close
			end

			t0 = mem64[args_s + 40]
			if t0 ~= 0 then
				t1 = mem64[stack + frame.in_w]
				mem64[t0 + 0] = t1
				t1 = mem64[stack + frame.out_r]
				mem64[t0 + 8] = t1
				t1 = mem64[stack + frame.err_r]
				mem64[t0 + 16] = t1
			end
			r0 := pid_s
			goto .done

		.err_close:
			a0 = mem64[stack + frame.in_r]
			if a0 >=s 0 then
				invoke osfs.close
			end
			a0 = mem64[stack + frame.in_w]
			if a0 >=s 0 then
				invoke osfs.close
			end
			a0 = mem64[stack + frame.out_r]
			if a0 >=s 0 then
				invoke osfs.close
			end
			a0 = mem64[stack + frame.out_w]
			if a0 >=s 0 then
				invoke osfs.close
			end
			a0 = mem64[stack + frame.err_r]
			if a0 >=s 0 then
				invoke osfs.close
			end
			a0 = mem64[stack + frame.err_w]
			if a0 >=s 0 then
				invoke osfs.close
			end
			r0 := pid_s

		.done:
		end
		ret
	end

// ---- op 51: proc_wait(pid, nohang) -> exit(0..255) | -2 | -1 | -(sig)-1000 ----
align 16
proc_wait:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let r0 @ abi.ret0
		let t0 @ abi.t0, t1 @ abi.t1
		let pid_s @ abi.s0, flags_s @ abi.s1
		frame save abi.lr, abi.s0, abi.s1, locals(wstatus: i32), align 16
			pid_s := a0
			flags_s = 0
			if a1 ~= 0 then
				flags_s = 1
			end
			repeat
				a0 := pid_s
				addr_stack @a1, frame.wstatus
				a2 := flags_s
				a3 = 0
				invoke osproc.wait4
				t0 = -4
			until r0 ~= t0
			if r0 == 0 then
				r0 = -2
			elseif r0 <s 0 then
				r0 = -1
			else
				t0 = mem32[stack + frame.wstatus]
				t1 := t0
				t1 &= 0x7F
				if t1 == 0 then
					r0 := t0
					r0 >>= 8
					r0 &= 0xFF
				else
					r0 = 0
					r0 -= t1
					r0 -= 1000
				end
			end
		end
		ret
	end

// ---- op 52: proc_kill(pid, sig) -> 0 or -errno ----
align 16
proc_kill:
	do
		frame save abi.lr, align 16
			invoke osproc.kill
		end
		ret
	end

// ---- op 53: fd_write(fd, buf, len) -> bytes written or -errno ----
align 16
fd_write:
	do
		frame save abi.lr, align 16
			invoke osio.write
		end
		ret
	end

// ---- op 54: fd_close(fd) -> 0 or -errno ----
align 16
fd_close:
	do
		frame save abi.lr, align 16
			invoke osfs.close
		end
		ret
	end

// ---- op 55: poll_wait(args_ptr) -> ready count or -errno ----
// args[0]=fds_ptr (*i64), args[1]=events_ptr (*u32), args[2]=count (u64),
// args[3]=timeout_ms (i64), args[4]=out_revents_ptr (*u32)
align 16
poll_wait:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let r0 @ abi.ret0
		let t0 @ abi.t0, t1 @ abi.t1
		let fds_s @ abi.s0, ev_s @ abi.s1, cnt_s @ abi.s2, out_s @ abi.s3, idx_s @ abi.s4
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, locals(poller: u8[16], ev_buf: u8[1024], tmo_ms: i64, imm_ready: u64), align 16
			fds_s = mem64[a0 + 0]
			ev_s = mem64[a0 + 8]
			cnt_s = mem64[a0 + 16]
			t0 = mem64[a0 + 24]
			mem64[stack + frame.tmo_ms] = t0
			out_s = mem64[a0 + 32]

			// Zero out_revents[0..count)
			idx_s = 0
			while idx_s <u cnt_s do
				t0 := idx_s
				t0 <<= 2
				t1 = 0
				mem32[out_s + t0] = t1
				idx_s += 1
			end

			if cnt_s == 0 then
				t0 = mem64[stack + frame.tmo_ms]
				if t0 >s 0 then
					addr_stack @a0, frame.poller
					invoke ospoll.open
					if r0 >=s 0 then
						addr_stack @a0, frame.poller
						addr_stack @a1, frame.ev_buf
						a2 = 1
						a3 = mem64[stack + frame.tmo_ms]
						invoke ospoll.wait
						addr_stack @a0, frame.poller
						invoke ospoll.close
					end
				end
				r0 = 0
				goto .done
			end

			addr_stack @a0, frame.poller
			invoke ospoll.open
			if r0 <s 0 then
				goto .done
			end

			t0 = 0
			mem64[stack + frame.imm_ready] = t0

			// Register all descriptors
			idx_s = 0
			while idx_s <u cnt_s do
				t0 := idx_s
				t0 <<= 3
				a1 = mem64[fds_s + t0]
				t0 := idx_s
				t0 <<= 2
				a2 = mem32[ev_s + t0]
				a2 &= 3
				addr_stack @a0, frame.poller
				a3 := idx_s
				invoke ospoll.add
				t0 = -1
				if r0 == t0 then
					// -EPERM on regular files (Linux epoll): treat as immediately ready
					t0 := idx_s
					t0 <<= 2
					t1 = mem32[ev_s + t0]
					t1 &= 3
					mem32[out_s + t0] = t1
					t0 = mem64[stack + frame.imm_ready]
					t0 += 1
					mem64[stack + frame.imm_ready] = t0
				elseif r0 <s 0 then
					ev_s := r0
					addr_stack @a0, frame.poller
					invoke ospoll.close
					r0 := ev_s
					goto .done
				end
				idx_s += 1
			end

			a3 = mem64[stack + frame.tmo_ms]
			t0 = mem64[stack + frame.imm_ready]
			if t0 >u 0 then
				a3 = 0
			end

			addr_stack @a0, frame.poller
			addr_stack @a1, frame.ev_buf
			movi @a2, _POLL_MAX_EV
			invoke ospoll.wait

			if r0 <s 0 then
				t0 = mem64[stack + frame.imm_ready]
				if t0 == 0 then
					ev_s := r0
					addr_stack @a0, frame.poller
					invoke ospoll.close
					r0 := ev_s
					goto .done
				end
			elseif r0 >s 0 then
				ev_s := r0
				idx_s = 0
				while idx_s <u ev_s do
					t0 := idx_s
					t0 <<= 4
					addr_stack @a0, frame.ev_buf
					a0 += t0
					a1 = mem64[a0 + ospoll.PollEvent.user_data]
					if a1 <u cnt_s then
						a2 = mem32[a0 + ospoll.PollEvent.events]
						a1 <<= 2
						t1 = mem32[out_s + a1]
						t1 |= a2
						mem32[out_s + a1] = t1
					end
					idx_s += 1
				end
			end

			addr_stack @a0, frame.poller
			invoke ospoll.close

			r0 = 0
			idx_s = 0
			while idx_s <u cnt_s do
				t0 := idx_s
				t0 <<= 2
				t1 = mem32[out_s + t0]
				if t1 ~= 0 then
					r0 += 1
				end
				idx_s += 1
			end

		.done:
		end
		ret
	end

// ---- op 56: fd_create_temp(path_cstr) -> fd or -errno ----
align 16
fd_create_temp:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a1 := a0
			movi @a0, _AT_FDCWD
			movi @a2, _O_CREAT_TEMP
			movi @a3, _MODE_0600
			invoke osfs.openat
		end
		ret
	end

// ---- op 57: pipe_create(out_fds_ptr) -> 0 or -errno ----
align 16
pipe_create:
	do
		let a0 @ abi.arg0
		let r0 @ abi.ret0
		let t0 @ abi.t0
		let out_s @ abi.s0
		frame save abi.lr, abi.s0, locals(pair: i32[2]), align 16
			out_s := a0
			addr_stack @a0, frame.pair
			invoke osproc.pipe_create
			if r0 >=s 0 then
				t0 = mem32[stack + frame.pair + 0]
				t0 = sext32(t0)
				mem64[out_s + 0] = t0
				t0 = mem32[stack + frame.pair + 4]
				t0 = sext32(t0)
				mem64[out_s + 8] = t0
				r0 = 0
			end
		end
		ret
	end

// ---- sigpipe_set(ignore: u64) -> 0 or -errno ----
// ignore != 0 sets SIGPIPE (13) to SIG_IGN (1); ignore == 0 sets SIG_DFL (0).
align 16
sigpipe_set:
	if_abi linux
		if_arch aarch64
			sub sp, sp, 32
			cmp x0, 0
			cset x9, ne
			str x9, [sp, 0]
			str xzr, [sp, 8]
			str xzr, [sp, 16]
			str xzr, [sp, 24]
			mov x0, 13
			mov x1, sp
			mov x2, 0
			mov x3, 8
			mov x8, sys.SYS_RT_SIGACTION
			svc 0
			add sp, sp, 32
			ret
		elseif_arch x86
			sub rsp, 40
			xor eax, eax
			test rdi, rdi
			setne al
			mov qword [rsp + 0], rax
			mov qword [rsp + 8], 0
			mov qword [rsp + 16], 0
			mov qword [rsp + 24], 0
			mov edi, 13
			mov rsi, rsp
			xor edx, edx
			mov r10d, 8
			mov eax, sys.SYS_RT_SIGACTION
			syscall
			add rsp, 40
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			sub sp, sp, 32
			cmp x0, 0
			cset x9, ne
			str x9, [sp, 0]
			str xzr, [sp, 8]
			str xzr, [sp, 16]
			str xzr, [sp, 24]
			mov x0, 13
			mov x1, sp
			mov x2, 0
			mov x16, 46
			svc 0x80
			b.cc .sp_ok
			neg x0, x0
		.sp_ok:
			add sp, sp, 32
			ret
		elseif_arch x86
			sub rsp, 40
			xor eax, eax
			test rdi, rdi
			setne al
			mov qword [rsp + 0], rax
			mov qword [rsp + 8], 0
			mov qword [rsp + 16], 0
			mov qword [rsp + 24], 0
			mov edi, 13
			mov rsi, rsp
			xor edx, edx
			mov eax, 0x200002E
			syscall
			jnc .sp_ok
			neg rax
		.sp_ok:
			add rsp, 40
			ret
		end
	end

// ---- op 58: get_pid() -> pid ----
align 16
get_pid:
	if_abi linux
		if_arch aarch64
			mov x8, sys.SYS_GETPID
			svc 0
			ret
		elseif_arch x86
			mov eax, sys.SYS_GETPID
			syscall
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			mov x16, dar.SYS_GETPID
			svc 0x80
			ret
		elseif_arch x86
			mov eax, 0x2000014
			syscall
			ret
		end
	end

// ---- op 59: os_ids(out_buf: *u64) -> 0 ----
// Stores [getuid, geteuid, getgid, getegid, getppid] at out_buf[0..4].
align 16
os_ids:
	if_abi linux
		if_arch aarch64
			mov x9, x0
			mov x8, 174
			svc 0
			str x0, [x9, 0]
			mov x8, 175
			svc 0
			str x0, [x9, 8]
			mov x8, 176
			svc 0
			str x0, [x9, 16]
			mov x8, 177
			svc 0
			str x0, [x9, 24]
			mov x8, 173
			svc 0
			str x0, [x9, 32]
			mov x0, 0
			ret
		elseif_arch x86
			mov eax, 102
			syscall
			mov qword [rdi + 0], rax
			mov eax, 107
			syscall
			mov qword [rdi + 8], rax
			mov eax, 104
			syscall
			mov qword [rdi + 16], rax
			mov eax, 108
			syscall
			mov qword [rdi + 24], rax
			mov eax, 110
			syscall
			mov qword [rdi + 32], rax
			xor eax, eax
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			mov x9, x0
			mov x16, 24
			svc 0x80
			str x0, [x9, 0]
			mov x16, 25
			svc 0x80
			str x0, [x9, 8]
			mov x16, 47
			svc 0x80
			str x0, [x9, 16]
			mov x16, 43
			svc 0x80
			str x0, [x9, 24]
			mov x16, 39
			svc 0x80
			str x0, [x9, 32]
			mov x0, 0
			ret
		elseif_arch x86
			mov eax, 0x2000018
			syscall
			mov qword [rdi + 0], rax
			mov eax, 0x2000019
			syscall
			mov qword [rdi + 8], rax
			mov eax, 0x200002F
			syscall
			mov qword [rdi + 16], rax
			mov eax, 0x200002B
			syscall
			mov qword [rdi + 24], rax
			mov eax, 0x2000027
			syscall
			mov qword [rdi + 32], rax
			xor eax, eax
			ret
		end
	end

// ---- op 60: os_flock(fd: i64, op: i64) -> 0 or -errno ----
align 16
os_flock:
	if_abi linux
		if_arch aarch64
			mov x8, sys.SYS_FLOCK
			svc 0
			ret
		elseif_arch x86
			mov eax, sys.SYS_FLOCK
			syscall
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			mov x16, dar.SYS_FLOCK
			svc 0x80
			b.cc .flock_ok
			neg x0, x0
		.flock_ok:
			ret
		elseif_arch x86
			mov eax, 0x2000083
			syscall
			jnc .flock_ok
			neg rax
		.flock_ok:
			ret
		end
	end

// ---- op 61: os_fcntl(fd: i64, cmd: i64, arg: i64) -> ret or -errno ----
align 16
os_fcntl:
	if_abi linux
		if_arch aarch64
			mov x8, sys.SYS_FCNTL
			svc 0
			ret
		elseif_arch x86
			mov eax, sys.SYS_FCNTL
			syscall
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			mov x16, dar.SYS_FCNTL
			svc 0x80
			b.cc .fcntl_ok
			neg x0, x0
		.fcntl_ok:
			ret
		elseif_arch x86
			mov eax, 0x200005C
			syscall
			jnc .fcntl_ok
			neg rax
		.fcntl_ok:
			ret
		end
	end

// ---- op 62: os_ioctl(fd: i64, req: i64, arg: u64) -> ret or -errno ----
align 16
os_ioctl:
	if_abi linux
		if_arch aarch64
			mov x8, sys.SYS_IOCTL
			svc 0
			ret
		elseif_arch x86
			mov eax, sys.SYS_IOCTL
			syscall
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			mov x16, dar.SYS_IOCTL
			svc 0x80
			b.cc .ioctl_ok
			neg x0, x0
		.ioctl_ok:
			ret
		elseif_arch x86
			mov eax, 0x2000036
			syscall
			jnc .ioctl_ok
			neg rax
		.ioctl_ok:
			ret
		end
	end

// ---- op 63: os_rusage(who: i64, out_buf: *u8) -> 0 or -errno ----
align 16
os_rusage:
	if_abi linux
		if_arch aarch64
			mov x8, 165
			svc 0
			ret
		elseif_arch x86
			mov eax, 98
			syscall
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			mov x16, 117
			svc 0x80
			b.cc .rusage_ok
			neg x0, x0
		.rusage_ok:
			ret
		elseif_arch x86
			mov eax, 0x2000075
			syscall
			jnc .rusage_ok
			neg rax
		.rusage_ok:
			ret
		end
	end

// ---- op 64: os_rlimit(res: i64, is_set: i64, lim_buf: *u64) -> 0 or -errno ----
align 16
os_rlimit:
	if_abi linux
		if_arch aarch64
			cmp x1, 0
			mov x1, x0
			mov x0, 0
			b.ne .rl_set
			mov x3, x2
			mov x2, 0
			b .rl_call
		.rl_set:
			mov x3, 0
		.rl_call:
			mov x8, 261
			svc 0
			ret
		elseif_arch x86
			test rsi, rsi
			mov rsi, rdi
			jnz .rl_set
			mov r10, rdx
			xor edx, edx
			jmp .rl_call
		.rl_set:
			xor r10d, r10d
		.rl_call:
			xor edi, edi
			mov eax, 302
			syscall
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			cmp x1, 0
			mov x1, x2
			mov x16, 194
			b.eq .rl_call
			mov x16, 195
		.rl_call:
			svc 0x80
			b.cc .rl_ok
			neg x0, x0
		.rl_ok:
			ret
		elseif_arch x86
			test rsi, rsi
			mov rsi, rdx
			mov eax, 0x20000C2
			jz .rl_call
			mov eax, 0x20000C3
		.rl_call:
			syscall
			jnc .rl_ok
			neg rax
		.rl_ok:
			ret
		end
	end

// ---- op 65: os_mmap(req_buf: *const u64) -> ptr or -errno ----
// req_buf[0]=length, [1]=prot, [2]=flags, [3]=fd, [4]=offset
align 16
os_mmap:
	if_abi linux
		if_arch aarch64
			mov x9, x0
			mov x0, 0
			ldr x1, [x9, 0]
			ldr x2, [x9, 8]
			ldr x3, [x9, 16]
			ldr x4, [x9, 24]
			ldr x5, [x9, 32]
			mov x8, sys.SYS_MMAP
			svc 0
			ret
		elseif_arch x86
			mov rsi, qword [rdi + 0]
			mov rdx, qword [rdi + 8]
			mov r10, qword [rdi + 16]
			mov r8, qword [rdi + 24]
			mov r9, qword [rdi + 32]
			xor edi, edi
			mov eax, sys.SYS_MMAP
			syscall
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			mov x9, x0
			mov x0, 0
			ldr x1, [x9, 0]
			ldr x2, [x9, 8]
			ldr x3, [x9, 16]
			ldr x4, [x9, 24]
			ldr x5, [x9, 32]
			mov x16, dar.SYS_MMAP
			svc 0x80
			b.cc .mmap_ok
			neg x0, x0
		.mmap_ok:
			ret
		elseif_arch x86
			mov rsi, qword [rdi + 0]
			mov rdx, qword [rdi + 8]
			mov r10, qword [rdi + 16]
			mov r8, qword [rdi + 24]
			mov r9, qword [rdi + 32]
			xor edi, edi
			mov eax, 0x20000C5
			syscall
			jnc .mmap_ok
			neg rax
		.mmap_ok:
			ret
		end
	end

// ---- op 66: os_munmap(addr: u64, length: u64) -> 0 or -errno ----
align 16
os_munmap:
	if_abi linux
		if_arch aarch64
			mov x8, sys.SYS_MUNMAP
			svc 0
			ret
		elseif_arch x86
			mov eax, sys.SYS_MUNMAP
			syscall
			ret
		end
	elseif_abi darwin
		if_arch aarch64
			mov x16, dar.SYS_MUNMAP
			svc 0x80
			b.cc .munmap_ok
			neg x0, x0
		.munmap_ok:
			ret
		elseif_arch x86
			mov eax, 0x2000049
			syscall
			jnc .munmap_ok
			neg rax
		.munmap_ok:
			ret
		end
	end

end
