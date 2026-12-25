// cli/windows_os.asm — Windows Host OS Dispatch for Chai Python 3 CLI
// Targets: win64_a64, win64_x64 (Windows PE32+).
// Emits 0 bytes on import. Exports `region text` with `dispatch(envp, op, args_ptr) -> i64`
// matching `cli/chai.asm` `host_os_dispatch`, plus zero-byte `env_get` / `env_set` aliases.
//
// Supported operations (via std/os/{fs,io,proc} and std/crypto/random facades):
//   Filesystem & CWD:
//     1  exists(path)                          -> 1 | 0
//     2  is_dir(path)                          -> 1 | 0
//     3  file_size(path)                       -> size >= 0 | -1
//     4  mkdir(path, mode)                     -> 0 | -1
//     5  rmdir(path)                           -> 0 | -1
//     6  remove(path)                          -> 0 | -1
//     7  rename(old_path, new_path)            -> 0 | -1
//     8  getcwd(buf, cap)                      -> len > 0 | -1
//     9  chdir(path)                           -> 0 | -1
//     10 listdir(path, out, out_cap, scr_16k)  -> bytes written >= 0 | -1
//     56 fd_create_temp(path)                  -> handle >= 0 | -1
//     60 os_flock(handle, op)                  -> 0 | -1
//   Random:
//     11 urandom(buf, len)                     -> 0 | -1
//   Process & Environment:
//     50..52 spawn, wait, terminate; 55 pipe polling; 58 process ID
//     13 find_on_path(name, dst, cap)          -> len > 0 | 0
//     57 pipe_create(out_fds_ptr)              -> 0 | -1
//   Standard I/O & Handle I/O:
//     14 read_fd(fd_or_handle, buf, len)       -> bytes read >= 0 | -1
//     15 isatty(fd_or_handle)                  -> 1 | 0
//     16 write_stderr(buf, len)                -> bytes written >= 0 | -1
//     53 fd_write(fd_or_handle, buf, len)      -> bytes written >= 0 | -1
//     54 fd_close(handle)                      -> 0 | -1
//   Dynamic Libraries & C FFI (ctypes):
//     40 dlopen(path, flags)                   -> handle | 0
//     41 dlsym(handle, sym)                    -> fn_ptr | 0
//     42 dlclose(handle)                       -> 0 | -1
//     43 ffi_call(fn, gp_args, fp_args, out_fp)-> ret0
//
// Explicitly unsupported on Windows (returns ERR_UNSUPPORTED = -38 / -ENOSYS):
//   59 (POSIX uid/gid/ppid), 61..64 (fcntl/ioctl/rusage/rlimit).
//
// windows_host.asm emits all dependencies, including the Winsock transport.

module_version 1, 0, 0

if_abi win64
else
	assert 0
end

import "std/abi/win32.asm" as w32
import "std/ffi.asm" as ffi
import "std/os/io.asm" as osio
import "std/os/fs.asm" as osfs
import "std/os/proc.asm" as osproc
import "windows_process.asm" as child
import "windows_mapping.asm" as mapping
import "std/os/net.asm" as osnet

dll_import kernel, "KERNEL32.dll"
	FlushViewOfFile
	FreeLibrary
	GetCurrentProcessId
	GetLastError
	GetModuleHandleA
	GetProcAddress
	GetStdHandle
	LoadLibraryA
end
contract iat_FlushViewOfFile
	callback
	inputs abi.arg0, abi.arg1
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_FreeLibrary
	callback
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_GetLastError
	callback
	inputs none
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_GetModuleHandleA
	callback
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_GetProcAddress
	callback
	inputs abi.arg0, abi.arg1
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_GetStdHandle
	callback
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_GetCurrentProcessId
	callback
	inputs none
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_LoadLibraryA
	callback
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
import "std/crypto/random.asm" as osrand

// Explicit unsupported-operation error code (-ENOSYS)
ERR_UNSUPPORTED = -38

