// cli/chai_dyn.asm — Linux Dynamic ELF64 Chai Python 3.12 CLI with `ctypes` & CPython `abi3` `.so` Support
// Zero C compiler, zero linker (`ld`), pure Sapphire using `std/elf64_dyn.asm` + `std/ffi.asm`.
// Targets: `aapcs64`, `sysv_x64`.
//
// Capabilities beyond static `chai`:
//   - `dlopen`/`dlsym`/`dlclose` + 6-ABI `std/ffi.asm` -> full `ctypes` (libm, libz, libsqlite3, etc.)
//   - Exports CPython 3.12 Stable ABI (`abi3`) symbols in `.dynsym` + `.hash` so unmodified
//     `.abi3.so` / `.cpython-312-*.so` C-extensions load directly via `import myext`!

import "std/elf64_dyn.asm" as dyn
import "std/elf64_exe.asm" as elf_exe
import "std/ffi.asm" as ffi
import "std/os/io.asm" as osio
import "std/os/fs.asm" as osfs
import "std/os/proc.asm" as osproc
import "std/os/net.asm" as osnet
import "std/os/vm.asm" as osvm
import "std/os/time.asm" as ostime
import "std/crypto/random.asm" as osrand
import "chai/lib.asm" as chai
import "chai/tls_host.asm" as tlshost
import "chai/os_host.asm" as oshost
import "chai/cpyapi.asm" as cpy

BASE            = 0x400000
STDIN_FD        = 0
STDOUT_FD       = 1
STDERR_FD       = 2
INIT_HEAP_BYTES = 1048576

org BASE

// ---- String Table Offsets ----
OFF_LIBC     = s_libc - dyn_strtab
OFF_DLOPEN   = s_dlopen - dyn_strtab
OFF_DLSYM    = s_dlsym - dyn_strtab
OFF_DLCLOSE  = s_dlclose - dyn_strtab
OFF_DLERROR  = s_dlerror - dyn_strtab

OFF_NONE     = s_Py_NoneStruct - dyn_strtab
OFF_TRUE     = s_Py_TrueStruct - dyn_strtab
OFF_FALSE    = s_Py_FalseStruct - dyn_strtab
OFF_E_EXC    = s_PyExc_Exception - dyn_strtab
OFF_E_TYPE   = s_PyExc_TypeError - dyn_strtab
OFF_E_VAL    = s_PyExc_ValueError - dyn_strtab
OFF_E_KEY    = s_PyExc_KeyError - dyn_strtab
OFF_E_IDX    = s_PyExc_IndexError - dyn_strtab
OFF_E_RUN    = s_PyExc_RuntimeError - dyn_strtab
OFF_E_OVF    = s_PyExc_OverflowError - dyn_strtab
OFF_E_ZDIV   = s_PyExc_ZeroDivisionError - dyn_strtab
OFF_E_MEM    = s_PyExc_MemoryError - dyn_strtab

OFF_INCREF   = s_Py_IncRef - dyn_strtab
OFF_DECREF   = s_Py_DecRef - dyn_strtab
OFF_DEALLOC  = s_Py_Dealloc - dyn_strtab
OFF_MOD_CR2  = s_PyModule_Create2 - dyn_strtab
OFF_MOD_ADDO = s_PyModule_AddObject - dyn_strtab
OFF_MOD_ADDI = s_PyModule_AddIntConstant - dyn_strtab
OFF_MOD_ADDS = s_PyModule_AddStringConstant - dyn_strtab
OFF_MOD_DICT = s_PyModule_GetDict - dyn_strtab
OFF_LNG_FL   = s_PyLong_FromLong - dyn_strtab
OFF_LNG_FLL  = s_PyLong_FromLongLong - dyn_strtab
OFF_LNG_FSS  = s_PyLong_FromSsize_t - dyn_strtab
OFF_LNG_FUL  = s_PyLong_FromUnsignedLong - dyn_strtab
OFF_LNG_FULL = s_PyLong_FromUnsignedLongLong - dyn_strtab
OFF_LNG_AL   = s_PyLong_AsLong - dyn_strtab
OFF_LNG_ALL  = s_PyLong_AsLongLong - dyn_strtab
OFF_LNG_ASS  = s_PyLong_AsSsize_t - dyn_strtab
OFF_FLT_FD   = s_PyFloat_FromDouble - dyn_strtab
OFF_FLT_AD   = s_PyFloat_AsDouble - dyn_strtab
OFF_BOOL_FL  = s_PyBool_FromLong - dyn_strtab
OFF_UNI_FS   = s_PyUnicode_FromString - dyn_strtab
OFF_UNI_FSL  = s_PyUnicode_FromStringAndSize - dyn_strtab
OFF_UNI_UTF  = s_PyUnicode_AsUTF8 - dyn_strtab
OFF_UNI_UTFL = s_PyUnicode_AsUTF8AndSize - dyn_strtab
OFF_UNI_LEN  = s_PyUnicode_GetLength - dyn_strtab
OFF_BYT_FS   = s_PyBytes_FromString - dyn_strtab
OFF_BYT_FSL  = s_PyBytes_FromStringAndSize - dyn_strtab
OFF_BYT_AS   = s_PyBytes_AsString - dyn_strtab
OFF_BYT_SZ   = s_PyBytes_Size - dyn_strtab
OFF_TUP_NEW  = s_PyTuple_New - dyn_strtab
OFF_TUP_SZ   = s_PyTuple_Size - dyn_strtab
OFF_TUP_GET  = s_PyTuple_GetItem - dyn_strtab
OFF_TUP_SET  = s_PyTuple_SetItem - dyn_strtab
OFF_LST_NEW  = s_PyList_New - dyn_strtab
OFF_LST_SZ   = s_PyList_Size - dyn_strtab
OFF_LST_GET  = s_PyList_GetItem - dyn_strtab
OFF_LST_SET  = s_PyList_SetItem - dyn_strtab
OFF_LST_APP  = s_PyList_Append - dyn_strtab
OFF_DCT_NEW  = s_PyDict_New - dyn_strtab
OFF_DCT_SZ   = s_PyDict_Size - dyn_strtab
OFF_DCT_SET  = s_PyDict_SetItem - dyn_strtab
OFF_DCT_SETS = s_PyDict_SetItemString - dyn_strtab
OFF_DCT_GETS = s_PyDict_GetItemString - dyn_strtab
OFF_PARSE    = s_PyArg_ParseTuple - dyn_strtab
OFF_ISTRUE   = s_PyObject_IsTrue - dyn_strtab
OFF_OBJLEN   = s_PyObject_Length - dyn_strtab
OFF_GETBUF   = s_PyObject_GetBuffer - dyn_strtab
OFF_RELBUF   = s_PyBuffer_Release - dyn_strtab
OFF_ERR_SET  = s_PyErr_SetString - dyn_strtab
OFF_ERR_OCC  = s_PyErr_Occurred - dyn_strtab
OFF_ERR_CLR  = s_PyErr_Clear - dyn_strtab
OFF_MALLOC   = s_PyMem_Malloc - dyn_strtab
OFF_CALLOC   = s_PyMem_Calloc - dyn_strtab
OFF_FREE     = s_PyMem_Free - dyn_strtab
OFF_OBJ_STR  = s_PyObject_Str - dyn_strtab
OFF_OBJ_REPR = s_PyObject_Repr - dyn_strtab
OFF_GETATTRS = s_PyObject_GetAttrString - dyn_strtab
OFF_SETATTRS = s_PyObject_SetAttrString - dyn_strtab
OFF_CALLOBJ  = s_PyObject_CallObject - dyn_strtab
OFF_BUILDVAL = s_Py_BuildValue - dyn_strtab

