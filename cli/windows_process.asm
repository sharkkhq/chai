// The CLI owns the process list. Keep handles until wait collects the exit
// status, including when a child exits before the first poll.
import "std/abi/win32.asm" as win
import "std/os/proc.asm" as proc
import "std/os/fs.asm" as files
import "std/os/vm.asm" as pages
import "std/os/time.asm" as clock
import "std/os/net.asm" as net

struct Child, layout=c
	info: win.ProcessInformation
	next: ptr
	startup: win.StartupInfoA
	owned: u64[3]
end

region data, nobits
_head: reserve u64[1]
end

dll_import kernel, "KERNEL32.dll"
	CreateProcessA
	GetStdHandle
	GetLastError
	PeekNamedPipe
	SetNamedPipeHandleState
end

contract iat_CreateProcessA
	callback
	inputs abi.arg0, abi.arg1, abi.arg2, abi.arg3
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
contract iat_GetLastError
	callback
	inputs none
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_PeekNamedPipe
	callback
	inputs abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract iat_SetNamedPipeHandleState
	callback
	inputs abi.arg0, abi.arg1, abi.arg2, abi.arg3
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract spawn
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract collect
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract poll
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract set_pipe_mode
	inputs abi.arg0, abi.arg1
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end
contract _pack
	inputs abi.arg0, abi.arg1, abi.arg2
	outputs abi.ret0
	clobbers abi.volatile_gp, flags
	stack_net 0
end

region text, align=16
// Count first, then write. Quote argv per CommandLineToArgvW; environment
// entries are copied verbatim with a double NUL terminator.
_pack:
	do
		let a0 @ abi.arg0, dst @ abi.arg1, quote @ abi.arg2, src @ abi.arg3, vector @ abi.s0
		let pos @ abi.ret0, value @ abi.t0, slashes @ abi.t1
		frame save abi.s0, align 16
			vector := a0
			pos = 0
			repeat
				src = mem64[vector]
				if src == 0 then
					break
				end
				vector += 8
				if quote ~= 0 then
					if pos ~= 0 then
						if dst ~= 0 then
							value = 32
							mem8[dst + pos] = value
						end
						pos += 1
						// cmd.exe parses the entire /c tail, not a CRT argv vector.
						if quote == 2 then
							quote = 0
							goto .verbatim
						end
					end
					if dst ~= 0 then
						value = 34
						mem8[dst + pos] = value
					end
					pos += 1
				end
			.verbatim:
				slashes = 0
				repeat
					value = mem8[src]
					if quote ~= 0 then
						if value == 34 then
							slashes += 1
						elseif value ~= 0 then
							if value == 92 then
								slashes += 1
							else
								slashes = 0
							end
							goto .copy
						end
						value = 92
						while slashes ~= 0 do
							if dst ~= 0 then
								mem8[dst + pos] = value
							end
							pos += 1
							slashes -= 1
						end
						value = 34
					end
					.copy:
					if dst ~= 0 then
						mem8[dst + pos] = value
					end
					pos += 1
					value = mem8[src]
					src += 1
				until value == 0
			until src == 0
			// VirtualAlloc zeroes the trailing terminators.
			pos += 2
		end
		ret
	end