// Symbolic layout guards (no hardcoded struct offsets)
assert osfs.DirWalker.SIZE == 48
assert osfs.DirWalkEntry.SIZE == 24
assert osfs.DirWalkEntry.path_ptr == 0
assert osfs.DirWalkEntry.path_len == 8

// Zero-byte environment facade aliases for Windows CLI startup/env wiring
alias env_get = osproc.env_get
alias env_set = osproc.env_set

// dispatch(envp, op, args_ptr) -> i64
contract dispatch
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile, flags
	stack_net 0
end

contract _dir_walk_init_1
	inputs    abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs   abi.ret0
	clobbers  abi.volatile, abi.lr, flags
	stack_net 0
end

region text, align=16

// _dir_walk_init_1(walker, root_path, scratch, scratch_cap) -> 0 | -1
// Passes max_depth = 1 in the ABI-specific 5th argument slot (x4 on win64_a64, [rsp+32] on win64_x64).
if_arch aarch64
	align 4
	_dir_walk_init_1:
		mov x4, 1
		b osfs.dir_walk_init
	elseif_arch x86_64
		align 16
	_dir_walk_init_1:
		frame outargs 48, align 16
			mov qword [rsp + 32], 1
			call osfs.dir_walk_init
		end
		ret
	else
		assert 0
end