STRTAB_SZ    = dyn_strtab_end - dyn_strtab
RELA_SZ      = dyn_rela_end - dyn_rela

emit dyn.wx_dyn(entry=_start, interp_start=interp_s, interp_end=interp_e, dyn_start=dyn_s, dyn_end=dyn_e, text_end=text_end, data_end=data_end, mem_end=mem_end, base=BASE)

interp_s:
	emit dyn.interp
interp_e:

// Total symbols: 1 (undef) + 4 (imports) + 12 (objects) + 59 (functions) = 76
align 8
dyn_hash:
	dword 1, 76
	dword 1
	dword 0, 2, 3, 4, 5, 6, 7, 8, 9, 10
	dword 11, 12, 13, 14, 15, 16, 17, 18, 19, 20
	dword 21, 22, 23, 24, 25, 26, 27, 28, 29, 30
	dword 31, 32, 33, 34, 35, 36, 37, 38, 39, 40
	dword 41, 42, 43, 44, 45, 46, 47, 48, 49, 50
	dword 51, 52, 53, 54, 55, 56, 57, 58, 59, 60
	dword 61, 62, 63, 64, 65, 66, 67, 68, 69, 70
	dword 71, 72, 73, 74, 75, 0

align 8
dyn_symtab:
	// 0..4: STN_UNDEF + dlopen/dlsym/dlclose/dlerror
	emit dyn.sym_dl_imports(off_dlopen=OFF_DLOPEN, off_dlsym=OFF_DLSYM, off_dlclose=OFF_DLCLOSE, off_dlerror=OFF_DLERROR)
	// 5..16: Exported data objects (Py_None, Py_True, Py_False, PyExc_*)
	dword OFF_NONE
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword _Py_NoneStruct, 32
	dword OFF_TRUE
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword _Py_TrueStruct, 32
	dword OFF_FALSE
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword _Py_FalseStruct, 32
	dword OFF_E_EXC
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_Exception, 8
	dword OFF_E_TYPE
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_TypeError, 8
	dword OFF_E_VAL
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_ValueError, 8
	dword OFF_E_KEY
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_KeyError, 8
	dword OFF_E_IDX
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_IndexError, 8
	dword OFF_E_RUN
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_RuntimeError, 8
	dword OFF_E_OVF
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_OverflowError, 8
	dword OFF_E_ZDIV
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_ZeroDivisionError, 8
	dword OFF_E_MEM
	byte dyn.ELF64_SYM_GLOBAL_OBJ, 0
	word 1
	qword PyExc_MemoryError, 8
	// 17..68: Exported CPython Stable ABI (abi3) functions (52 functions)
	dword OFF_INCREF
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_Py_IncRef, 0
	dword OFF_DECREF
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_Py_DecRef, 0
	dword OFF_DEALLOC
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_Py_Dealloc, 0
	dword OFF_MOD_CR2
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyModule_Create2, 0
	dword OFF_MOD_ADDO
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyModule_AddObject, 0
	dword OFF_MOD_ADDI
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyModule_AddIntConstant, 0
	dword OFF_MOD_ADDS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyModule_AddStringConstant, 0
	dword OFF_MOD_DICT
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyModule_GetDict, 0
	dword OFF_LNG_FL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyLong_FromLong, 0
	dword OFF_LNG_FLL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyLong_FromLong, 0
	dword OFF_LNG_FSS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyLong_FromLong, 0
	dword OFF_LNG_FUL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyLong_FromUnsignedLong, 0
	dword OFF_LNG_FULL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyLong_FromUnsignedLong, 0
	dword OFF_LNG_AL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyLong_AsLong, 0
	dword OFF_LNG_ALL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyLong_AsLong, 0
	dword OFF_LNG_ASS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyLong_AsLong, 0
	dword OFF_FLT_FD
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyFloat_FromDouble, 0
	dword OFF_FLT_AD
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyFloat_AsDouble, 0
	dword OFF_BOOL_FL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyBool_FromLong, 0
	dword OFF_UNI_FS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyUnicode_FromString, 0
	dword OFF_UNI_FSL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyUnicode_FromStringAndSize, 0
	dword OFF_UNI_UTF
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyUnicode_AsUTF8, 0
	dword OFF_UNI_UTFL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyUnicode_AsUTF8AndSize, 0
	dword OFF_UNI_LEN
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyUnicode_GetLength, 0
	dword OFF_BYT_FS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyBytes_FromString, 0
	dword OFF_BYT_FSL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyBytes_FromStringAndSize, 0
	dword OFF_BYT_AS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyBytes_AsString, 0
	dword OFF_BYT_SZ
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyBytes_Size, 0
	dword OFF_TUP_NEW
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyTuple_New, 0
	dword OFF_TUP_SZ
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyTuple_Size, 0
	dword OFF_TUP_GET
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyTuple_GetItem, 0
	dword OFF_TUP_SET
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyTuple_SetItem, 0
	dword OFF_LST_NEW
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyList_New, 0
	dword OFF_LST_SZ
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyList_Size, 0
	dword OFF_LST_GET
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyList_GetItem, 0
	dword OFF_LST_SET
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyList_SetItem, 0
	dword OFF_LST_APP
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyList_Append, 0
	dword OFF_DCT_NEW
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyDict_New, 0
	dword OFF_DCT_SZ
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyDict_Size, 0
	dword OFF_DCT_SET
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyDict_SetItem, 0
	dword OFF_DCT_SETS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyDict_SetItemString, 0
	dword OFF_DCT_GETS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyDict_GetItemString, 0
	dword OFF_PARSE
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyArg_ParseTuple, 0
	dword OFF_ISTRUE
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyObject_IsTrue, 0
	dword OFF_OBJLEN
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyObject_Length, 0
	dword OFF_GETBUF
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyObject_GetBuffer, 0
	dword OFF_RELBUF
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyBuffer_Release, 0
	dword OFF_ERR_SET
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyErr_SetString, 0
	dword OFF_ERR_OCC
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyErr_Occurred, 0
	dword OFF_ERR_CLR
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyErr_Clear, 0
	dword OFF_MALLOC
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyMem_Malloc, 0
	dword OFF_CALLOC
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyMem_Calloc, 0
	dword OFF_FREE
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyMem_Free, 0
	dword OFF_OBJ_STR
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyObject_Str, 0
	dword OFF_OBJ_REPR
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyObject_Repr, 0
	dword OFF_GETATTRS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyObject_GetAttrString, 0
	dword OFF_SETATTRS
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyObject_SetAttrString, 0
	dword OFF_CALLOBJ
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_PyObject_CallObject, 0
	dword OFF_BUILDVAL
	byte dyn.ELF64_SYM_GLOBAL_FUNC, 0
	word 1
	qword sym_Py_BuildValue, 0

align 8
dyn_rela:
	emit dyn.rela_dl_imports(got_dlopen=got_dlopen, got_dlsym=got_dlsym, got_dlclose=got_dlclose, got_dlerror=got_dlerror)
dyn_rela_end:

dyn_strtab:
	byte 0
