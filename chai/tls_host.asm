// chai/tls_host.asm — Portable Cross-OS TLS 1.3 + HTTPS Host Bridge for Chai CLI
// Targets: sysv_x64, aapcs64, darwin_a64 (and Win64-safe 1-arg tls_connect ABI).
// Emits 0 bytes on import. Regions: rodata, text.
//
// Public API (6-ABI friendly: tls_connect takes a pointer to 6 u64 slots):
//   tls_connect(args_ptr: *const u64) -> i64   handle (>0), or -1 generic error, -2 cert verify error
//       args[0] = fd (i64), args[1] = host_ptr, args[2] = host_len,
//       args[3] = ca_pem_ptr, args[4] = ca_pem_len, args[5] = verify_flags (u32)
//   tls_send(handle: u64, data: *const u8, len: usize) -> i64
//   tls_recv(handle: u64, out: *u8, out_cap: usize) -> i64
//   tls_close(handle: u64) -> i64 (always 0)
//   tls_cipher(handle: u64) -> u64 (TLS 1.3 cipher suite id, or 0 on null handle)
//
// Dependencies: std/net/tls13.asm, std/net/https.asm, std/parse/pem.asm,
//               std/os/vm.asm, std/os/time.asm, std/crypto/random.asm.
// NOTE: sha256/sha512/codec regions are deliberately NOT emitted here because
//       chai/lib.asm already emits them into the CLI image.

module_version 1, 0, 0

import "std/net/tls13.asm" as tls
import "std/net/https.asm" as https
import "std/parse/pem.asm" as pem
import "std/os/vm.asm" as osvm
import "std/os/time.asm" as ostime
import "std/crypto/random.asm" as osrand
import "std/net/tls13_record.asm" as rec
import "std/parse/asn1.asm" as asn1
import "std/crypto/fe25519.asm" as fe
import "std/crypto/aes_gcm.asm" as aes
import "std/crypto/chacha20_poly1305.asm" as cc
import "std/crypto/x25519.asm" as x25519
import "std/crypto/p256.asm" as p256
import "std/crypto/p384.asm" as p384
import "std/crypto/ed25519.asm" as ed25519
import "std/crypto/rsa_verify.asm" as rsa
import "std/crypto/x509.asm" as x509
import "std/crypto/csprng.asm" as csprng

if_arch x86
	bits 64
end

// ============================================================================
// Caller-owned Connection Wrapper (page-aligned allocation via osvm.alloc_rw)
// ============================================================================

struct TlsWrap, layout=c
	fd:        i64               // +0    connected TCP socket fd
	recv_pos:  u64               // +8    read cursor into recv_buf
	recv_len:  u64               // +16   valid bytes in recv_buf
	alloc_sz:  u64               // +24   page-rounded allocation size (passed to osvm.free)
	cfg:       tls.Tls13ClientCfg // +32  64 bytes
	seed32:    u8[32]            // +96   CSPRNG seed for client_init
	host_buf:  u8[256]           // +128  NUL-terminated SNI hostname copy
	conn:      tls.Tls13Conn     // +384  33920 bytes
	rec_buf:   u8[36864]         // +34304 https handshake/send/recv/close scratch
	recv_buf:  u8[16384]         // +71168 decrypted application plaintext buffer
end
assert TlsWrap.SIZE == 87552
assert TlsWrap.fd == 0
assert TlsWrap.recv_pos == 8
assert TlsWrap.recv_len == 16
assert TlsWrap.alloc_sz == 24
assert TlsWrap.cfg == 32
assert TlsWrap.seed32 == 96
assert TlsWrap.host_buf == 128
assert TlsWrap.conn == 384
assert TlsWrap.rec_buf == 34304
assert TlsWrap.recv_buf == 71168

TLS_REC_BUF_CAP = 36864
TLS_RECV_BUF_CAP = 16384
WRAP_ALLOC_SZ = 90112
assert WRAP_ALLOC_SZ >= TlsWrap.SIZE

// ============================================================================
// Contracts
// ============================================================================

// hydro: function tls_connect(args: *const u64): i64
contract tls_connect
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function tls_send(handle: u64, data: *const u8, len: usize): i64
contract tls_send
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function tls_recv(handle: u64, out: *u8, out_cap: usize): i64
contract tls_recv
	inputs    abi.arg0, abi.arg1, abi.arg2
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function tls_close(handle: u64): i64
contract tls_close
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// hydro: function tls_cipher(handle: u64): u64
contract tls_cipher
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.volatile_gp, flags
	stack_net 0
