; x86isa assembly snippet testing framework
;
; X86ISA Library
; Copyright (C) 2026 Kestrel Technology, LLC
;
; License: A 3-clause BSD license. See the file books/3BSD-mod.txt.

; Snippets for PMULHW and PMULLW (SSE2), and VPMULHW and VPMULLW (VEX.128
; and VEX.256).
;
; Each snippet loads its operands from the input block at [RDI], runs the
; instruction, and stores the destination's whole YMM register (or, for
; vpmulhw_vex_same and vpmullw_vex_same, two YMM registers) to the output
; block at [RSI].  The destination starts with bits from the input block
; too, so that the output shows which of its bits above the operand's width
; the instruction keeps (the SSE form) and which it zeroes (the VEX.128
; form).  The memory operands of the SSE form are 16-byte aligned, as that
; form requires; those of the VEX forms are unaligned on purpose.

SECTION .text

; PMULHW xmm, xmm.  Input: the destination's YMM register (32 bytes), then
; the source (16 bytes).
global pmulhw_sse_rr
pmulhw_sse_rr:
	vmovdqu ymm0, [rdi]
	vmovdqu xmm1, [rdi+32]
	pmulhw xmm0, xmm1
	vmovdqu [rsi], ymm0
	ret

; PMULHW xmm, m128.  Input: as for pmulhw_sse_rr.
global pmulhw_sse_rm
pmulhw_sse_rm:
	vmovdqu ymm0, [rdi]
	pmulhw xmm0, [rdi+32]
	vmovdqu [rsi], ymm0
	ret

; PMULHW xmm, xmm with the same register twice.  Input: the register's YMM
; contents (32 bytes).
global pmulhw_sse_same
pmulhw_sse_same:
	vmovdqu ymm0, [rdi]
	pmulhw xmm0, xmm0
	vmovdqu [rsi], ymm0
	ret

; PMULHW on XMM8 to XMM15, which need REX.R and REX.B.  Input: as for
; pmulhw_sse_rr.
global pmulhw_sse_hi
pmulhw_sse_hi:
	vmovdqu ymm9, [rdi]
	vmovdqu xmm12, [rdi+32]
	pmulhw xmm9, xmm12
	vmovdqu [rsi], ymm9
	ret

; VPMULHW xmm, xmm, xmm.  Input: the destination's YMM register (32 bytes),
; then the first source (16 bytes), then the second (16 bytes).
global vpmulhw_128_rr
vpmulhw_128_rr:
	vmovdqu ymm0, [rdi]
	vmovdqu xmm1, [rdi+32]
	vmovdqu xmm2, [rdi+48]
	vpmulhw xmm0, xmm1, xmm2
	vmovdqu [rsi], ymm0
	ret

; VPMULHW xmm, xmm, m128, unaligned.  Input: the destination's YMM register
; (32 bytes), then the first source (16 bytes), then one byte of padding and
; the second source (16 bytes), then padding to 80 bytes.
global vpmulhw_128_rm
vpmulhw_128_rm:
	vmovdqu ymm0, [rdi]
	vmovdqu xmm1, [rdi+32]
	vpmulhw xmm0, xmm1, [rdi+49]
	vmovdqu [rsi], ymm0
	ret

; VPMULHW on XMM10 to XMM12, which need VEX.R, VEX.B and the high bit of
; VEX.vvvv.  Input: as for vpmulhw_128_rr.
global vpmulhw_128_hi
vpmulhw_128_hi:
	vmovdqu ymm10, [rdi]
	vmovdqu xmm11, [rdi+32]
	vmovdqu xmm12, [rdi+48]
	vpmulhw xmm10, xmm11, xmm12
	vmovdqu [rsi], ymm10
	ret

; VPMULHW ymm, ymm, ymm.  Input: the first source (32 bytes), then the
; second (32 bytes).
global vpmulhw_256_rr
vpmulhw_256_rr:
	vmovdqu ymm1, [rdi]
	vmovdqu ymm2, [rdi+32]
	vpmulhw ymm0, ymm1, ymm2
	vmovdqu [rsi], ymm0
	ret

; VPMULHW ymm, ymm, m256, unaligned.  Input: the first source (32 bytes),
; then one byte of padding and the second source (32 bytes), then padding
; to 96 bytes.
global vpmulhw_256_rm
vpmulhw_256_rm:
	vmovdqu ymm1, [rdi]
	vpmulhw ymm0, ymm1, [rdi+33]
	vmovdqu [rsi], ymm0
	ret

; VPMULHW with the destination also a source: first as the first source,
; then as the second.  Input: two YMM registers (64 bytes).  Output: both
; registers afterwards (64 bytes).
global vpmulhw_vex_same
vpmulhw_vex_same:
	vmovdqu ymm1, [rdi]
	vmovdqu ymm2, [rdi+32]
	vpmulhw ymm1, ymm1, ymm2
	vpmulhw ymm2, ymm1, ymm2
	vmovdqu [rsi], ymm1
	vmovdqu [rsi+32], ymm2
	ret

