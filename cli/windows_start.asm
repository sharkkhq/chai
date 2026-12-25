// Native Win64 entry for PE32+ (RVA origin 0). Import is zero-byte.
// Emit start(entry_fn=main), then iat / idt / rdata in the corresponding sections.
// The entry receives UTF-8 (argc, argv, envp); its return value goes to ExitProcess.

module_version 1, 0, 0

if_abi win64
	_CP_UTF8 = 65001
	_WC_ERR_INVALID_CHARS = 0x80
	_HEAP_ZERO_MEMORY = 8

	import "std/os/net.asm" as osnet
	dll_import _startup_k32, "KERNEL32.dll"
		ExitProcess
		GetCommandLineW
		GetEnvironmentStringsW
		FreeEnvironmentStringsW
		GetProcessHeap
		HeapAlloc
		WideCharToMultiByte
		LocalFree
	end

	dll_import _startup_shell, "SHELL32.dll"
		CommandLineToArgvW
	end

	contract iat_ExitProcess
		callback
		inputs abi.arg0
		outputs none
		clobbers abi.volatile, flags
		stack_net 0
		noreturn
	end

	contract iat_GetCommandLineW
		callback
		inputs none
		outputs abi.ret0
		clobbers abi.volatile, flags
		stack_net 0
	end

	contract iat_CommandLineToArgvW
		callback
		inputs abi.arg0, abi.arg1
		outputs abi.ret0
		clobbers abi.volatile, flags
		stack_net 0
	end

	contract iat_GetEnvironmentStringsW
		callback
		inputs none
		outputs abi.ret0
		clobbers abi.volatile, flags
		stack_net 0
	end

	contract iat_FreeEnvironmentStringsW
		callback
		inputs abi.arg0
		outputs abi.ret0
		clobbers abi.volatile, flags
		stack_net 0
	end

	contract iat_GetProcessHeap
		callback
		inputs none
		outputs abi.ret0
		clobbers abi.volatile, flags
		stack_net 0
	end

	contract iat_HeapAlloc
		callback
		inputs abi.arg0, abi.arg1, abi.arg2
		outputs abi.ret0
		clobbers abi.volatile, flags
		stack_net 0
	end

	contract iat_WideCharToMultiByte
		callback
		inputs abi.arg0, abi.arg1, abi.arg2, abi.arg3
		outputs abi.ret0
		clobbers abi.volatile, flags
		stack_net 0
	end

	contract iat_LocalFree
		callback
		inputs abi.arg0
		outputs abi.ret0
		clobbers abi.volatile, flags
		stack_net 0
	end

	region start(entry_fn)
	align 16
	_start:
		do
			let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, rv @ abi.ret0
			let t0 @ abi.t0, t1 @ abi.t1
			let wide_argv @ abi.s0, argc @ abi.s1, argv @ abi.s2
			let wide_env @ abi.s3, envp @ abi.s4
			frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, outargs 32, locals(count: u32, index: u64, env_count: u64, cursor: u64), align 16
				addr @t1, iat_GetCommandLineW
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_GetCommandLineW
				if rv == 0 then
					goto .failed
				end
				a0 := rv
				addr_stack @a1, frame.count
				addr @t1, iat_CommandLineToArgvW
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_CommandLineToArgvW
				if rv == 0 then
					goto .failed
				end
				wide_argv := rv
				argc = smem32[stack + frame.count]
				if argc <=s 0 then
					goto .failed
				end
				a0 := argc
				invoke _array
				if rv == 0 then
					goto .failed
				end
				argv := rv
				t0 = 0
				mem64[stack + frame.index] = t0
				.argv_loop:
				t0 = mem64[stack + frame.index]
				if t0 >=u argc then
					goto .argv_done
				end
				a0 = mem64[wide_argv + t0 * 8]
				invoke _convert
				if rv == 0 then
					goto .failed
				end
				t0 = mem64[stack + frame.index]
				mem64[argv + t0 * 8] = rv
				t0 += 1
				mem64[stack + frame.index] = t0
				goto .argv_loop
				.argv_done:
				a0 := wide_argv
				addr @t1, iat_LocalFree
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_LocalFree

				addr @t1, iat_GetEnvironmentStringsW
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_GetEnvironmentStringsW
				if rv == 0 then
					goto .failed
				end
				wide_env := rv
				t0 := wide_env
				t1 = 0
				mem64[stack + frame.env_count] = t1
				.env_count_loop:
				t1 = mem16[t0]
				if t1 == 0 then
					goto .env_count_done
				end
				t1 = mem64[stack + frame.env_count]
				t1 += 1
				mem64[stack + frame.env_count] = t1
				.env_skip:
				t1 = mem16[t0]
				if t1 == 0 then
					goto .env_next
				end
				t0 += 2
				goto .env_skip
				.env_next:
				t0 += 2
				goto .env_count_loop
				.env_count_done:
				a0 = mem64[stack + frame.env_count]
				invoke _array
				if rv == 0 then
					goto .failed
				end
				envp := rv
				t0 = 0
				mem64[stack + frame.index] = t0
				t0 := wide_env
				.env_loop:
				t1 = mem16[t0]
				if t1 == 0 then
					goto .env_done
				end
				mem64[stack + frame.cursor] = t0
				a0 := t0
				invoke _convert
				if rv == 0 then
					goto .failed
				end
				t0 = mem64[stack + frame.index]
				mem64[envp + t0 * 8] = rv
				t0 += 1
				mem64[stack + frame.index] = t0
				t0 = mem64[stack + frame.cursor]
				.env_advance:
				t1 = mem16[t0]
				if t1 == 0 then
					goto .env_advance_done
				end
				t0 += 2
				goto .env_advance
				.env_advance_done:
				t0 += 2
				goto .env_loop
				.env_done:
				a0 := wide_env
				addr @t1, iat_FreeEnvironmentStringsW
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_FreeEnvironmentStringsW

				invoke osnet.init
				if rv ~= 0 then
					goto .failed
				end
				a0 := argc
				a1 := argv
				a2 := envp
				invoke entry_fn
				argc := rv
				invoke osnet.cleanup
				rv := argc
				goto .finish
				.failed:
				rv = 2
				.finish:
			end
			a0 := rv
			tail_invoke _exit
		end

	align 16
	_array:
		do
			let a0 @ abi.arg0, rv @ abi.ret0, t0 @ abi.t0
			movi @t0, 0x1FFFFFFFFFFFFFFF
			if a0 >=u t0 then
				rv = 0
				ret
			end
			a0 += 1
			a0 <<= 3
			tail_invoke _alloc
		end

	align 16
	_alloc:
		do
			let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, rv @ abi.ret0
			let t1 @ abi.t1, size @ abi.s0
			frame save abi.lr, abi.s0, outargs 32, align 16
				size := a0
				addr @t1, iat_GetProcessHeap
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_GetProcessHeap
				if rv == 0 then
					goto .done
				end
				a0 := rv
				a1 = _HEAP_ZERO_MEMORY
				a2 := size
				addr @t1, iat_HeapAlloc
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_HeapAlloc
				.done:
			end
			ret
		end

	align 16
	_convert:
		do
			let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, rv @ abi.ret0
			let src @ abi.s0, output @ abi.s1, size @ abi.s2
			frame save abi.lr, abi.s0, abi.s1, abi.s2, align 16
				src := a0
				a1 = 0
				a2 = 0
				invoke _wide_call
				if rv == 0 then
					goto .done
				end
				size := rv
				a0 := size
				invoke _alloc
				if rv == 0 then
					goto .done
				end
				output := rv
				a0 := src
				a1 := output
				a2 := size
				invoke _wide_call
				if rv == 0 then
					goto .done
				end
				rv := output
				.done:
			end
			ret
		end

	align 16
	_wide_call:
		do
			let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
			let t0 @ abi.t0, t1 @ abi.t1
			frame save abi.lr, outargs 64, align 16
				t0 := a2
				if_arch aarch64
					mov x4, @a1
					mov x5, @t0
					mov x6, 0
					mov x7, 0
				elseif_arch x86_64
					mov [rsp + 32], @a1
					mov [rsp + 40], @t0
					mov qword [rsp + 48], 0
					mov qword [rsp + 56], 0
				end
				a3 = -1
				a2 := a0
				a1 = _WC_ERR_INVALID_CHARS
				a0 = _CP_UTF8
				addr @t1, iat_WideCharToMultiByte
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_WideCharToMultiByte
				if_arch aarch64
					mov w0, w0
				elseif_arch x86
					mov eax, eax
				end
			end
			ret
		end

	align 16
	_exit:
		do
			let a0 @ abi.arg0, t1 @ abi.t1
			frame outargs 32, align 16
				addr @t1, iat_ExitProcess
				t1 = mem64[t1]
				invoke_ind @t1 // advise:contract iat_ExitProcess
			end
			.halt:
			goto .halt
		end
	end

	region iat, align=8
	iat_start:
		emit _startup_k32_iat
		emit _startup_shell_iat
	iat_end:
	end

	region idt, align=4
	idt_start:
		emit _startup_k32_idt
		emit _startup_shell_idt
	idt_end:
	end

	region rdata, align=8
	rdata_start:
		emit _startup_k32_rdata
		emit _startup_shell_rdata
	rdata_end:
	end
end
