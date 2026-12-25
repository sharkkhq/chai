import "std/abi/win32.asm" as win
import "std/os/win32_fs.asm" as files

struct Request, layout=c
	length: u64
	protection: u64
	options: u64
	handle: i64
	offset: u64
end

contract open
	inputs abi.arg0
	outputs abi.ret0
	clobbers abi.volatile, flags
	stack_net 0
end

region text, align=16
open:
	do
		let request @ abi.s0, access @ abi.s1, mapping @ abi.s2
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let result @ abi.ret0, tmp @ abi.t0, options @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, outargs 48, align 16
			request := a0
			options = mem64[request + Request.options]
			a0 = mem64[request + Request.handle]
			tmp = -1
			if a0 == tmp then
				options ^= 32
				tmp = mem64[request + Request.offset]
				if tmp ~= 0 then
					goto .invalid
				end
			else
				if a0 <s 3 then
					goto .invalid
				end
			end
			if options ~= 1 then
				if options ~= 2 then
					goto .invalid
				end
			end
			tmp = mem64[request + Request.protection]
			if tmp == 1 then
				a2 = win.PAGE_READONLY
				access = 4
			elseif tmp == 3 then
				if options == 2 then
					a2 = win.PAGE_WRITECOPY
					access = 1
				else
					a2 = win.PAGE_READWRITE
					access = 2
				end
			else
				goto .invalid
			end
			// For files, use the existing extent; never extend a file on a failed view.
			tmp = 0
			a1 = -1
			if a0 == a1 then
				tmp = mem64[request + Request.length]
			end
			a1 = 0
			a3 := tmp
			a3 >>= 32
			if_arch aarch64
				mov x4, @tmp
				mov x5, 0
			elseif_arch x86
				mov [rsp + 32], @tmp
				mov qword [rsp + 40], 0
			end
			addr @tmp, files.iat_CreateFileMappingA
			tmp = mem64[tmp]
			invoke_ind @tmp // advise:contract files.iat_CreateFileMappingA
			if result == 0 then
				goto .done
			end
			mapping := result
			a0 := mapping
			a1 := access
			a3 = mem64[request + Request.offset]
			a2 := a3
			a2 >>= 32
			tmp = mem64[request + Request.length]
			if_arch aarch64
				mov x4, @tmp
			elseif_arch x86
				mov [rsp + 32], @tmp
			end
			addr @tmp, files.iat_MapViewOfFile
			tmp = mem64[tmp]
			invoke_ind @tmp // advise:contract files.iat_MapViewOfFile
			request := result
			a0 := mapping
			invoke files.close
			result := request
			goto .done
		.invalid:
			result = -1
		.done:
		end
		ret
	end
end