s_libc:     byte "libc.so.6", 0
s_dlopen:   byte "dlopen", 0
s_dlsym:    byte "dlsym", 0
s_dlclose:  byte "dlclose", 0
s_dlerror:  byte "dlerror", 0
s_Py_NoneStruct:             byte "_Py_NoneStruct", 0
s_Py_TrueStruct:             byte "_Py_TrueStruct", 0
s_Py_FalseStruct:            byte "_Py_FalseStruct", 0
s_PyExc_Exception:           byte "PyExc_Exception", 0
s_PyExc_TypeError:           byte "PyExc_TypeError", 0
s_PyExc_ValueError:          byte "PyExc_ValueError", 0
s_PyExc_KeyError:            byte "PyExc_KeyError", 0
s_PyExc_IndexError:          byte "PyExc_IndexError", 0
s_PyExc_RuntimeError:        byte "PyExc_RuntimeError", 0
s_PyExc_OverflowError:       byte "PyExc_OverflowError", 0
s_PyExc_ZeroDivisionError:   byte "PyExc_ZeroDivisionError", 0
s_PyExc_MemoryError:         byte "PyExc_MemoryError", 0
s_Py_IncRef:                 byte "Py_IncRef", 0
s_Py_DecRef:                 byte "Py_DecRef", 0
s_Py_Dealloc:                byte "_Py_Dealloc", 0
s_PyModule_Create2:          byte "PyModule_Create2", 0
s_PyModule_AddObject:        byte "PyModule_AddObject", 0
s_PyModule_AddIntConstant:   byte "PyModule_AddIntConstant", 0
s_PyModule_AddStringConstant: byte "PyModule_AddStringConstant", 0
s_PyModule_GetDict:          byte "PyModule_GetDict", 0
s_PyLong_FromLong:           byte "PyLong_FromLong", 0
s_PyLong_FromLongLong:       byte "PyLong_FromLongLong", 0
s_PyLong_FromSsize_t:        byte "PyLong_FromSsize_t", 0
s_PyLong_FromUnsignedLong:   byte "PyLong_FromUnsignedLong", 0
s_PyLong_FromUnsignedLongLong: byte "PyLong_FromUnsignedLongLong", 0
s_PyLong_AsLong:             byte "PyLong_AsLong", 0
s_PyLong_AsLongLong:         byte "PyLong_AsLongLong", 0
s_PyLong_AsSsize_t:          byte "PyLong_AsSsize_t", 0
s_PyFloat_FromDouble:        byte "PyFloat_FromDouble", 0
s_PyFloat_AsDouble:          byte "PyFloat_AsDouble", 0
s_PyBool_FromLong:           byte "PyBool_FromLong", 0
s_PyUnicode_FromString:      byte "PyUnicode_FromString", 0
s_PyUnicode_FromStringAndSize: byte "PyUnicode_FromStringAndSize", 0
s_PyUnicode_AsUTF8:          byte "PyUnicode_AsUTF8", 0
s_PyUnicode_AsUTF8AndSize:   byte "PyUnicode_AsUTF8AndSize", 0
s_PyUnicode_GetLength:       byte "PyUnicode_GetLength", 0
s_PyBytes_FromString:        byte "PyBytes_FromString", 0
s_PyBytes_FromStringAndSize: byte "PyBytes_FromStringAndSize", 0
s_PyBytes_AsString:          byte "PyBytes_AsString", 0
s_PyBytes_Size:              byte "PyBytes_Size", 0
s_PyTuple_New:               byte "PyTuple_New", 0
s_PyTuple_Size:              byte "PyTuple_Size", 0
s_PyTuple_GetItem:           byte "PyTuple_GetItem", 0
s_PyTuple_SetItem:           byte "PyTuple_SetItem", 0
s_PyList_New:                byte "PyList_New", 0
s_PyList_Size:               byte "PyList_Size", 0
s_PyList_GetItem:            byte "PyList_GetItem", 0
s_PyList_SetItem:            byte "PyList_SetItem", 0
s_PyList_Append:             byte "PyList_Append", 0
s_PyDict_New:                byte "PyDict_New", 0
s_PyDict_Size:               byte "PyDict_Size", 0
s_PyDict_SetItem:            byte "PyDict_SetItem", 0
s_PyDict_SetItemString:      byte "PyDict_SetItemString", 0
s_PyDict_GetItemString:      byte "PyDict_GetItemString", 0
s_PyArg_ParseTuple:          byte "PyArg_ParseTuple", 0
s_PyObject_IsTrue:           byte "PyObject_IsTrue", 0
s_PyObject_Length:           byte "PyObject_Length", 0
s_PyObject_GetBuffer:        byte "PyObject_GetBuffer", 0
s_PyBuffer_Release:          byte "PyBuffer_Release", 0
s_PyErr_SetString:           byte "PyErr_SetString", 0
s_PyErr_Occurred:            byte "PyErr_Occurred", 0
s_PyErr_Clear:               byte "PyErr_Clear", 0
s_PyMem_Malloc:              byte "PyMem_Malloc", 0
s_PyMem_Calloc:              byte "PyMem_Calloc", 0
s_PyMem_Free:                byte "PyMem_Free", 0
s_PyObject_Str:              byte "PyObject_Str", 0
s_PyObject_Repr:             byte "PyObject_Repr", 0
s_PyObject_GetAttrString:    byte "PyObject_GetAttrString", 0
s_PyObject_SetAttrString:    byte "PyObject_SetAttrString", 0
s_PyObject_CallObject:       byte "PyObject_CallObject", 0
s_Py_BuildValue:             byte "Py_BuildValue", 0
dyn_strtab_end:

align 4
_start:
	emit elf_exe.start_main(entry_fn=main)

// ---- CPython ABI Thunks (shift C args + prepend &cpy_ctx as arg0) ----

align 4
sym_Py_IncRef:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_inc_ref
		end
		ret
	end
align 4
sym_Py_DecRef:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_dec_ref
		end
		ret
	end
align 4
sym_Py_Dealloc:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_dealloc
		end
		ret
	end
align 4
sym_PyModule_Create2:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_module_create2
		end
		ret
	end
align 4
sym_PyModule_AddObject:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_module_add_object
		end
		ret
	end
align 4
sym_PyModule_AddIntConstant:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_module_add_int_const
		end
		ret
	end
align 4
sym_PyModule_AddStringConstant:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_module_add_str_const
		end
		ret
	end
align 4
sym_PyModule_GetDict:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_module_get_dict
		end
		ret
	end
align 4
sym_PyLong_FromLong:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_long_from_long
		end
		ret
	end
align 4
sym_PyLong_FromUnsignedLong:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_long_from_ulong
		end
		ret
	end
align 4
sym_PyLong_AsLong:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_long_as_long
		end
		ret
	end
align 4
sym_PyFloat_FromDouble:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			if_arch aarch64
				fmov x1, d0
			elseif_arch x86
				movq rsi, xmm0
			end
			addr @a0, cpy_ctx
			invoke cpy.cpy_float_from_bits
		end
		ret
	end
align 4
sym_PyFloat_AsDouble:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_float_as_bits
			if_arch aarch64
				fmov d0, x0
			elseif_arch x86
				movq xmm0, rax
			end
		end
		ret
	end
align 4
sym_PyBool_FromLong:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_bool_from_long
		end
		ret
	end
align 4
sym_PyUnicode_FromString:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_unicode_from_str
		end
		ret
	end
align 4
sym_PyUnicode_FromStringAndSize:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_unicode_from_str_len
		end
		ret
	end
align 4
sym_PyUnicode_AsUTF8:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a1 := a0
			a2 = 0
			addr @a0, cpy_ctx
			invoke cpy.cpy_unicode_as_utf8_len
		end
		ret
	end
align 4
sym_PyUnicode_AsUTF8AndSize:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_unicode_as_utf8_len
		end
		ret
	end
align 4
sym_PyUnicode_GetLength:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_unicode_get_len
		end
		ret
	end