; VPMULHW on YMM13 to YMM15.  Input: as for vpmulhw_256_rr.
global vpmulhw_256_hi
vpmulhw_256_hi:
	vmovdqu ymm13, [rdi]
	vmovdqu ymm14, [rdi+32]
	vpmulhw ymm15, ymm13, ymm14
	vmovdqu [rsi], ymm15
	ret

; The same snippets for PMULLW and VPMULLW.

; PMULLW xmm, xmm.  Input: the destination's YMM register (32 bytes), then
; the source (16 bytes).
global pmullw_sse_rr
pmullw_sse_rr:
	vmovdqu ymm0, [rdi]
	vmovdqu xmm1, [rdi+32]
	pmullw xmm0, xmm1
	vmovdqu [rsi], ymm0
	ret

; PMULLW xmm, m128.  Input: as for pmullw_sse_rr.
global pmullw_sse_rm
pmullw_sse_rm:
	vmovdqu ymm0, [rdi]
	pmullw xmm0, [rdi+32]
	vmovdqu [rsi], ymm0
	ret

; PMULLW xmm, xmm with the same register twice.  Input: the register's YMM
; contents (32 bytes).
global pmullw_sse_same
pmullw_sse_same:
	vmovdqu ymm0, [rdi]
	pmullw xmm0, xmm0
	vmovdqu [rsi], ymm0
	ret

; PMULLW on XMM8 to XMM15, which need REX.R and REX.B.  Input: as for
; pmullw_sse_rr.
global pmullw_sse_hi
pmullw_sse_hi:
	vmovdqu ymm9, [rdi]
	vmovdqu xmm12, [rdi+32]
	pmullw xmm9, xmm12
	vmovdqu [rsi], ymm9
	ret

; VPMULLW xmm, xmm, xmm.  Input: the destination's YMM register (32 bytes),
; then the first source (16 bytes), then the second (16 bytes).
global vpmullw_128_rr
vpmullw_128_rr:
	vmovdqu ymm0, [rdi]
	vmovdqu xmm1, [rdi+32]
	vmovdqu xmm2, [rdi+48]
	vpmullw xmm0, xmm1, xmm2
	vmovdqu [rsi], ymm0
	ret

; VPMULLW xmm, xmm, m128, unaligned.  Input: the destination's YMM register
; (32 bytes), then the first source (16 bytes), then one byte of padding and
; the second source (16 bytes), then padding to 80 bytes.
global vpmullw_128_rm
vpmullw_128_rm:
	vmovdqu ymm0, [rdi]
	vmovdqu xmm1, [rdi+32]
	vpmullw xmm0, xmm1, [rdi+49]
	vmovdqu [rsi], ymm0
	ret

; VPMULLW on XMM10 to XMM12, which need VEX.R, VEX.B and the high bit of
; VEX.vvvv.  Input: as for vpmullw_128_rr.
global vpmullw_128_hi
vpmullw_128_hi:
	vmovdqu ymm10, [rdi]
	vmovdqu xmm11, [rdi+32]
	vmovdqu xmm12, [rdi+48]
	vpmullw xmm10, xmm11, xmm12
	vmovdqu [rsi], ymm10
	ret

; VPMULLW ymm, ymm, ymm.  Input: the first source (32 bytes), then the
; second (32 bytes).
global vpmullw_256_rr
vpmullw_256_rr:
	vmovdqu ymm1, [rdi]
	vmovdqu ymm2, [rdi+32]
	vpmullw ymm0, ymm1, ymm2
	vmovdqu [rsi], ymm0
	ret

; VPMULLW ymm, ymm, m256, unaligned.  Input: the first source (32 bytes),
; then one byte of padding and the second source (32 bytes), then padding
; to 96 bytes.
global vpmullw_256_rm
vpmullw_256_rm:
	vmovdqu ymm1, [rdi]
	vpmullw ymm0, ymm1, [rdi+33]
	vmovdqu [rsi], ymm0
	ret

; VPMULLW with the destination also a source: first as the first source,
; then as the second.  Input: two YMM registers (64 bytes).  Output: both
; registers afterwards (64 bytes).
global vpmullw_vex_same
vpmullw_vex_same:
	vmovdqu ymm1, [rdi]
	vmovdqu ymm2, [rdi+32]
	vpmullw ymm1, ymm1, ymm2
	vpmullw ymm2, ymm1, ymm2
	vmovdqu [rsi], ymm1
	vmovdqu [rsi+32], ymm2
	ret

; VPMULLW on YMM13 to YMM15.  Input: as for vpmullw_256_rr.
global vpmullw_256_hi
vpmullw_256_hi:
	vmovdqu ymm13, [rdi]
	vmovdqu ymm14, [rdi+32]
	vpmullw ymm15, ymm13, ymm14
	vmovdqu [rsi], ymm15
	ret
