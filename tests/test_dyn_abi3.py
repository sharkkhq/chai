#!/usr/bin/env python3
"""Differential tests for Chai dynamic binary (ctypes + CPython Stable ABI abi3 .so)."""
import os
import shutil
import subprocess
import sys
import tempfile

CHAI_DYN = sys.argv[1] if len(sys.argv) > 1 else "./build/chai_dyn_a64"

EXT_C = r"""
#include <stdint.h>
#include <stddef.h>
#include <string.h>

typedef struct _object { int64_t ob_refcnt; void *ob_type; } PyObject;
typedef int64_t Py_ssize_t;
typedef PyObject *(*PyCFunction)(PyObject *, PyObject *);
typedef struct { const char *ml_name; PyCFunction ml_meth; int ml_flags; const char *ml_doc; } PyMethodDef;
typedef struct { PyObject ob_base; PyObject *(*m_init)(void); Py_ssize_t m_index; PyObject *m_copy; } PyModuleDef_Base;
typedef struct {
    PyModuleDef_Base m_base; const char *m_name; const char *m_doc; Py_ssize_t m_size;
    PyMethodDef *m_methods; void *m_slots; void *m_traverse; void *m_clear; void *m_free;
} PyModuleDef;
typedef struct {
    void *buf; PyObject *obj; Py_ssize_t len; Py_ssize_t itemsize; int readonly; int ndim;
    char *format; Py_ssize_t *shape; Py_ssize_t *strides; Py_ssize_t *suboffsets; void *internal;
} Py_buffer;

#define METH_VARARGS 0x0001
#define METH_NOARGS  0x0004
#define METH_O       0x0008
#define PYTHON_ABI_VERSION 1013

extern PyObject *PyExc_ValueError;
extern void Py_DecRef(PyObject *);
extern PyObject *PyModule_Create2(PyModuleDef *, int);
extern int PyModule_AddIntConstant(PyObject *, const char *, long);
extern int PyModule_AddStringConstant(PyObject *, const char *, const char *);
extern PyObject *PyLong_FromLong(long);
extern PyObject *PyFloat_FromDouble(double);
extern PyObject *PyBool_FromLong(long);
extern PyObject *PyUnicode_FromString(const char *);
extern const char *PyUnicode_AsUTF8(PyObject *);
extern PyObject *PyBytes_FromStringAndSize(const char *, Py_ssize_t);
extern PyObject *PyList_New(Py_ssize_t);
extern int PyList_Append(PyObject *, PyObject *);
extern PyObject *PyDict_New(void);
extern int PyDict_SetItemString(PyObject *, const char *, PyObject *);
extern int PyArg_ParseTuple(PyObject *, const char *, ...);
extern int PyObject_GetBuffer(PyObject *, Py_buffer *, int);
extern void PyBuffer_Release(Py_buffer *);
extern void PyErr_SetString(PyObject *, const char *);
extern PyObject *PyObject_Str(PyObject *);
extern PyObject *PyObject_GetAttrString(PyObject *, const char *);
extern int PyObject_SetAttrString(PyObject *, const char *, PyObject *);
extern PyObject *PyObject_CallObject(PyObject *, PyObject *);
extern PyObject *Py_BuildValue(const char *, ...);
extern long PyLong_AsLong(PyObject *);

static PyObject *ext_add(PyObject *self, PyObject *args) {
    long a = 0, b = 0;
    if (!PyArg_ParseTuple(args, "ll", &a, &b)) return NULL;
    return PyLong_FromLong(a + b);
}
static PyObject *ext_hyp(PyObject *self, PyObject *args) {
    double a = 0.0, b = 0.0;
    if (!PyArg_ParseTuple(args, "dd", &a, &b)) return NULL;
    return PyFloat_FromDouble(a * a + b * b);
}
static PyObject *ext_greet(PyObject *self, PyObject *arg) {
    const char *s = PyUnicode_AsUTF8(arg);
    if (!s) return NULL;
    char buf[128]; size_t n = strlen(s); if (n > 100) n = 100;
    memcpy(buf, "Hello, ", 7); memcpy(buf + 7, s, n); buf[7 + n] = '!'; buf[8 + n] = 0;
    return PyUnicode_FromString(buf);
}
static PyObject *ext_stress_pins(PyObject *self, PyObject *noargs) {
    // Allocate > 1000 pinned PyObjects to exercise multi-chunk non-moving CpyState slab!
    PyObject *lst = PyList_New(0);
    for (long i = 0; i < 1200; i++) {
        PyObject *v = PyLong_FromLong(i * 3);
        PyList_Append(lst, v);
        Py_DecRef(v);
    }
    return lst;
}
static PyObject *ext_xor_bytes(PyObject *self, PyObject *args) {
    PyObject *obj = NULL; int key = 0;
    if (!PyArg_ParseTuple(args, "Oi", &obj, &key)) return NULL;
    Py_buffer view;
    if (PyObject_GetBuffer(obj, &view, 0) < 0) return NULL;
    unsigned char out[256];
    Py_ssize_t n = view.len < 256 ? view.len : 256;
    const unsigned char *in = (const unsigned char *)view.buf;
    for (Py_ssize_t i = 0; i < n; i++) out[i] = in[i] ^ (unsigned char)key;
    PyBuffer_Release(&view);
    return PyBytes_FromStringAndSize((const char *)out, n);
}
static PyObject *ext_fail(PyObject *self, PyObject *noargs) {
    PyErr_SetString(PyExc_ValueError, "boom from C abi3");
    return NULL;
}
static PyObject *ext_call_and_mutate(PyObject *self, PyObject *args) {
    PyObject *fn = NULL, *obj = NULL;
    if (!PyArg_ParseTuple(args, "OO", &fn, &obj)) return NULL;
    PyObject *x = PyObject_GetAttrString(obj, "x");
    if (!x) return NULL;
    long xv = PyLong_AsLong(x);
    Py_DecRef(x);
    PyObject *call_args = Py_BuildValue("(l)", xv + 10);
    PyObject *res = PyObject_CallObject(fn, call_args);
    Py_DecRef(call_args);
    if (!res) return NULL;
    PyObject_SetAttrString(obj, "y", res);
    PyObject *s = PyObject_Str(res);
    Py_DecRef(res);
    const char *cs = PyUnicode_AsUTF8(s);
    PyObject *out = Py_BuildValue("(isd)", (int)xv, cs, 2.5);
    Py_DecRef(s);
    return out;
}

static PyMethodDef ext_methods[] = {
    {"add", ext_add, METH_VARARGS, ""},
    {"hyp", ext_hyp, METH_VARARGS, ""},
    {"greet", ext_greet, METH_O, ""},
    {"stress_pins", ext_stress_pins, METH_NOARGS, ""},
    {"xor_bytes", ext_xor_bytes, METH_VARARGS, ""},
    {"fail", ext_fail, METH_NOARGS, ""},
    {"call_and_mutate", ext_call_and_mutate, METH_VARARGS, ""},
    {NULL, NULL, 0, NULL}
};
static PyModuleDef ext_module = {
    {{1, NULL}, NULL, 0, NULL}, "chaitest_ext", "Chai abi3 test", -1, ext_methods,
    NULL, NULL, NULL, NULL
};
PyObject *PyInit_chaitest_ext(void) {
    PyObject *m = PyModule_Create2(&ext_module, PYTHON_ABI_VERSION);
    if (!m) return NULL;
    PyModule_AddIntConstant(m, "MAGIC", 42);
    PyModule_AddStringConstant(m, "ENGINE", "abi3");
    return m;
}
"""