align 4
sym_PyBytes_FromString:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_bytes_from_str
		end
		ret
	end
align 4
sym_PyBytes_FromStringAndSize:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_bytes_from_str_len
		end
		ret
	end
align 4
sym_PyBytes_AsString:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_bytes_as_str
		end
		ret
	end
align 4
sym_PyBytes_Size:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_bytes_size
		end
		ret
	end
align 4
sym_PyTuple_New:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_tuple_new
		end
		ret
	end
align 4
sym_PyTuple_Size:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_tuple_size
		end
		ret
	end
align 4
sym_PyTuple_GetItem:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_tuple_get_item
		end
		ret
	end
align 4
sym_PyTuple_SetItem:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_tuple_set_item
		end
		ret
	end
align 4
sym_PyList_New:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_list_new
		end
		ret
	end
align 4
sym_PyList_Size:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_list_size
		end
		ret
	end
align 4
sym_PyList_GetItem:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_list_get_item
		end
		ret
	end
align 4
sym_PyList_SetItem:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_list_set_item
		end
		ret
	end
align 4
sym_PyList_Append:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_list_append
		end
		ret
	end
align 4
sym_PyDict_New:
	do
		let a0 @ abi.arg0
		frame save abi.lr, align 16
			addr @a0, cpy_ctx
			invoke cpy.cpy_dict_new
		end
		ret
	end
align 4
sym_PyDict_Size:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_dict_size
		end
		ret
	end
align 4
sym_PyDict_SetItem:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_dict_set_item
		end
		ret
	end
align 4
sym_PyDict_SetItemString:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_dict_set_item_str
		end
		ret
	end
align 4
sym_PyDict_GetItemString:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_dict_get_item_str
		end
		ret
	end
align 4
sym_PyArg_ParseTuple:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4, a5 @ abi.arg5
		frame save abi.lr, locals(outs: u64[4]), align 16
			mem64[stack + frame.outs + 0] = a2
			mem64[stack + frame.outs + 8] = a3
			mem64[stack + frame.outs + 16] = a4
			mem64[stack + frame.outs + 24] = a5
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			addr_stack @a3, frame.outs
			invoke cpy.cpy_arg_parse_tuple
		end
		ret
	end
align 4
sym_PyObject_IsTrue:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_obj_is_true
		end
		ret
	end
align 4
sym_PyObject_Length:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_obj_length
		end
		ret
	end
align 4
sym_PyObject_GetBuffer:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_obj_get_buffer
		end
		ret
	end
align 4
sym_PyBuffer_Release:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_buffer_release
		end
		ret
	end
align 4
sym_PyErr_SetString:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_err_set_str
		end
		ret
	end
align 4
sym_PyErr_Occurred:
	do
		let a0 @ abi.arg0
		frame save abi.lr, align 16
			addr @a0, cpy_ctx
			invoke cpy.cpy_err_occurred
		end
		ret
	end
align 4
sym_PyErr_Clear:
	do
		let a0 @ abi.arg0
		frame save abi.lr, align 16
			addr @a0, cpy_ctx
			invoke cpy.cpy_err_clear
		end
		ret
	end
align 4
sym_PyMem_Malloc:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_mem_malloc
		end
		ret
	end
align 4
sym_PyMem_Calloc:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_mem_calloc
		end
		ret
	end
align 4
sym_PyMem_Free:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1
		frame save abi.lr, align 16
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_mem_free
		end
		ret
	end
align 4
sym_PyObject_Str:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a1 := a0
			a2 = 0
			addr @a0, cpy_ctx
			invoke cpy.cpy_obj_str
		end
		ret
	end
align 4
sym_PyObject_Repr:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a1 := a0
			a2 = 1
			addr @a0, cpy_ctx
			invoke cpy.cpy_obj_str
		end
		ret
	end
align 4
sym_PyObject_GetAttrString:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_obj_getattr_str
		end
		ret
	end
align 4
sym_PyObject_SetAttrString:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_obj_setattr_str
		end
		ret
	end
align 4
sym_PyObject_CallObject:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_obj_call_object
		end
		ret
	end