align 16
spawn:
	do
		let args @ abi.s0, child @ abi.s1, index @ abi.s2, mode @ abi.s3, result @ abi.s4
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let rv @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, outargs 80, locals(pair: u64[2], env: ptr, command: ptr, bytes: u64), align 16
			args := a0
			result = -1
			a0 = mem64[args + 8]
			a1 = 0
			mode = mem64[args + 32]
			mode >>= 7
			mode += 1
			a2 := mode
			invoke _pack
			index := rv
			index += Child.SIZE
			a0 = mem64[args + 16]
			if a0 ~= 0 then
				a1 = 0
				a2 = 0
				invoke _pack
				rv += index
			else
				rv := index
			end
			mem64[stack + frame.bytes] = rv
			a0 := rv
			invoke pages.alloc_rw
			if rv == 0 then
				goto .done
			end
			child := rv
			a0 = mem64[args + 8]
			a1 := child
			a1 += Child.SIZE
			mem64[stack + frame.command] = a1
			a2 := mode
			invoke _pack
			a0 = mem64[args + 16]
			mem64[stack + frame.env] = a0
			if a0 ~= 0 then
				a1 := child
				a1 += index
				mem64[stack + frame.env] = a1
				a2 = 0
				invoke _pack
			end
			t0 = win.StartupInfoA.SIZE
			mem32[child + Child.startup + win.StartupInfoA.cb] = t0:32
			t0 = win.STARTF_USESTDHANDLES
			mem32[child + Child.startup + win.StartupInfoA.dw_flags] = t0:32
			mode = mem64[args + 32]
			index = 0
			while index <u 3 do
				t0 := mode
				t0 &= 1
				if t0 ~= 0 then
					addr_stack @a0, frame.pair
					a1 = 1
					invoke proc.pipe_create
					if rv == 0 then
						goto .cleanup
					end
					if index == 0 then
						t0 = mem64[stack + frame.pair]
						a0 = mem64[stack + frame.pair + 8]
					else
						t0 = mem64[stack + frame.pair + 8]
						a0 = mem64[stack + frame.pair]
					end
					t1 = mem64[args + 40]
					mem64[t1 + index * 8] = a0
					t1 := child
					t1 += Child.owned
					mem64[t1 + index * 8] = t0
					a1 = 0
					invoke proc.pipe_set_inherit
					if rv == 0 then
						goto .cleanup
					end
					t1 := child
					t1 += Child.owned
					rv = mem64[t1 + index * 8]
				else
					t0 := mode
					t0 &= 16
					if t0 ~= 0 then
						addr @a0, _null_device
						movi @a1, win.GENERIC_READ | win.GENERIC_WRITE
						a2 = win.OPEN_EXISTING
						a3 = win.FILE_ATTRIBUTE_NORMAL
						invoke files.open
						if rv <s 0 then
							goto .cleanup
						end
						t1 := child
						t1 += Child.owned
						mem64[t1 + index * 8] = rv
						a0 := rv
						a1 = 1
						invoke proc.pipe_set_inherit
						if rv == 0 then
							goto .cleanup
						end
						t1 := child
						t1 += Child.owned
						rv = mem64[t1 + index * 8]
					else
						a0 = -10
						a0 -= index
						addr @t0, iat_GetStdHandle
						t0 = mem64[t0]
						invoke_ind @t0 // advise:contract iat_GetStdHandle
					end
				end
				t1 := child
				t1 += Child.startup
				t1 += win.StartupInfoA.h_std_input
				mem64[t1 + index * 8] = rv
				mode >>= 1
				index += 1
			end
			mode &= 1
			if mode ~= 0 then
				t0 = mem64[child + Child.startup + win.StartupInfoA.h_std_output]
				mem64[child + Child.startup + win.StartupInfoA.h_std_error] = t0
			end
			a0 = mem64[args]
			a1 = mem64[stack + frame.command]
			a2 = 0
			a3 = 0
			if_arch aarch64
				mov x4, 1
				mov x5, 0
				ldr x6, [sp, frame.env]
				ldr x7, [@args, 24]
				add @t0, @child, Child.startup
				stp @t0, @child, [sp]
			elseif_arch x86
				mov qword [rsp + 32], 1
				mov qword [rsp + 40], 0
				mov @t0, [rsp + frame.env]
				mov [rsp + 48], @t0
				mov @t0, [@args + 24]
				mov [rsp + 56], @t0
				lea @t0, [@child + Child.startup]
				mov [rsp + 64], @t0
				mov [rsp + 72], @child
			end
			addr @t0, iat_CreateProcessA
			t0 = mem64[t0]
			invoke_ind @t0 // advise:contract iat_CreateProcessA
			if rv == 0 then
				addr @t0, iat_GetLastError
				t0 = mem64[t0]
				invoke_ind @t0 // advise:contract iat_GetLastError
				if rv == 2 then
					result = -2
				end
			else
				result = mem32[child + win.ProcessInformation.dw_process_id]
				addr @t0, _head
				t1 = mem64[t0]
				mem64[child + Child.next] = t1
				mem64[t0] = child
			end
			.cleanup:
			index = 0
			while index <u 3 do
				t1 := child
				t1 += Child.owned
				a0 = mem64[t1 + index * 8]
				if a0 ~= 0 then
					invoke files.close
				end
				if result <s 0 then
					t1 = mem64[args + 40]
					a0 = mem64[t1 + index * 8]
					if a0 >=s 0 then
						invoke files.close
					end
				end
				index += 1
			end
			if result <s 0 then
				a0 := child
				a1 = mem64[stack + frame.bytes]
				invoke pages.free
			end
			.done:
			rv := result
		end
		ret
	end

