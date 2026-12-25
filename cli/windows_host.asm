import "std/pe64_exe.asm" as exe
import "std/abi/pe64.asm" as pe
import "std/os/io.asm" as osio
import "std/os/net.asm" as osnet
import "std/os/proc.asm" as osproc
import "std/os/fs.asm" as osfs
import "std/os/vm.asm" as osvm
import "std/os/time.asm" as ostime
import "std/crypto/random.asm" as osrand
import "windows_start.asm" as startup
import "windows_os.asm" as winops
import "windows_process.asm" as child

region header(entry_fn, memory_end)
	emit exe.headers(machine=pe.PE_HOST_MACHINE, entry=startup._start, text_start=0x1000, text_end=iat_start, rdata_start=iat_start, rdata_end=data_start, data_start=data_start, data_vsize=memory_end-data_start, data_raw_size=0, import_rva=idt_start, import_size=idt_end-idt_start, iat_rva=iat_start, iat_size=iat_end-iat_start, stack_reserve=0x1000000, stack_commit=0x1000000, resource_rva=resources, resource_size=resources_end-resources)
	emit startup.start(entry_fn=entry_fn)
end

region footer, align=16
	emit osnet.text
	emit osproc.text
	emit osio.text
	emit osfs.text
	emit osvm.text
	emit osvm.text_jit
	emit ostime.text
	emit osrand.text
	emit winops.text
	emit child.text

align 4096
iat_start:
	emit child.kernel_iat
	emit winops.kernel_iat
	emit startup.iat
	emit osio.iat
	emit osfs.iat
	emit osvm.iat
	emit ostime.iat
	emit osrand.iat
	emit osnet.iat
	emit osproc.iat
iat_end:
idt_start:
	emit osio.idt
	emit osfs.idt
	emit osvm.idt
	emit ostime.idt
	emit osrand.idt
	emit osnet.idt
	emit osproc.idt
	emit child.kernel_idt
	emit winops.kernel_idt
	emit startup.idt
	fill 20, 0
idt_end:
	emit child.kernel_rdata
	emit winops.kernel_rdata
	emit startup.rdata
	emit osio.rdata
	emit osfs.rdata
	emit osvm.rdata
	emit ostime.rdata
	emit osrand.rdata
	emit osnet.rdata
	emit osproc.rdata

	// RT_MANIFEST / process manifest / en-US. Match UTF-8 argv to Win32 A APIs.
	align 4
resources:
	dword 0, 0, 0, 0x10000, 24, 0x80000000 | (manifest_name-resources)
manifest_name:
	dword 0, 0, 0, 0x10000, 1, 0x80000000 | (manifest_language-resources)
manifest_language:
	dword 0, 0, 0, 0x10000, 0x409, manifest_data-resources
manifest_data:
	dword manifest_xml, resources_end-manifest_xml, 0, 0
manifest_xml:
	byte "<assembly manifestVersion=\"1.0\" xmlns=\"urn:schemas-microsoft-com:asm.v1\">"
	byte "<application xmlns=\"urn:schemas-microsoft-com:asm.v3\"><windowsSettings>"
	byte "<activeCodePage xmlns=\"http://schemas.microsoft.com/SMI/2019/WindowsSettings\">UTF-8</activeCodePage>"
	byte "</windowsSettings></application></assembly>"
resources_end:
	align 4096
data_start:
	emit child.data
end