// dispatch(envp, op, args_ptr) -> i64
align 16
dispatch:
	do
		let op @ abi.s1, args @ abi.s2
		let out_p @ abi.s3, out_cap @ abi.s4
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let r0 @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		frame save abi.lr, abi.s1, abi.s2, abi.s3, abi.s4, outargs 32, locals(walker: u8[48], ent: u8[24], out_pos: u64), align 16
			op := a1
			args := a2

			match op
				when 1 then
					// exists(path) -> 1 | 0
					a0 = mem64[args + 0]
					invoke osfs.exists
				when 2 then
					// is_dir(path) -> 1 | 0
					a0 = mem64[args + 0]
					invoke osfs.is_dir
				when 3 then
					// file_size(path) -> size >= 0 | -1
					a0 = mem64[args + 0]
					invoke osfs.file_size
				when 4 then
					// mkdir(path, mode) -> 0 | -1 (win32_fs returns 1/0)
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					invoke osfs.mkdir
					if r0 == 0 then
						r0 = -1
					else
						r0 = 0
					end
				when 5 then
					// rmdir(path) -> 0 | -1 (win32_fs returns 1/0)
					a0 = mem64[args + 0]
					invoke osfs.rmdir
					if r0 == 0 then
						r0 = -1
					else
						r0 = 0
					end
				when 6 then
					// remove(path) -> 0 | -1 (win32_fs returns 1/0)
					a0 = mem64[args + 0]
					invoke osfs.remove
					if r0 == 0 then
						r0 = -1
					else
						r0 = 0
					end
				when 7 then
					// rename(old_path, new_path) -> 0 | -1 (win32_fs returns 1/0)
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					invoke osfs.rename
					if r0 == 0 then
						r0 = -1
					else
						r0 = 0
					end
				when 8 then
					// getcwd(buf, cap) -> len > 0 | -1 (0 or >= cap means error/truncation)
					out_cap = mem64[args + 8]
					a0 = mem64[args + 0]
					a1 := out_cap
					invoke osfs.getcwd
					if r0 == 0 then
						r0 = -1
					elseif r0 >=u out_cap then
						r0 = -1
					end
				when 9 then
					// chdir(path) -> 0 | -1 (win32_fs returns 1/0)
					a0 = mem64[args + 0]
					invoke osfs.chdir
					if r0 == 0 then
						r0 = -1
					else
						r0 = 0
					end
				when 10 then
					// listdir(path, out_buf, out_cap, scratch_16k) -> NUL-separated basenames
					out_p = mem64[args + 8]
					out_cap = mem64[args + 16]
					t0 = 0
					mem64[stack + frame.out_pos] = t0
					addr_stack @a0, frame.walker
					a1 = mem64[args + 0]
					a2 = mem64[args + 24]
					movi @a3, 16384
					invoke _dir_walk_init_1
					if r0 <s 0 then
						goto .done
					end
					repeat
						addr_stack @a0, frame.walker
						addr_stack @a1, frame.ent
						invoke osfs.dir_walk_next
						if r0 <s 0 then
							goto .walk_error
						elseif r0 == 0 then
							break
						end
						// Extract basename from ent.path_ptr[0..ent.path_len]
						t0 = mem64[stack + frame.ent + osfs.DirWalkEntry.path_ptr]
						t1 = mem32[stack + frame.ent + osfs.DirWalkEntry.path_len]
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
						a2 = mem64[stack + frame.out_pos]
						a0 := a2
						a0 += t1
						a0 += 1
						if a0 <=u out_cap then
							a1 = 0
							while a1 <u t1 do
								a3 = mem8[t0 + a1]
								mem8[out_p + a2] = a3
								a2 += 1
								a1 += 1
							end
							a3 = 0
							mem8[out_p + a2] = a3
							a2 += 1
							mem64[stack + frame.out_pos] = a2
						else
							r0 = -34
							goto .walk_error
						end
					until a2 >u out_cap
					goto .walk_close
					.walk_error:
					mem64[stack + frame.out_pos] = r0
					.walk_close:
					addr_stack @a0, frame.walker
					invoke osfs.dir_walk_close
					r0 = mem64[stack + frame.out_pos]
				when 11 then
					// urandom(buf, len) -> 0 | -1
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					invoke osrand.fill_bytes
				when 13 then
					// find_on_path(name, dst_buf, cap) -> len > 0 | 0 (Win64 takes 3 args)
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					a2 = mem64[args + 16]
					invoke osproc.find_on_path
				when 14 then
					// read_fd(fd_or_handle, buf, len) -> bytes read >= 0 | -1
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					a2 = mem64[args + 16]
					invoke osio.read
				when 15 then
					// isatty(fd_or_handle) -> 1 | 0
					a0 = mem64[args + 0]
					invoke osio.isatty
				when 16 then
					// write_stderr(buf, len) -> bytes written >= 0 | -1
					movi @a0, osio.STDERR_FD
					a1 = mem64[args + 0]
					a2 = mem64[args + 8]
					invoke osio.write_all
				when 20 then
					a0 = mem64[args]
					invoke osnet.resolve_ipv4
				when 21 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					a2 = mem64[args + 16]
					invoke osnet.tcp_listen
				when 22 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					invoke osnet.tcp_accept
				when 23 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					invoke osnet.tcp_connect
				when 24 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					a2 = mem64[args + 16]
					invoke osnet.send_all
				when 25 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					a2 = mem64[args + 16]
					invoke osnet.recv_some
				when 26 then
					a0 = mem64[args]
					invoke osnet.close
				when 27 then
					a0 = mem64[args]
					invoke osnet.local_port
				when 28 then
					invoke osnet.udp_socket
				when 29 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					a2 = mem64[args + 16]
					invoke osnet.udp_bind
				when 30 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					invoke osnet.set_nonblock
					if r0 <s 0 then
						a0 = mem64[args]
						a1 = mem64[args + 8]
						invoke child.set_pipe_mode
					end
				when 40 then
					// dlopen(path, flags) -> handle | 0 (NULL path loads current module)
					a0 = mem64[args + 0]
					if a0 == 0 then
						addr @t0, iat_GetModuleHandleA
						t0 = mem64[t0]
						invoke_ind @t0 // advise:contract iat_GetModuleHandleA
					else
						addr @t0, iat_LoadLibraryA
						t0 = mem64[t0]
						invoke_ind @t0 // advise:contract iat_LoadLibraryA
					end
				when 41 then
					// dlsym(handle, sym) -> fn_ptr | 0
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					addr @t0, iat_GetProcAddress
					t0 = mem64[t0]
					invoke_ind @t0 // advise:contract iat_GetProcAddress
				when 42 then
					// GetModuleHandle(NULL) returned a borrowed handle.
					a0 = 0
					addr @t0, iat_GetModuleHandleA
					t0 = mem64[t0]
					invoke_ind @t0 // advise:contract iat_GetModuleHandleA
					t0 = mem64[args]
					if r0 == t0 then
						r0 = 0
						goto .done
					end
					a0 := t0
					addr @t0, iat_FreeLibrary
					t0 = mem64[t0]
					invoke_ind @t0 // advise:contract iat_FreeLibrary
					if r0 == 0 then
						r0 = -1
					else
						r0 = 0
					end
				when 43 then
					// ffi_call(fn_ptr, gp_args, fp_args, out_fp) -> ret0 (writes *out_fp)
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					a2 = mem64[args + 16]
					a3 = mem64[args + 24]
					invoke ffi.call_c
				when 50 then
					a0 := args
					invoke child.spawn
				when 51, 52 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					a2 := op
					invoke child.collect
				when 53 then
					// fd_write(fd_or_handle, buf, len) -> bytes written >= 0 | -1
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					a2 = mem64[args + 16]
					invoke osio.write
				when 54 then
					// fd_close(handle) -> 0 | -1 (win32_fs returns 1/0)
					a0 = mem64[args + 0]
					if a0 <=u 2 then
						t1 = -10
						t1 -= a0
						a0 := t1
						addr @t0, iat_GetStdHandle
						t0 = mem64[t0]
						invoke_ind @t0 // advise:contract iat_GetStdHandle
						a0 := r0
					end
					invoke osfs.close
					if r0 == 0 then
						r0 = -1
					else
						r0 = 0
					end
				when 55 then
					a0 := args
					invoke child.poll
				when 56 then
					// fd_create_temp(path_cstr) -> handle >= 0 | -1 (exclusive CREATE_NEW)
					a0 = mem64[args + 0]
					movi @a1, w32.GENERIC_READ | w32.GENERIC_WRITE
					movi @a2, w32.CREATE_NEW
					movi @a3, w32.FILE_ATTRIBUTE_NORMAL
					invoke osfs.open
					if r0 <s 0 then
						addr @t0, iat_GetLastError
						t0 = mem64[t0]
						invoke_ind @t0 // advise:contract iat_GetLastError
						if r0 == w32.ERROR_FILE_EXISTS then
							r0 = -17
						elseif r0 == w32.ERROR_ALREADY_EXISTS then
							r0 = -17
						else
							r0 = -1
						end
					end
				when 57 then
					// pipe_create(out_fds_ptr) -> 0 | -1 (WinPipe is {read_h: u64, write_h: u64})
					a0 = mem64[args + 0]
					a1 = 0
					invoke osproc.pipe_create
					if r0 == 0 then
						r0 = -1
					else
						r0 = 0
					end
				when 58 then
					addr @t0, iat_GetCurrentProcessId
					t0 = mem64[t0]
					invoke_ind @t0 // advise:contract iat_GetCurrentProcessId
				when 60 then
					// os_flock(handle, op) -> 0 | -1
					a0 = mem64[args + 0]
					a1 = mem64[args + 8]
					invoke osfs.flock
				when 65 then
					a0 = mem64[args]
					invoke mapping.open
				when 66 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					invoke osfs.unmap_file_ro
				when 67 then
					r0 = 1
				when 68 then
					// Win64 x64 assigns GP and FP arguments by position.
					if_arch x86
						mov eax, 1
					elseif_arch aarch64
						mov x0, 0
					end
				when 69 then
					a0 = mem64[args]
					a1 = mem64[args + 8]
					addr @t0, iat_FlushViewOfFile
					t0 = mem64[t0]
					invoke_ind @t0 // advise:contract iat_FlushViewOfFile
				else
					movi @r0, ERR_UNSUPPORTED
			end
			.done:
		end
		ret
	end

	emit mapping.text
	emit ffi.text

end