align 16
collect:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, rv @ abi.ret0, t0 @ abi.t0
		let link @ abi.s0, child @ abi.s1, result @ abi.s2
		frame save abi.lr, abi.s0, abi.s1, abi.s2, locals(code: u32), align 16
			addr @link, _head
			result = -1
			repeat
				child = mem64[link]
				if child == 0 then
					goto .done
				end
				t0 = mem32[child + win.ProcessInformation.dw_process_id]
				if t0 == a0 then
					break
				end
				link := child
				link += Child.next
			until child == 0
			a0 := child
			if a2 == 52 then
				if a1 ~= 0 then
					invoke proc.terminate
					if rv == 0 then
						goto .done
					end
				end
				result = 0
				goto .done
			end
			if a1 == 0 then
				a1 = -1
			else
				a1 = 0
			end
			invoke proc.wait
			if rv == win.WAIT_TIMEOUT then
				result = -2
				goto .done
			end
			if rv ~= 0 then
				goto .done
			end
			a0 := child
			addr_stack @a1, frame.code
			invoke proc.exit_code
			if rv ~= 0 then
				result = mem32[stack + frame.code]
			end
			t0 = mem64[child + Child.next]
			mem64[link] = t0
			a0 := child
			invoke proc.close
			a0 := child
			a1 = 0
			invoke pages.free
			.done:
			rv := result
		end
		ret
	end

align 16
set_pipe_mode:
	do
		let a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, t0 @ abi.t0, rv @ abi.ret0
		frame save abi.lr, locals(mode: u32), align 16
			mem32[stack + frame.mode] = a1:32
			addr_stack @a1, frame.mode
			a2 = 0
			a3 = 0
			addr @t0, iat_SetNamedPipeHandleState
			t0 = mem64[t0]
			invoke_ind @t0 // advise:contract iat_SetNamedPipeHandleState
			rv -= 1
		end
		ret
	end

align 16
poll:
	do
		let args @ abi.s0, index @ abi.s1, ready @ abi.s2, start @ abi.s3, events @ abi.s4
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let rv @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, outargs 48, locals(available: u32, socket: win.WsaPollFd), align 16
			args := a0
			invoke clock.clock_monotonic_ns
			start := rv
			repeat
				ready = 0
				index = 0
				t0 = mem64[args + 16]
				while index <u t0 do
					t1 = mem64[args + 8]
					events = mem32[t1 + index * 4]
					t1 = mem64[args]
					a0 = mem64[t1 + index * 8]
					mem64[stack + frame.socket + win.WsaPollFd.fd] = a0
					t0 = 0
					t1 := events
					t1 &= 1
					if t1 ~= 0 then
						t0 = win.POLLIN
					end
					t1 := events
					t1 &= 2
					if t1 ~= 0 then
						t0 |= win.POLLOUT
					end
					mem16[stack + frame.socket + win.WsaPollFd.events] = t0
					addr_stack @a0, frame.socket
					a1 = 1
					a2 = 0
					invoke net.poll
					if rv == 0 then
						events = 0
						goto .save
					elseif rv >s 0 then
						t0 = mem16[stack + frame.socket + win.WsaPollFd.revents]
						t1 := t0
						t1 &= win.POLLNVAL
						if t1 == 0 then
							events := t0
							events &= 3
							events <<= 2
							t1 := t0
							t1 &= win.POLLIN
							if t1 ~= 0 then
								events |= 1
							end
							t0 &= win.POLLOUT
							if t0 ~= 0 then
								events |= 2
							end
							goto .save
						end
					end
					t1 := events
					t1 &= 1
					events &= 2
					if t1 ~= 0 then
						t1 = mem64[args]
						a0 = mem64[t1 + index * 8]
						a1 = 0
						a2 = 0
						a3 = 0
						if_arch aarch64
							add x4, sp, frame.available
							mov x5, 0
						elseif_arch x86
							lea @t0, [rsp + frame.available]
							mov [rsp + 32], @t0
							mov qword [rsp + 40], 0
						end
						addr @t0, iat_PeekNamedPipe
						t0 = mem64[t0]
						invoke_ind @t0 // advise:contract iat_PeekNamedPipe
						if rv == 0 then
							events |= 8
						else
							t0 = mem32[stack + frame.available]
							if t0 ~= 0 then
								events |= 1
							end
						end
					end
				.save:
					t1 = mem64[args + 32]
					mem32[t1 + index * 4] = events:32
					if events ~= 0 then
						ready += 1
					end
					index += 1
					t0 = mem64[args + 16]
				end
				if ready ~= 0 then
					break
				end
				invoke clock.clock_monotonic_ns
				rv -= start
				t0 = mem64[args + 24]
				if t0 >=s 0 then
					movi @t1, 1000000
					t0 *= t1
					if rv >=u t0 then
						break
					end
				end
				movi @a0, 1000000
				invoke clock.sleep_ns
			until rv <s 0
			rv := ready
		end
		ret
	end
_null_device: byte "NUL", 0
end