end

// Internal: check ptr[0..11) == "CERTIFICATE" -> 1 or 0
contract _is_cert_label
	inputs    abi.arg0
	outputs   abi.ret0
	clobbers  abi.arg0, abi.arg1, abi.t0, abi.t1, flags
	stack_net 0
end

// ============================================================================
// Read-Only Regions (TLS 1.3 transitive crypto constants; excludes lib.asm's sha512/codec)
// ============================================================================

region rodata, align=16
	emit tls.rodata
	emit rec.rodata
	emit aes.rodata
	emit p256.rodata
	emit p384.rodata
	emit ed25519.rodata
	emit rsa.rodata
	emit x509.rodata
end

// ============================================================================
// Implementation
// ============================================================================

region text, align=16

	emit asn1.text
	emit fe.text
	emit aes.text
	emit cc.text
	emit x25519.text
	emit p256.text
	emit p384.text
	emit ed25519.text
	emit rsa.text
	emit x509.text
	emit csprng.text
	emit rec.text
	emit tls.text
	emit pem.text
	emit https.text

// ---- Internal: exact "CERTIFICATE" PEM label match ----
align 16
_is_cert_label:
	do
		let a0 @ abi.arg0, p @ abi.arg1, rv @ abi.ret0, t0 @ abi.t0
		p = a0
		rv = 0
		t0 = mem8[p + 0]
		if t0 ~= 'C' then
			ret
		end
		t0 = mem8[p + 1]
		if t0 ~= 'E' then
			ret
		end
		t0 = mem8[p + 2]
		if t0 ~= 'R' then
			ret
		end
		t0 = mem8[p + 3]
		if t0 ~= 'T' then
			ret
		end
		t0 = mem8[p + 4]
		if t0 ~= 'I' then
			ret
		end
		t0 = mem8[p + 5]
		if t0 ~= 'F' then
			ret
		end
		t0 = mem8[p + 6]
		if t0 ~= 'I' then
			ret
		end
		t0 = mem8[p + 7]
		if t0 ~= 'C' then
			ret
		end
		t0 = mem8[p + 8]
		if t0 ~= 'A' then
			ret
		end
		t0 = mem8[p + 9]
		if t0 ~= 'T' then
			ret
		end
		t0 = mem8[p + 10]
		if t0 ~= 'E' then
			ret
		end
		rv = 1
		ret
	end