TEST_PY = r"""
import sys, ctypes

# 1. ctypes on real system shared libraries (libm, libz, libsqlite3)
libm = ctypes.CDLL("libm.so.6")
libm.cos.argtypes = [ctypes.c_double]
libm.cos.restype = ctypes.c_double
libm.pow.argtypes = [ctypes.c_double, ctypes.c_double]
libm.pow.restype = ctypes.c_double
print("libm:", libm.cos(0.0), libm.pow(2.0, 10.0))

libz = ctypes.CDLL("libz.so.1")
libz.zlibVersion.restype = ctypes.c_char_p
libz.crc32.argtypes = [ctypes.c_ulong, ctypes.c_char_p, ctypes.c_uint]
libz.crc32.restype = ctypes.c_ulong
print("libz:", libz.zlibVersion().decode("ascii")[:3], hex(libz.crc32(0, b"chai", 4)))

sq = ctypes.CDLL("libsqlite3.so.0")
sq.sqlite3_libversion.restype = ctypes.c_char_p
sq.sqlite3_open.argtypes = [ctypes.c_char_p, ctypes.c_void_p]
sq.sqlite3_open.restype = ctypes.c_int
sq.sqlite3_exec.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p]
sq.sqlite3_exec.restype = ctypes.c_int
sq.sqlite3_changes.argtypes = [ctypes.c_void_p]
sq.sqlite3_changes.restype = ctypes.c_int
sq.sqlite3_close.argtypes = [ctypes.c_void_p]
sq.sqlite3_close.restype = ctypes.c_int
db = ctypes.c_void_p(0)
r1 = sq.sqlite3_open(b":memory:", ctypes.byref(db))
r2 = sq.sqlite3_exec(db.value, b"CREATE TABLE t(x INT); INSERT INTO t VALUES (1),(2),(3);", None, None, None)
ch = sq.sqlite3_changes(db.value)
r3 = sq.sqlite3_close(db.value)
print("sqlite3:", sq.sqlite3_libversion().decode("ascii")[:3], r1, r2, ch, r3)

# 2. CPython Stable ABI (abi3) native .so extension
sys.path.insert(0, sys.argv[1])
import chaitest_ext as ext
print("ext_const:", ext.MAGIC, ext.ENGINE)
print("ext_ops:", ext.add(19, 23), ext.hyp(3.0, 4.0), ext.greet("Chai"))
xs = ext.stress_pins()
print("ext_pins:", len(xs), xs[0], xs[-1])
enc = ext.xor_bytes(b"ChaiPython312", 0x5A)
print("ext_buf:", ext.xor_bytes(enc, 0x5A))
try:
    ext.fail()
except ValueError as e:
    print("ext_exc:", str(e))
class Box:
    def __init__(self, x): self.x = x; self.y = 0
bx = Box(7)
tup = ext.call_and_mutate(lambda v: v * 3, bx)
print("ext_cb:", tup, bx.y)
"""

def main():
    td = tempfile.mkdtemp(prefix="chai_abi3_")
    try:
        c_path = os.path.join(td, "chaitest_ext.c")
        so_path = os.path.join(td, "chaitest_ext.abi3.so")
        py_path = os.path.join(td, "run.py")
        open(c_path, "w").write(EXT_C)
        open(py_path, "w").write(TEST_PY)
        subprocess.run(["gcc", "-shared", "-fPIC", "-O2", "-o", so_path, c_path], check=True)

        r_py = subprocess.run([sys.executable, py_path, td], capture_output=True, text=True, check=True)
        r_ch = subprocess.run([CHAI_DYN, py_path, td], capture_output=True, text=True, check=True)
        if r_py.stdout != r_ch.stdout:
            print("MISMATCH!")
            print("CPython:\n", r_py.stdout)
            print("Chai:\n", r_ch.stdout)
            sys.exit(1)
        print(f"PASS [ctypes + CPython abi3 .so ({CHAI_DYN})]: exact match with CPython 3.12!")
    finally:
        shutil.rmtree(td, ignore_errors=True)

if __name__ == "__main__":
    main()