align 4
sym_Py_BuildValue:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4, a5 @ abi.arg5
		frame save abi.lr, locals(gp: u64[5], fp: u64[4]), align 16
			mem64[stack + frame.gp + 0] = a1
			mem64[stack + frame.gp + 8] = a2
			mem64[stack + frame.gp + 16] = a3
			mem64[stack + frame.gp + 24] = a4
			mem64[stack + frame.gp + 32] = a5
			if_arch aarch64
				str d0, [sp, #frame.fp + 0]
				str d1, [sp, #frame.fp + 8]
				str d2, [sp, #frame.fp + 16]
				str d3, [sp, #frame.fp + 24]
			elseif_arch x86
				movsd [rsp + frame.fp + 0], xmm0
				movsd [rsp + frame.fp + 8], xmm1
				movsd [rsp + frame.fp + 16], xmm2
				movsd [rsp + frame.fp + 24], xmm3
			end
			a1 := a0
			addr @a0, cpy_ctx
			addr_stack @a2, frame.gp
			addr_stack @a3, frame.fp
			invoke cpy.cpy_build_value
		end
		ret
	end

// ---- CPython VM Hook ----
align 4
host_cpy_hook:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		frame save abi.lr, align 16
			a3 := a2
			a2 := a1
			a1 := a0
			addr @a0, cpy_ctx
			invoke cpy.cpy_vm_dispatch
		end
		ret
	end

// ---- Host OS + Dynamic Loader + FFI Callbacks ----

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
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, r0 @ abi.ret0
		frame save abi.lr, align 16
			a0 := a1
			a1 := a2
			invoke osvm.free
			r0 = 0
		end
		ret
	end

align 4
_write_fd:
	do
		let fd @ abi.s0, buf @ abi.s1, rem @ abi.s2
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, r0 @ abi.ret0
		frame save abi.lr, abi.s0, abi.s1, abi.s2, align 16
			fd := a0
			buf := a1
			rem := a2
			while rem >u 0 do
				a0 := fd
				a1 := buf
				a2 := rem
				invoke osio.write
				if r0 <=s 0 then
					break
				end
				buf += r0
				rem -= r0
			end
			r0 = 0
		end
		ret
	end

align 4
host_write_stdout:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			movi @a0, STDOUT_FD
			invoke _write_fd
		end
		ret
	end

align 4
host_write_stderr:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2
		frame save abi.lr, align 16
			movi @a0, STDERR_FD
			invoke _write_fd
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
host_write_file:
	do
		frame save abi.lr, align 16
			invoke osfs.write_file_all
		end
		ret
	end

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
				movi @a1, 65536
				repeat
					t0 := a1
					t0 -= flen
					if t0 >=u 4095 then
						break
					end
					a1 <<= 1
				until a1 == 0
				a0 := tmp_buf
				invoke osvm.free
				r0 = 0
				r1 = -1
				goto .done
			end
			t0 = 0
			while t0 <u flen do
				t1 = mem8[tmp_buf + t0]
				mem8[r0 + t0] = t1
				t0 += 1
			end
			t1 = 0
			mem8[r0 + flen] = t1
			path_p := r0
			movi @a1, 65536
			repeat
				t0 := a1
				t0 -= flen
				if t0 >=u 4095 then
					break
				end
				a1 <<= 1
			until a1 == 0
			a0 := tmp_buf
			invoke osvm.free
			r0 := path_p
			r1 := flen
		.done:
		end
		ret
	end

// host_os_dispatch(envp, op, args_ptr) -> i64 (includes HOP_DLOPEN/DLSYM/DLCLOSE/FFI_CALL!)
align 4
host_os_dispatch:
	do
		let envp @ abi.s0, op @ abi.s1, args @ abi.s2
		let out_p @ abi.s3, out_cap @ abi.s4, out_pos @ abi.s5
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4
		let r0 @ abi.ret0, t0 @ abi.t0, t1 @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, abi.s5, locals(walker: u8[48], ent: u8[24], gp: u64[6]), align 16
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
			elseif op == 30 then
				a0 = mem64[args + 0]
			a1 = mem64[args + 8]
			invoke osnet.set_nonblock
			elseif op == 35 then
				a0 := args
				invoke tlshost.tls_connect
			elseif op == 36 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke tlshost.tls_send
			elseif op == 37 then
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				invoke tlshost.tls_recv
			elseif op == 38 then
				a0 = mem64[args + 0]
				invoke tlshost.tls_close
			elseif op == 39 then
				a0 = mem64[args + 0]
				invoke tlshost.tls_cipher
			elseif op == 40 then
				// HOP_DLOPEN(path, flags)
				t0 = mem64[args + 0]
				mem64[stack + frame.gp + 0] = t0
				t0 = mem64[args + 8]
				mem64[stack + frame.gp + 8] = t0
				addr @a0, got_dlopen
				a0 = mem64[a0]
				addr_stack @a1, frame.gp
				a2 = 0
				a3 = 0
				invoke ffi.call_c
			elseif op == 41 then
				// HOP_DLSYM(handle, sym)
				t0 = mem64[args + 0]
				mem64[stack + frame.gp + 0] = t0
				t0 = mem64[args + 8]
				mem64[stack + frame.gp + 8] = t0
				addr @a0, got_dlsym
				a0 = mem64[a0]
				addr_stack @a1, frame.gp
				a2 = 0
				a3 = 0
				invoke ffi.call_c
			elseif op == 42 then
				// HOP_DLCLOSE(handle)
				t0 = mem64[args + 0]
				mem64[stack + frame.gp + 0] = t0
				addr @a0, got_dlclose
				a0 = mem64[a0]
				addr_stack @a1, frame.gp
				a2 = 0
				a3 = 0
				invoke ffi.call_c
			elseif op == 43 then
				// HOP_FFI_CALL(fn_ptr, gp_args, fp_args, out_fp)
				a0 = mem64[args + 0]
				a1 = mem64[args + 8]
				a2 = mem64[args + 16]
				a3 = mem64[args + 24]
				invoke ffi.call_c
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

// ---- Small String & File Utilities ----

align 4
cstr_len:
	do
		let p @ abi.arg0, r0 @ abi.ret0, t0 @ abi.t0, idx @ abi.arg1
		idx = 0
		t0 = mem8[p + idx]
		while t0 ~= 0 do
			idx += 1
			t0 = mem8[p + idx]
		end
		r0 := idx
		ret
	end

align 4
cstr_eq:
	do
		let a @ abi.arg0, b @ abi.arg1, r0 @ abi.ret0, idx @ abi.arg2, t0 @ abi.t0, t1 @ abi.t1
		idx = 0
		while idx >=u 0 do
			t0 = mem8[a + idx]
			t1 = mem8[b + idx]
			if t0 ~= t1 then
				r0 = 0
				ret
			end
			if t0 == 0 then
				r0 = 1
				ret
			end
			idx += 1
		end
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

align 4
read_all_fd:
	do
		let fd @ abi.s0, buf @ abi.s1, cap @ abi.s2, len @ abi.s3, ncap @ abi.s4
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, r0 @ abi.ret0, r1 @ abi.ret1, t0 @ abi.t0
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, align 16
			fd := a0
			movi @cap, 65536
			len = 0
			a0 := cap
			invoke osvm.alloc_rw
			if r0 == 0 then
				r0 = 0
			r1 = 0
			goto .done
			end
			buf := r0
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
				if r0 <=s 0 then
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

// ---- Main Entry ----

align 4
main:
	do
		let argc @ abi.s0, argv @ abi.s1, arg_i @ abi.s2, src_ptr @ abi.s3, src_len @ abi.s4, cur_arg @ abi.s5
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4, a5 @ abi.arg5
		let r0 @ abi.ret0, r1 @ abi.ret1, t0 @ abi.t0, t1 @ abi.t1
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, abi.s5, locals(disasm: u64, fuel: u64, max_mem: u64, from_stdin: u64, is_dash_c: u64, is_repl: u64, cli_flags: u64, cli_opt: u64, ver_cnt: u64, exit_code: u64, is_se: u64, file_path: u64, mod_name: u64, envp_p: u64, argv_start: u64, heap_ptr: u64, seed0: u64, seed1: u64, unk_ch_buf: u8[8]), align 16
			argc := a0
			argv := a1
			mem64[stack + frame.envp_p] = a2
			// Ignore SIGPIPE (CPython parity: write to closed pipe returns -EPIPE -> BrokenPipeError)
			a0 = 1
			invoke oshost.sigpipe_set
			t0 = 0
			mem64[stack + frame.disasm] = t0
			mem64[stack + frame.fuel] = t0
			mem64[stack + frame.max_mem] = t0
			mem64[stack + frame.from_stdin] = t0
			mem64[stack + frame.is_dash_c] = t0
			mem64[stack + frame.is_repl] = t0
			mem64[stack + frame.cli_flags] = t0
			mem64[stack + frame.cli_opt] = t0
			mem64[stack + frame.ver_cnt] = t0
			mem64[stack + frame.exit_code] = t0
			mem64[stack + frame.is_se] = t0
			mem64[stack + frame.file_path] = t0
			mem64[stack + frame.mod_name] = t0
			mem64[stack + frame.argv_start] = t0
			mem64[stack + frame.heap_ptr] = t0
			src_ptr = 0
			src_len = 0

			arg_i = 1
			while arg_i <u argc do
				t0 := arg_i
				t0 <<= 3
				cur_arg = mem64[argv + t0]
				t0 = mem8[cur_arg]
				if t0 ~= 45 then
					// Non-option arg -> script file path
					mem64[stack + frame.file_path] = cur_arg
					mem64[stack + frame.argv_start] = arg_i
					break
				end

				t1 = mem8[cur_arg + 1]
				if t1 == 0 then
					// Single "-" -> read from stdin
					t0 = 1
					mem64[stack + frame.from_stdin] = t0
					mem64[stack + frame.argv_start] = arg_i
					break
				end

				if t1 == 45 then
					// "--..." long option or "--"
					t0 = mem8[cur_arg + 2]
					if t0 == 0 then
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

					a0 := cur_arg
					addr @a1, s_flag_ver
					invoke cstr_eq
					if r0 ~= 0 then
						movi @a0, STDOUT_FD
						addr @a1, msg_ver1
						movi @a2, MSG_VER1_LEN
						invoke _write_fd
						r0 = 0
						goto .exit
					end

					a0 := cur_arg
					addr @a1, s_flag_help
					invoke cstr_eq
					if r0 ~= 0 then
						movi @a0, STDOUT_FD
						addr @a1, msg_help
						movi @a2, MSG_HELP_LEN
						invoke _write_fd
						r0 = 0
						goto .exit
					end

					a0 := cur_arg
					addr @a1, s_flag_disasm
					invoke cstr_eq
					if r0 ~= 0 then
						t0 = 1
						mem64[stack + frame.disasm] = t0
						arg_i += 1
						continue
					end

					a0 := cur_arg
					addr @a1, s_flag_fuel
					invoke cstr_eq
					if r0 ~= 0 then
						arg_i += 1
						if arg_i >=u argc then
							movi @a0, STDERR_FD
							addr @a1, msg_usage
							movi @a2, MSG_USAGE_LEN
							invoke _write_fd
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
							movi @a2, MSG_USAGE_LEN
							invoke _write_fd
							r0 = 2
							goto .exit
						end
						mem64[stack + frame.fuel] = r0
						arg_i += 1
						continue
					end

					a0 := cur_arg
					addr @a1, s_flag_maxmem
					invoke cstr_eq
					if r0 ~= 0 then
						arg_i += 1
						if arg_i >=u argc then
							movi @a0, STDERR_FD
							addr @a1, msg_usage
							movi @a2, MSG_USAGE_LEN
							invoke _write_fd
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
							movi @a2, MSG_USAGE_LEN
							invoke _write_fd
							r0 = 2
							goto .exit
						end
						mem64[stack + frame.max_mem] = r0
						arg_i += 1
						continue
					end

					// Unknown "--..." option
					movi @a0, STDERR_FD
					addr @a1, msg_unk_opt
					movi @a2, MSG_UNK_OPT_LEN
					invoke _write_fd
					a0 := cur_arg
					invoke cstr_len
					a2 := r0
					movi @a0, STDERR_FD
					a1 := cur_arg
					invoke _write_fd
					movi @a0, STDERR_FD
					addr @a1, s_nl
					movi @a2, 1
					invoke _write_fd
					r0 = 2
					goto .exit
				end

				// Short options: iterate j = 1.. (using src_len as j before -c)
				src_len = 1
				t0 = mem8[cur_arg + src_len]
				while t0 ~= 0 do
					if t0 == 86 then
						// 'V'
						t1 = mem64[stack + frame.ver_cnt]
						t1 += 1
						mem64[stack + frame.ver_cnt] = t1
						src_len += 1
					elseif t0 == 104 then
						// 'h'
						movi @a0, STDOUT_FD
						addr @a1, msg_help
						movi @a2, MSG_HELP_LEN
						invoke _write_fd
						r0 = 0
						goto .exit
					elseif t0 == 63 then
						// '?'
						movi @a0, STDOUT_FD
						addr @a1, msg_help
						movi @a2, MSG_HELP_LEN
						invoke _write_fd
						r0 = 0
						goto .exit
					elseif t0 == 99 then
						// 'c'
						t1 = 1
						mem64[stack + frame.is_dash_c] = t1
						t1 := src_len
						t1 += 1
						t0 = mem8[cur_arg + t1]
						if t0 ~= 0 then
							src_ptr := cur_arg
							src_ptr += t1
							t0 := arg_i
							t0 += 1
							mem64[stack + frame.argv_start] = t0
						else
							arg_i += 1
							if arg_i >=u argc then
								movi @a0, STDERR_FD
								addr @a1, msg_arg_c
								movi @a2, MSG_ARG_C_LEN
								invoke _write_fd
								r0 = 2
								goto .exit
							end
							t0 := arg_i
							t0 <<= 3
							src_ptr = mem64[argv + t0]
							t0 := arg_i
							t0 += 1
							mem64[stack + frame.argv_start] = t0
						end
						a0 := src_ptr
						invoke cstr_len
						src_len := r0
						goto .opt_done
					elseif t0 == 109 then
						// 'm'
						t1 := src_len
						t1 += 1
						t0 = mem8[cur_arg + t1]
						if t0 ~= 0 then
							t0 := cur_arg
							t0 += t1
							mem64[stack + frame.mod_name] = t0
							t0 := arg_i
							t0 += 1
							mem64[stack + frame.argv_start] = t0
						else
							arg_i += 1
							if arg_i >=u argc then
								movi @a0, STDERR_FD
								addr @a1, msg_arg_m
								movi @a2, MSG_ARG_M_LEN
								invoke _write_fd
								r0 = 2
								goto .exit
							end
							t0 := arg_i
							t0 <<= 3
							t0 = mem64[argv + t0]
							mem64[stack + frame.mod_name] = t0
							t0 := arg_i
							t0 += 1
							mem64[stack + frame.argv_start] = t0
						end
						goto .opt_done
					elseif t0 == 105 then
						// 'i'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 1
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 66 then
						// 'B'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 2
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 69 then
						// 'E'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 4
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 73 then
						// 'I' (8 | 4 | 16 | 64 = 92)
						t1 = mem64[stack + frame.cli_flags]
						movi @t0, 92
						t1 |= t0
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 115 then
						// 's'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 16
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 83 then
						// 'S'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 32
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 80 then
						// 'P'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 64
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 113 then
						// 'q'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 128
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 118 then
						// 'v'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 256
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 117 then
						// 'u'
						t1 = mem64[stack + frame.cli_flags]
						t1 |= 512
						mem64[stack + frame.cli_flags] = t1
						src_len += 1
					elseif t0 == 79 then
						// 'O'
						t1 = mem64[stack + frame.cli_opt]
						t1 += 1
						mem64[stack + frame.cli_opt] = t1
						src_len += 1
					elseif t0 == 87 then
						// 'W'
						t1 := src_len
						t1 += 1
						t0 = mem8[cur_arg + t1]
						if t0 ~= 0 then
							break
						else
							arg_i += 1
							if arg_i >=u argc then
								movi @a0, STDERR_FD
								addr @a1, msg_arg_opt
								movi @a2, MSG_ARG_OPT_LEN
								invoke _write_fd
								r0 = 2
								goto .exit
							end
							break
						end
					elseif t0 == 88 then
						// 'X'
						t1 := src_len
						t1 += 1
						t0 = mem8[cur_arg + t1]
						if t0 ~= 0 then
							break
						else
							arg_i += 1
							if arg_i >=u argc then
								movi @a0, STDERR_FD
								addr @a1, msg_arg_opt
								movi @a2, MSG_ARG_OPT_LEN
								invoke _write_fd
								r0 = 2
								goto .exit
							end
							break
						end
					else
						// Unknown short option
						t1 = 45
						mem8[stack + frame.unk_ch_buf + 0] = t1
						mem8[stack + frame.unk_ch_buf + 1] = t0
						t1 = 10
						mem8[stack + frame.unk_ch_buf + 2] = t1
						movi @a0, STDERR_FD
						addr @a1, msg_unk_opt
						movi @a2, MSG_UNK_OPT_LEN
						invoke _write_fd
						movi @a0, STDERR_FD
						addr_stack @a1, frame.unk_ch_buf
						movi @a2, 3
						invoke _write_fd
						r0 = 2
						goto .exit
					end
					t0 = mem8[cur_arg + src_len]
				end

				t0 = mem64[stack + frame.ver_cnt]
				if t0 ~= 0 then
					if t0 >=u 2 then
						movi @a0, STDOUT_FD
						addr @a1, msg_ver2
						movi @a2, MSG_VER2_LEN
						invoke _write_fd
					else
						movi @a0, STDOUT_FD
						addr @a1, msg_ver1
						movi @a2, MSG_VER1_LEN
						invoke _write_fd
					end
					r0 = 0
					goto .exit
				end

				arg_i += 1
			end

		.opt_done:
			// Load source from stdin/file or detect interactive REPL
			t0 = mem64[stack + frame.is_dash_c]
			if t0 == 0 then
				src_len = 0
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
						src_ptr := r0
						src_len := r1
					else
						t0 = mem64[stack + frame.file_path]
						if t0 ~= 0 then
							a0 := t0
							invoke osfs.open_ro
							if r0 <s 0 then
								movi @a0, STDERR_FD
								addr @a1, msg_open_err
								movi @a2, MSG_OPEN_ERR_LEN
								invoke _write_fd
								r0 = 1
								goto .exit
							end
							arg_i := r0
							a0 := arg_i
							invoke read_all_fd
							src_ptr := r0
							src_len := r1
							a0 := arg_i
							invoke osfs.close
							if src_ptr == 0 then
								r0 = 1
								goto .exit
							end
						else
							// No -c / -m / script / -: -i or TTY -> REPL, piped -> eval stdin
							t0 = mem64[stack + frame.cli_flags]
							t0 &= 1
							if t0 ~= 0 then
								t0 = 1
								mem64[stack + frame.is_repl] = t0
							else
								movi @a0, STDIN_FD
								invoke osio.isatty
								if r0 ~= 0 then
									t0 = 1
									mem64[stack + frame.is_repl] = t0
								else
									movi @a0, STDIN_FD
									invoke read_all_fd
									if r0 == 0 then
										r0 = 1
										goto .exit
									end
									src_ptr := r0
									src_len := r1
								end
							end
						end
					end
				end
			end

			movi @a0, INIT_HEAP_BYTES
			invoke osvm.alloc_rw
			if r0 == 0 then
				r0 = 1
				goto .exit
			end
			mem64[stack + frame.heap_ptr] = r0

			addr @a0, cli_vm
			a1 = mem64[stack + frame.heap_ptr]
			movi @a2, INIT_HEAP_BYTES
			invoke chai.chai_init
			if r0 ~= 0 then
				r0 = 1
				goto .exit
			end

			// Initialize CPython abi3 bridge state & wire hooks
			addr @a0, cpy_ctx
			addr @a1, cli_vm
			addr @a2, _Py_NoneStruct
			addr @a3, _Py_TrueStruct
			addr @a4, _Py_FalseStruct
			addr @a5, exc_tags
			invoke cpy.cpy_init

			addr @a0, cli_vm
			addr @a1, host_alloc_pages
			addr @a2, host_free_pages
			invoke chai.chai_set_page_hooks
			addr @a0, cli_vm
			addr @a1, host_write_stdout
			addr @a2, host_write_stderr
			invoke chai.chai_set_write_hooks
			addr @a0, cli_vm
			addr @a1, host_now_ms
			addr @a2, host_mono_ns
			invoke chai.chai_set_time_hooks
			addr @a0, cli_vm
			addr @a1, host_read_file
			invoke chai.chai_set_read_file_hook
			addr @a0, cli_vm
			addr @a1, host_write_file
			invoke chai.chai_set_write_file_hook
			addr @a0, cli_vm
			a1 = mem64[stack + frame.envp_p]
			invoke chai.chai_set_host_ctx
			addr @a0, cli_vm
			addr @a1, host_os_dispatch
			invoke chai.chai_set_host_ops_hook
			addr @a0, cli_vm
			addr @a1, host_cpy_hook
			invoke chai.chai_set_cpy_load_hook
			addr @a0, cli_vm
			addr @a1, host_jit_alloc
			addr @a2, host_jit_write_begin
			addr @a3, host_jit_seal
			addr @a4, host_jit_free
			invoke chai.chai_set_jit_hooks

			if argc >u 0 then
				a0 = mem64[argv + 0]
				if a0 ~= 0 then
					invoke cstr_len
					a2 := r0
					a1 = mem64[argv + 0]
					addr @a0, cli_vm
					invoke chai.chai_set_executable
				end
			end

			// Apply CLI flags & optimization level BEFORE env / sys.path population
			addr @a0, cli_vm
			a1 = mem64[stack + frame.cli_flags]
			a2 = mem64[stack + frame.cli_opt]
			invoke chai.chai_set_cli_flags

			// Populate sys.argv
			t0 = mem64[stack + frame.is_dash_c]
			if t0 ~= 0 then
				addr @a0, cli_vm
				addr @a1, s_flag_c
				movi @a2, 2
				invoke chai.chai_push_argv
				arg_i = mem64[stack + frame.argv_start]
				if arg_i >u 0 then
					while arg_i <u argc do
						t0 := arg_i
						t0 <<= 3
						a0 = mem64[argv + t0]
						invoke cstr_len
						a2 := r0
						t0 := arg_i
						t0 <<= 3
						a1 = mem64[argv + t0]
						addr @a0, cli_vm
						invoke chai.chai_push_argv
						arg_i += 1
					end
				end
			else
				t0 = mem64[stack + frame.mod_name]
				if t0 ~= 0 then
					a0 := t0
					invoke cstr_len
					a2 := r0
					a1 = mem64[stack + frame.mod_name]
					addr @a0, cli_vm
					invoke chai.chai_push_argv
					arg_i = mem64[stack + frame.argv_start]
					if arg_i >u 0 then
						while arg_i <u argc do
							t0 := arg_i
							t0 <<= 3
							a0 = mem64[argv + t0]
							invoke cstr_len
							a2 := r0
							t0 := arg_i
							t0 <<= 3
							a1 = mem64[argv + t0]
							addr @a0, cli_vm
							invoke chai.chai_push_argv
							arg_i += 1
						end
					end
				else
					arg_i = mem64[stack + frame.argv_start]
					if arg_i >u 0 then
						while arg_i <u argc do
							t0 := arg_i
							t0 <<= 3
							a0 = mem64[argv + t0]
							invoke cstr_len
							a2 := r0
							t0 := arg_i
							t0 <<= 3
							a1 = mem64[argv + t0]
							addr @a0, cli_vm
							invoke chai.chai_push_argv
							arg_i += 1
						end
					else
						addr @a0, cli_vm
						addr @a1, s_empty
						a2 = 0
						invoke chai.chai_push_argv
					end
				end
			end

			// Prepend script parent directory to sys.path[0]
			cur_arg = mem64[stack + frame.file_path]
			if cur_arg ~= 0 then
				a0 := cur_arg
				invoke cstr_len
				arg_i := r0
				while arg_i >u 0 do
					t0 := arg_i
					t0 -= 1
					t1 = mem8[cur_arg + t0]
					if t1 == 47 then
						break
					end
					if t1 == 92 then
						break
					end
					arg_i -= 1
				end
				if arg_i >u 0 then
					arg_i -= 1
					if arg_i == 0 then
						arg_i = 1
					end
					addr @a0, cli_vm
					a1 := cur_arg
					a2 := arg_i
					invoke chai.chai_prepend_sys_path
				else
					addr @a0, cli_vm
					addr @a1, s_dot
					movi @a2, 1
					invoke chai.chai_prepend_sys_path
				end
			end

			arg_i = mem64[stack + frame.envp_p]
			while arg_i ~= 0 do
				a0 = mem64[arg_i]
				if a0 == 0 then
					break
				end
				invoke cstr_len
				a2 := r0
				a1 = mem64[arg_i]
				addr @a0, cli_vm
				invoke chai.chai_set_env_entry
				arg_i += 8
			end

			addr_stack @a0, frame.seed0
			movi @a1, 16
			invoke osrand.fill_bytes
			if r0 >=s 0 then
				addr @a0, cli_vm
				a1 = mem64[stack + frame.seed0]
				a2 = mem64[stack + frame.seed1]
				invoke chai.chai_set_hash_seed
			end

			t0 = mem64[stack + frame.max_mem]
			if t0 ~= 0 then
				addr @a0, cli_vm
				a1 := t0
				invoke chai.chai_set_max_memory
			end

			t0 = mem64[stack + frame.fuel]
			if t0 ~= 0 then
				addr @a0, cli_vm
				a1 := t0
				invoke chai.chai_set_fuel
			end

			t0 = mem64[stack + frame.is_repl]
			if t0 ~= 0 then
				addr @a0, cli_vm
				a1 = mem64[stack + frame.cli_flags]
				a1 >>= 7
				a1 &= 1
				invoke chai.chai_run_repl
				mem64[stack + frame.exit_code] = r0
			else
				t0 = mem64[stack + frame.mod_name]
				if t0 ~= 0 then
					a0 := t0
					invoke cstr_len
					a2 := r0
					a1 = mem64[stack + frame.mod_name]
					addr @a0, cli_vm
					invoke chai.chai_run_module
					arg_i := r0
				else
					addr @a0, cli_vm
					a1 := src_ptr
					a2 := src_len
					a3 = mem64[stack + frame.disasm]
					invoke chai.chai_eval
					arg_i := r1
				end

				if arg_i ~= 0 then
					addr @a0, cli_vm
					invoke chai.chai_get_exit_code
					if r1 ~= 0 then
						mem64[stack + frame.exit_code] = r0
						t0 = 1
						mem64[stack + frame.is_se] = t0
					else
						addr @a0, cli_vm
						addr @a1, cli_err_buf
						movi @a2, 4096
						invoke chai.chai_format_exception
						if r0 >u 0 then
							a2 := r0
							movi @a0, STDERR_FD
							addr @a1, cli_err_buf
							invoke _write_fd
						end
						t0 = 1
						mem64[stack + frame.exit_code] = t0
					end
				end

				// -i: enter interactive REPL after script/-c/-m (unless SystemExit)
				t0 = mem64[stack + frame.is_se]
				if t0 == 0 then
					t1 = mem64[stack + frame.cli_flags]
					t1 &= 1
					if t1 ~= 0 then
						addr @a0, cli_vm
						movi @a1, 1
						invoke chai.chai_run_repl
						mem64[stack + frame.exit_code] = r0
					end
				end
			end

			addr @a0, cli_vm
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
emit cpy.text
emit ffi.text
emit osio.text
emit osfs.text
emit osproc.text
emit osnet.text
emit osvm.text
emit osvm.text_jit
emit ostime.text
emit osrand.text
emit tlshost.text
emit oshost.text

MSG_VER1_LEN     = msg_ver1_end - msg_ver1
MSG_VER2_LEN     = msg_ver2_end - msg_ver2
MSG_HELP_LEN     = msg_help_end - msg_help
MSG_USAGE_LEN    = msg_usage_end - msg_usage
MSG_OPEN_ERR_LEN = msg_open_err_end - msg_open_err
MSG_UNK_OPT_LEN  = msg_unk_opt_end - msg_unk_opt
MSG_ARG_C_LEN    = msg_arg_c_end - msg_arg_c
MSG_ARG_M_LEN    = msg_arg_m_end - msg_arg_m
MSG_ARG_OPT_LEN  = msg_arg_opt_end - msg_arg_opt

align 8
s_flag_ver:    byte "--version", 0
s_flag_help:   byte "--help", 0
s_flag_disasm: byte "--disasm", 0
s_flag_fuel:   byte "--fuel", 0
s_flag_maxmem: byte "--max-memory", 0
s_flag_c:      byte "-c", 0
s_flag_m:      byte "-m", 0
s_empty:       byte 0
s_dot:         byte ".", 0
s_nl:          byte 10, 0
msg_ver1:      byte "Python 3.12.0 (Chai)", 10
msg_ver1_end:  byte 0
msg_ver2:      byte "Python 3.12.0 (Chai 0.4.0, Sapphire native JIT)", 10
msg_ver2_end:  byte 0
msg_help:
	byte "usage: chai [option] ... [-c cmd | -m mod | file | -] [arg] ...", 10
	byte "Options:", 10
	byte "-B     : don't write .pyc files on import", 10
	byte "-c cmd : program passed in as string (terminates option list)", 10
	byte "-E     : ignore PYTHON* environment variables", 10
	byte "-h     : print this help message and exit (also -? or --help)", 10
	byte "-i     : inspect interactively after running script", 10
	byte "-I     : isolate Python from the user's environment (implies -E, -P and -s)", 10
	byte "-m mod : run library module as a script (terminates option list)", 10
	byte "-O     : remove assert and __debug__-dependent statements", 10
	byte "-P     : don't prepend a potentially unsafe path to sys.path", 10
	byte "-q     : don't print version and copyright messages on interactive startup", 10
	byte "-s     : don't add user site directory to sys.path", 10
	byte "-S     : don't imply 'import site' on initialization", 10
	byte "-u     : force the stdout and stderr streams to be unbuffered", 10
	byte "-v     : verbose", 10
	byte "-V     : print the Python version number and exit (also --version)", 10
	byte "-W arg : warning control", 10
	byte "-X opt : set implementation-specific option", 10
	byte "--disasm         : print bytecode disassembly", 10
	byte "--fuel N         : limit VM execution steps", 10
	byte "--max-memory N   : limit VM heap memory in bytes", 10
msg_help_end:  byte 0
msg_usage:     byte "usage: chai [option] ... [-c cmd | -m mod | file | -] [arg] ...", 10
msg_usage_end: byte 0
msg_open_err:  byte "chai: can't open file", 10
msg_open_err_end: byte 0
msg_unk_opt:   byte "Unknown option: "
msg_unk_opt_end: byte 0
msg_arg_c:     byte "Argument expected for the -c option", 10
msg_arg_c_end: byte 0
msg_arg_m:     byte "Argument expected for the -m option", 10
msg_arg_m_end: byte 0
msg_arg_opt:   byte "Argument expected for option", 10
msg_arg_opt_end: byte 0
emit chai.rodata
emit tlshost.rodata
emit oshost.rodata
emit cpy.rodata

align 0x10000
text_end:

// ---- RW Initialized Data (.dynamic, .got, PyExc_* pointers) ----
dyn_s:
	emit dyn.dynamic_libc(needed_off=OFF_LIBC, hash_addr=dyn_hash, strtab_addr=dyn_strtab, strtab_sz=STRTAB_SZ, symtab_addr=dyn_symtab, rela_addr=dyn_rela, rela_sz=RELA_SZ)
dyn_e:

align 8
got_dlopen:  qword 0
got_dlsym:   qword 0
got_dlclose: qword 0
got_dlerror: qword 0

// Exported CPython PyExc_* global pointer variables (extern PyObject *PyExc_TypeError;)
align 8
PyExc_Exception:          qword exc_tags + 0
PyExc_TypeError:          qword exc_tags + 32
PyExc_ValueError:         qword exc_tags + 64
PyExc_KeyError:           qword exc_tags + 96
PyExc_IndexError:         qword exc_tags + 128
PyExc_RuntimeError:       qword exc_tags + 160
PyExc_OverflowError:      qword exc_tags + 192
PyExc_ZeroDivisionError:  qword exc_tags + 224
PyExc_MemoryError:        qword exc_tags + 256

data_end:

// ---- Zero-filled BSS ----
region bss, nobits
	align 16
	cli_vm:           reserve u8[chai.CHAI_VM_SIZE]
	cli_err_buf:      reserve u8[4096]
	cpy_ctx:          reserve u8[1024]
	_Py_NoneStruct:   reserve u8[32]
	_Py_TrueStruct:   reserve u8[32]
	_Py_FalseStruct:  reserve u8[32]
	exc_tags:         reserve u8[320]
mem_end:
end
emit bss