// ---- Public: tls_connect(args_ptr) -> handle (>0) or -1 / -2 ----
align 16
tls_connect:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4
		let rv0 @ abi.ret0, rv1 @ abi.ret1
		let t0 @ abi.t0, t1 @ abi.t1
		let wrap_s @ abi.s0, fd_s @ abi.s1, ca_slab_s @ abi.s2
		let ca_pem_len_s @ abi.s3, verify_s @ abi.s4, ret_s @ abi.s5
		frame save abi.lr, abi.s0, abi.s1, abi.s2, abi.s3, abi.s4, abi.s5, locals(pblk: pem.PemBlock, host_ptr: u64, host_len: u64, ca_pem_ptr: u64, ca_slab_sz: u64, max_certs: u64, der_dst: u64, der_rem: u64, count: u64, off: u64, host_copied: u64), align 16
			// Unpack args [fd, host_ptr, host_len, ca_pem_ptr, ca_pem_len, verify_flags]
			fd_s = mem64[a0 + 0]
			t0 = mem64[a0 + 8]
			mem64[stack + frame.host_ptr] = t0
			t0 = mem64[a0 + 16]
			mem64[stack + frame.host_len] = t0
			t0 = mem64[a0 + 24]
			mem64[stack + frame.ca_pem_ptr] = t0
			ca_pem_len_s = mem64[a0 + 32]
			verify_s = mem64[a0 + 40]

			wrap_s = 0
			ca_slab_s = 0
			ret_s = -1

			// Allocate zeroed page-aligned wrapper
			movi @a0, WRAP_ALLOC_SZ
			invoke osvm.alloc_rw
			wrap_s = rv0
			if wrap_s == 0 then
				ret_s = -1
				goto .done
			end

			// Header fields
			mem64[wrap_s + TlsWrap.fd] = fd_s
			t0 = 0
			mem64[wrap_s + TlsWrap.recv_pos] = t0
			mem64[wrap_s + TlsWrap.recv_len] = t0
			movi @t0, WRAP_ALLOC_SZ
			mem64[wrap_s + TlsWrap.alloc_sz] = t0

			// Copy SNI hostname (max 255 bytes) + NUL terminator
			t0 = mem64[stack + frame.host_len]
			if t0 >u 255 then
				t0 = 255
			end
			mem64[stack + frame.host_copied] = t0
			a0 = mem64[stack + frame.host_ptr]
			a2 = wrap_s
			a2 += TlsWrap.host_buf
			t1 = 0
			while t1 <u t0 do
				a1 = mem8[a0 + t1]
				mem8[a2 + t1] = a1
				t1 += 1
			end
			a1 = 0
			mem8[a2 + t0] = a1

			// cfg.sni_ptr / cfg.sni_len
			a2 = wrap_s
			a2 += TlsWrap.cfg
			t0 = wrap_s
			t0 += TlsWrap.host_buf
			mem64[a2 + tls.Tls13ClientCfg.sni_ptr] = t0
			t0 = mem64[stack + frame.host_copied]
			mem64[a2 + tls.Tls13ClientCfg.sni_len] = t0

			// Fill 32-byte CSPRNG seed
			a0 = wrap_s
			a0 += TlsWrap.seed32
			a1 = 32
			invoke osrand.fill_bytes
			if rv0 ~= 0 then
				ret_s = -1
				goto .free_wrap
			end
			a2 = wrap_s
			a2 += TlsWrap.cfg
			t0 = wrap_s
			t0 += TlsWrap.seed32
			mem64[a2 + tls.Tls13ClientCfg.seed32] = t0

			// Unix timestamp seconds from realtime clock (unsigned division by 1e9)
			invoke ostime.clock_realtime_ns
			if_arch aarch64
				movi @t0, 1000000000
				udiv @rv0, @rv0, @t0
			elseif_arch x86
				xor edx, edx
				mov @t0, 1000000000
				div @t0
			end
			a2 = wrap_s
			a2 += TlsWrap.cfg
			mem64[a2 + tls.Tls13ClientCfg.now_unix] = rv0
			t0 = 0
			mem32[a2 + tls.Tls13ClientCfg.cipher_pref] = t0:32
			mem32[a2 + tls.Tls13ClientCfg.verify_flags] = verify_s:32
			mem64[a2 + tls.Tls13ClientCfg.roots_ders] = t0
			mem64[a2 + tls.Tls13ClientCfg.roots_lens] = t0
			mem64[a2 + tls.Tls13ClientCfg.roots_count] = t0

			// Parse all CERTIFICATE blocks from PEM CA bundle (unless insecure no-verify)
			t0 = verify_s
			t0 &= tls.TLS_VERIFY_INSECURE_NO_VERIFY
			if t0 == 0 then
				t0 = mem64[stack + frame.ca_pem_ptr]
				if t0 ~= 0 then
					if ca_pem_len_s ~= 0 then
						// max_certs = (ca_pem_len / 64) + 16 (unbounded root count)
						t0 = ca_pem_len_s
						t0 >>= 6
						t0 += 16
						mem64[stack + frame.max_certs] = t0
						// slab = [roots_ders: max_certs*8][roots_lens: max_certs*8][DER: ...]
						t1 = t0
						t1 <<= 4
						t1 += ca_pem_len_s
						t1 += 4095
						t1 >>= 12
						t1 <<= 12
						mem64[stack + frame.ca_slab_sz] = t1
						a0 = t1
						invoke osvm.alloc_rw
						ca_slab_s = rv0
						if ca_slab_s == 0 then
							ret_s = -1
							goto .free_wrap
						end
						t0 = mem64[stack + frame.max_certs]
						t0 <<= 4
						t1 = ca_slab_s
						t1 += t0
						mem64[stack + frame.der_dst] = t1
						mem64[stack + frame.der_rem] = ca_pem_len_s
						t0 = 0
						mem64[stack + frame.count] = t0
						mem64[stack + frame.off] = t0

						t0 = 1
						while t0 ~= 0 do
							t1 = mem64[stack + frame.off]
							if t1 >=u ca_pem_len_s then
								break
							end
							t0 = mem64[stack + frame.count]
							t1 = mem64[stack + frame.max_certs]
							if t0 >=u t1 then
								break
							end

							// Decode next PEM block into slab DER tail
							t1 = mem64[stack + frame.off]
							a0 = mem64[stack + frame.ca_pem_ptr]
							a0 += t1
							a1 = ca_pem_len_s
							a1 -= t1
							a2 = mem64[stack + frame.der_dst]
							a3 = mem64[stack + frame.der_rem]
							addr_stack @a4, frame.pblk
							invoke pem.decode_next
							if rv0 == 0 then
								break
							end
							t0 = mem64[stack + frame.pblk + pem.PemBlock.next_off]
							if t0 == 0 then
								break
							end
							t1 = mem64[stack + frame.off]
							t1 += t0
							mem64[stack + frame.off] = t1

							// Keep only "CERTIFICATE" blocks with non-empty DER
							t0 = mem64[stack + frame.pblk + pem.PemBlock.label_len]
							if t0 == 11 then
								a0 = mem64[stack + frame.pblk + pem.PemBlock.label_ptr]
								invoke _is_cert_label
								if rv0 ~= 0 then
									t0 = mem64[stack + frame.pblk + pem.PemBlock.der_len]
									if t0 ~= 0 then
										a0 = mem64[stack + frame.count]
										a0 <<= 3
										a1 = ca_slab_s
										a1 += a0
										t1 = mem64[stack + frame.der_dst]
										mem64[a1] = t1
										t0 = mem64[stack + frame.pblk + pem.PemBlock.der_len]
										a2 = mem64[stack + frame.max_certs]
										a2 <<= 3
										a2 += a1
										mem64[a2] = t0
										t1 += t0
										mem64[stack + frame.der_dst] = t1
										t1 = mem64[stack + frame.der_rem]
										t1 -= t0
										mem64[stack + frame.der_rem] = t1
										t1 = mem64[stack + frame.count]
										t1 += 1
										mem64[stack + frame.count] = t1
									end
								end
							end
							t0 = 1
						end

						a2 = wrap_s
						a2 += TlsWrap.cfg
						mem64[a2 + tls.Tls13ClientCfg.roots_ders] = ca_slab_s
						t1 = mem64[stack + frame.max_certs]
						t1 <<= 3
						t1 += ca_slab_s
						mem64[a2 + tls.Tls13ClientCfg.roots_lens] = t1
						t0 = mem64[stack + frame.count]
						mem64[a2 + tls.Tls13ClientCfg.roots_count] = t0
					end
				end
			end

			// Initialize sans-IO TLS 1.3 client state
			a0 = wrap_s
			a0 += TlsWrap.conn
			a1 = wrap_s
			a1 += TlsWrap.cfg
			invoke tls.client_init
			if rv0 == 0 then
				ret_s = -1
				goto .free_all
			end

			// Drive TLS 1.3 handshake to completion over TCP fd
			a0 = wrap_s
			a0 += TlsWrap.conn
			a1 = fd_s
			movi @t1, TlsWrap.rec_buf
			a2 = wrap_s
			a2 += t1
			movi @a3, TLS_REC_BUF_CAP
			invoke https.handshake
			ret_s = rv0

			// Release CA slab immediately after handshake decision
			if ca_slab_s ~= 0 then
				a0 = ca_slab_s
				a1 = mem64[stack + frame.ca_slab_sz]
				invoke osvm.free
				ca_slab_s = 0
			end

			if ret_s ~= 0 then
				ret_s = wrap_s
				goto .done
			end

			// Handshake failed: -2 if certificate/X.509 verification failed.
			// tls13 leaves state at WAIT_CERT on a rejected certificate, or records
			// TLS_ST_ERROR once dispatch reports failure; a parsed leaf DER in
			// peer_leaf_der distinguishes certificate verification failure from
			// earlier transport/protocol errors.
			ret_s = -1
			t0 = wrap_s
			t0 += TlsWrap.conn
			t1 = mem32[t0 + tls.Tls13Conn.state]
			if t1 == tls.TLS_ST_WAIT_CERT then
				ret_s = -2
			elseif t1 == tls.TLS_ST_ERROR then
				t1 = mem8[t0 + tls.Tls13Conn.peer_leaf_der]
				if t1 ~= 0 then
					ret_s = -2
				end
			end
			goto .free_wrap

		.free_all:
			if ca_slab_s ~= 0 then
				a0 = ca_slab_s
				a1 = mem64[stack + frame.ca_slab_sz]
				invoke osvm.free
				ca_slab_s = 0
			end
		.free_wrap:
			if wrap_s ~= 0 then
				a0 = wrap_s
				movi @a1, WRAP_ALLOC_SZ
				invoke osvm.free
				wrap_s = 0
			end
		.done:
			rv0 = ret_s
		end
		ret
	end

// ---- Public: tls_send(handle, data, len) -> bytes sent or negative ----
align 16
tls_send:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4, a5 @ abi.arg5
		let rv0 @ abi.ret0, rv1 @ abi.ret1
		let t0 @ abi.t0, t1 @ abi.t1
		let handle_s @ abi.s0, data_s @ abi.s1, len_s @ abi.s2
		frame save abi.lr, abi.s0, abi.s1, abi.s2, align 16
			handle_s = a0
			data_s = a1
			len_s = a2
			rv0 = -1
			if handle_s == 0 then
				goto .done
			end
			if len_s == 0 then
				rv0 = 0
				goto .done
			end
			a0 = handle_s
			a0 += TlsWrap.conn
			a1 = mem64[handle_s + TlsWrap.fd]
			a2 = data_s
			a3 = len_s
			movi @t1, TlsWrap.rec_buf
			a4 = handle_s
			a4 += t1
			movi @a5, TLS_REC_BUF_CAP
			invoke https.send
		.done:
		end
		ret
	end

// ---- Public: tls_recv(handle, out, out_cap) -> bytes decrypted or 0/-err ----
align 16
tls_recv:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3, a4 @ abi.arg4, a5 @ abi.arg5
		let rv0 @ abi.ret0
		let t0 @ abi.t0, t1 @ abi.t1
		let handle_s @ abi.s0, out_s @ abi.s1, cap_s @ abi.s2
		frame save abi.lr, abi.s0, abi.s1, abi.s2, align 16
			handle_s = a0
			out_s = a1
			cap_s = a2
			rv0 = -1
			if handle_s == 0 then
				goto .done
			end
			if cap_s == 0 then
				rv0 = 0
				goto .done
			end
			t0 = mem64[handle_s + TlsWrap.recv_pos]
			t1 = mem64[handle_s + TlsWrap.recv_len]
			if t0 >=u t1 then
				t0 = 0
				mem64[handle_s + TlsWrap.recv_pos] = t0
				mem64[handle_s + TlsWrap.recv_len] = t0
				a0 = handle_s
				a0 += TlsWrap.conn
				a1 = mem64[handle_s + TlsWrap.fd]
				movi @t1, TlsWrap.recv_buf
				a2 = handle_s
				a2 += t1
				movi @a3, TLS_RECV_BUF_CAP
				movi @t1, TlsWrap.rec_buf
				a4 = handle_s
				a4 += t1
				movi @a5, TLS_REC_BUF_CAP
				invoke https.recv
				if rv0 <=s 0 then
					goto .done
				end
				mem64[handle_s + TlsWrap.recv_len] = rv0
			end
			t0 = mem64[handle_s + TlsWrap.recv_pos]
			t1 = mem64[handle_s + TlsWrap.recv_len]
			t1 -= t0
			if cap_s <u t1 then
				t1 = cap_s
			end
			movi @a2, TlsWrap.recv_buf
			a0 = handle_s
			a0 += a2
			a0 += t0
			a1 = out_s
			t0 = 0
			while t0 <u t1 do
				a2 = mem8[a0 + t0]
				mem8[a1 + t0] = a2
				t0 += 1
			end
			t0 = mem64[handle_s + TlsWrap.recv_pos]
			t0 += t1
			mem64[handle_s + TlsWrap.recv_pos] = t0
			rv0 = t1
		.done:
		end
		ret
	end

// ---- Public: tls_close(handle) -> 0 ----
align 16
tls_close:
	do
		let a0 @ abi.arg0, a1 @ abi.arg1, a2 @ abi.arg2, a3 @ abi.arg3
		let rv0 @ abi.ret0, rv1 @ abi.ret1
		let t0 @ abi.t0
		let handle_s @ abi.s0
		frame save abi.lr, abi.s0, align 16
			handle_s = a0
			if handle_s ~= 0 then
				a0 = handle_s
				a0 += TlsWrap.conn
				a1 = mem64[handle_s + TlsWrap.fd]
				movi @t0, TlsWrap.rec_buf
				a2 = handle_s
				a2 += t0
				movi @a3, TLS_REC_BUF_CAP
				invoke https.close
				a0 = handle_s
				a1 = mem64[handle_s + TlsWrap.alloc_sz]
				invoke osvm.free
			end
			rv0 = 0
		end
		ret
	end

// ---- Public: tls_cipher(handle) -> negotiated cipher suite id ----
align 16
tls_cipher:
	do
		let a0 @ abi.arg0, h @ abi.arg1, rv @ abi.ret0, t0 @ abi.t0
		h = a0
		rv = 0
		if h ~= 0 then
			t0 = mem32[h + TlsWrap.conn + tls.Tls13Conn.cipher]
			rv = t0
		end
		ret
	end

end
