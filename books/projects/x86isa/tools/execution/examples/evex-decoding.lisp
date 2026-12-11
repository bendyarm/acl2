; X86ISA Library

; Note: The license below is based on the template at:
; http://opensource.org/licenses/BSD-3-Clause

; Copyright (C) 2026, Kestrel Technology LLC
; All rights reserved.

; Redistribution and use in source and binary forms, with or without
; modification, are permitted provided that the following conditions are
; met:

; o Redistributions of source code must retain the above copyright
;   notice, this list of conditions and the following disclaimer.

; o Redistributions in binary form must reproduce the above copyright
;   notice, this list of conditions and the following disclaimer in the
;   documentation and/or other materials provided with the distribution.

; o Neither the name of the copyright holders nor the names of its
;   contributors may be used to endorse or promote products derived
;   from this software without specific prior written permission.

; THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
; "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
; LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
; A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
; HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
; SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
; LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
; DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
; THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
; (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
; OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

(in-package "X86ISA")

(include-book "../top" :ttags :all)
(include-book "std/testing/assert-bang-stobj" :dir :system)

;; ----------------------------------------------------------------------

(defsection evex-decoding
  :parents (concrete-simulation-examples)
  :short "Checks that EVEX-encoded instructions reach the entries of the
          instruction table that their encodings select."
  :long "<p>Each check places one EVEX-encoded instruction at address
         @('#x400000'), runs one step of the model in 64-bit mode (or in
         32-bit mode, where it says so), and checks whether the dispatch
         selected an entry of the table or raised #UD.
         No EVEX-encoded instruction has a semantic function yet, so an
         instruction whose entry is selected stops the model with an
         @('ms') message (``Opcode Unimplemented'') and no fault.  A check
         that expects an entry asks for no fault and for @('ms') to be
         either that message alone, so that a step that stops for another
         reason fails the check, or empty, so that the check still holds
         once the instruction has a semantic function.</p>

         <p>The checks are about byte 3 of the EVEX prefix, which holds the
         vector length and <tt>EVEX.V'</tt> (see Intel Manual Volume 2 Figure
         2-11 and Table 2-32 (Sep 2026)): an EVEX.256 and an EVEX.512
         encoding reach entries that exist only at those lengths, and an
         entry that does not use @('EVEX.vvvv') matches.  An encoding with
         <tt>EVEX.V'</tt> = 0 where @('EVEX.vvvv') is not used (Table 2-41),
         or with <tt>EVEX.L'L</tt> = 11b (Table 2-38), raises #UD.</p>

         <p>An instruction whose @('EVEX.vvvv') operand is register 0
         (@('EVEX.vvvv') = 1111b with <tt>EVEX.V'</tt> = 1) reaches its
         entry, and an entry that does not use @('EVEX.vvvv') rejects any
         other value of it (Table 2-41).</p>

         <p>Zeroing-masking without an opmask register (@('EVEX.z') = 1
         with @('EVEX.aaa') = 000b) raises #UD (Table 2-42), and with an
         opmask register it reaches the entry.</p>

         <p>Outside 64-bit mode, <tt>EVEX.V'</tt> = 0 raises #UD even where
         @('EVEX.vvvv') encodes a register (Table 2-41), and
         <tt>EVEX.V'</tt> = 1 reaches the entry; in 64-bit mode,
         <tt>EVEX.V'</tt> = 0 there selects one of registers 16 to 31.</p>

         <p>@('VMOVSS') and @('VMOVSD') have, under each opcode, a register
         form, which uses @('EVEX.vvvv'), and a memory form, which does not
         (Intel Manual Volume 2, the operand encodings of @('MOVSS') and
         @('MOVSD') (Sep 2026)); ModR/M.mod tells them apart.  The memory
         form with @('EVEX.vvvv') = 1110b raises #UD (Table 2-41), and with
         1111b it reaches its entry.  The register form with register 0 as
         its @('EVEX.vvvv') operand reaches an entry too; but neither entry
         has a semantic function yet, so that check cannot tell which of
         the two entries it reached.</p>

         <p>A gather or a scatter addresses memory through a VSIB byte, so
         one with ModR/M.mod = 11b, or with ModR/M.r/m other than 100b,
         raises #UD (Tables 2-63 and 2-64), and one with a SIB byte reaches
         its entry.</p>")

(local (xdoc::set-default-parents evex-decoding))

;; ----------------------------------------------------------------------

(define evex-decoding-code-alist (address bytes)
  :short "Pair the bytes with consecutive addresses, from @('address')."
  (if (atom bytes)
      nil
    (cons (cons address (car bytes))
          (evex-decoding-code-alist (+ 1 (fix address)) (cdr bytes)))))

(defmacro evex-decoding-code (&rest bytes)
  ;; The bytes of an instruction, at consecutive addresses from #x400000,
  ;; as the memory argument of init-x86-state-64.
  (list 'quote (evex-decoding-code-alist #x400000 bytes)))

(define evex-decoding-ud-p (fault)
  :short "Check whether the fault field records a #UD."
  :returns (yes/no booleanp)
  (and (consp fault)
       (true-listp (car fault))
       (member-eq :ud (car fault))
       t))

(define evex-decoding-unimplemented-p (ms)
  :short "Check whether the @('ms') field records only that the opcode is
          unimplemented."
  :returns (yes/no booleanp)
  (and (consp ms)
       (null (cdr ms))
       (true-listp (car ms))
       (eq (car (car ms)) 'x86-step-unimplemented)
       (equal (cadr (member-eq :message (car ms)))
              "Opcode Unimplemented in x86isa!")))

(define evex-decoding-step ((expect-ud booleanp) x86)
  :short "Run one step of the model, and check that the step raises #UD if
          @('expect-ud') is @('t'), and otherwise that it raises no fault
          and leaves @('ms') empty or recording only that the opcode is
          unimplemented."
  :returns (mv (ok booleanp) x86)
  (b* (;; Enable SSE, so that the exception checks of the EVEX entries pass.
       (cr0 (loghead 32 (ctri #.*cr0* x86)))
       (cr4 (loghead 22 (ctri #.*cr4* x86)))
       (x86 (!ctri #.*cr0* (loghead 64 (change-cr0bits cr0 :em 0 :mp 1)) x86))
       (x86 (!ctri #.*cr4*
                   (loghead 64 (change-cr4bits cr4 :osfxsr 1 :osxmmexcpt 1))
                   x86))
       (x86 (x86-fetch-decode-execute x86))
       (fault (fault x86))
       (ms (ms x86)))
    (mv (if expect-ud
            (evex-decoding-ud-p fault)
          (and (null fault)
               (or (null ms)
                   (evex-decoding-unimplemented-p ms))))
        x86)))

(define evex-decoding-check ((mem n64p-byte-alistp)
                             (expect-ud booleanp)
                             x86)
  :short "Run one step of the model in 64-bit mode on the instruction in
          @('mem'), and check its result as @(tsee evex-decoding-step)
          does."
  :returns (mv (ok booleanp) x86)
  (b* (((mv flg x86)
        (init-x86-state-64
         ;; Status (MS and fault field)
         nil
         #x400000
         ;; Initial values of General-Purpose Registers
         nil
         ;; Initial values of Control Registers
         nil
         ;; Initial values of Model-Specific Registers
         nil
         ;; seg-visibles
         nil
         ;; seg-hidden base and limit
         nil nil
         ;; seg-hidden attr: clear what evex-decoding-check-32 sets
         ;; (init-x86-state-64 then sets CS.L)
         (acons #.*cs* 0 nil)
         ;; Initial value of the Rflags Register
         2
         ;; Initial memory image
         mem
         ;; x86 state
         x86))
       ((when flg) (mv nil x86)))
    (evex-decoding-step expect-ud x86)))

(define evex-decoding-check-32 ((mem n64p-byte-alistp)
                                (expect-ud booleanp)
                                x86)
  :short "Run one step of the model in 32-bit mode on the instruction in
          @('mem'), and check its result as @(tsee evex-decoding-step)
          does."
  :returns (mv (ok booleanp) x86)
  (b* (((mv flg x86)
        (init-x86-state
         ;; Status (MS and fault field)
         nil
         #x400000
         ;; Initial values of General-Purpose Registers
         nil
         ;; Initial values of Control Registers
         nil
         ;; Initial values of Model-Specific Registers
         nil
         ;; seg-visibles
         nil
         ;; seg-hidden base
         (acons #.*cs* 0 nil)
         ;; seg-hidden limit
         (acons #.*cs* #xffffffff nil)
         ;; seg-hidden attr: CS.L = 0, so 32-bit mode (see 64-bit-modep), and
         ;; CS.D = 1, so 32-bit addresses
         (acons #.*cs* (!code-segment-descriptor-attributesBits->d 1 0) nil)
         ;; Initial value of the Rflags Register
         2
         ;; Initial memory image
         mem
         ;; x86 state
         x86))
       ((when flg) (mv nil x86)))
    (evex-decoding-step expect-ud x86)))

;; ----------------------------------------------------------------------

;; VINSERTI64X4 zmm0, zmm1, ymm2, 1: EVEX.512.66.0F3A.W1 3A /r ib.
;; The table has only an EVEX.512 entry for it.
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF3 #xF5 #x48 #x3A #xC2 #x01) nil x86)
 x86)

;; VPERMD ymm0, ymm1, ymm2: EVEX.256.66.0F38.W0 36 /r.
;; The table has EVEX.256 and EVEX.512 entries for it, and no EVEX.128 one.
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF2 #x75 #x28 #x36 #xC2) nil x86)
 x86)

;; VMOVDQU16 xmm0, [rdi]: EVEX.128.F2.0F.W1 6F /r.
;; The entry does not use EVEX.vvvv, which is 1111b, with EVEX.V' = 1.
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #xFF #x08 #x6F #x07) nil x86)
 x86)

;; VPMULHW xmm1, xmm2, xmm3, and the same at 256 and 512 bits:
;; EVEX.128/256/512.66.0F.WIG E5 /r.
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x6D #x08 #xE5 #xCB) nil x86)
 x86)

(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x6D #x28 #xE5 #xCB) nil x86)
 x86)

(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x6D #x48 #xE5 #xCB) nil x86)
 x86)

;; VMOVDQU16 xmm0, [rdi] with EVEX.V' = 0: #UD, because EVEX.vvvv is not
;; used (Intel Manual Volume 2 Table 2-41 (Sep 2026)).
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #xFF #x00 #x6F #x07) t x86)
 x86)

;; VPMULHW with EVEX.L'L = 11b: #UD, because that vector length is reserved
;; (Intel Manual Volume 2 Table 2-38 (Sep 2026)).
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x6D #x68 #xE5 #xCB) t x86)
 x86)

;; VPMULHW xmm1, xmm0, xmm2: EVEX.vvvv = 1111b with EVEX.V' = 1 names xmm0,
;; which is a valid operand (Intel Manual Volume 2 Table 2-41 (Sep 2026)).
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x7D #x08 #xE5 #xCA) nil x86)
 x86)

;; VMOVDQU16 xmm0, [rdi] with EVEX.vvvv = 1110b: #UD, because the entry does
;; not use EVEX.vvvv, which must then be 1111b (Table 2-41).
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #xF7 #x08 #x6F #x07) t x86)
 x86)

;; VPMULHW xmm1{z}, xmm2, xmm3 with EVEX.aaa = 000b: #UD, because EVEX.z must
;; be 0 when no opmask register is used (Intel Manual Volume 2 Table 2-42 (Sep
;; 2026)).
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x6D #x88 #xE5 #xCB) t x86)
 x86)

;; VPMULHW xmm1{k1}{z}, xmm2, xmm3: EVEX.z = 1 with EVEX.aaa = 001b.
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x6D #x89 #xE5 #xCB) nil x86)
 x86)

;; VPMULHW xmm1, xmm2, xmm3 in 32-bit mode with EVEX.V' = 0: #UD, because
;; EVEX.V' must be 1 outside 64-bit mode (Intel Manual Volume 2 Table 2-41
;; (Sep 2026)).
(acl2::assert!-stobj
 (evex-decoding-check-32
  (evex-decoding-code #x62 #xF1 #x6D #x00 #xE5 #xCB) t x86)
 x86)

;; The same in 32-bit mode with EVEX.V' = 1.
(acl2::assert!-stobj
 (evex-decoding-check-32
  (evex-decoding-code #x62 #xF1 #x6D #x08 #xE5 #xCB) nil x86)
 x86)

;; The same in 64-bit mode with EVEX.V' = 0, which encodes xmm18 there:
;; VPMULHW xmm1, xmm18, xmm3.
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x6D #x00 #xE5 #xCB) nil x86)
 x86)

;; VMOVSS xmm1, [rsp] with EVEX.vvvv = 1110b: #UD, because the memory form
;; does not use EVEX.vvvv, which must then be 1111b (Intel Manual Volume 2
;; Table 2-41 (Sep 2026)).
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x76 #x08 #x10 #x0C #x24) t x86)
 x86)

;; The same with EVEX.vvvv = 1111b.
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x7E #x08 #x10 #x0C #x24) nil x86)
 x86)

;; VMOVSS xmm1, xmm0, xmm2: the register form, with register 0 as its
;; EVEX.vvvv operand.  This reaches an entry; since neither the entry of the
;; register form nor that of the memory form has a semantic function yet,
;; this check cannot tell which.
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF1 #x7E #x08 #x10 #xCA) nil x86)
 x86)

;; VPGATHERDD with ModR/M.mod = 11b: #UD, because a gather needs a memory
;; operand with a SIB byte (Intel Manual Volume 2 Tables 2-63 and 2-64 (Sep
;; 2026)).
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF2 #x7D #x49 #x90 #xC8) t x86)
 x86)

;; VPGATHERDD zmm1{k1}, [rax]: ModR/M.r/m is not 100b, so there is no SIB
;; byte: #UD (Tables 2-63 and 2-64).
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF2 #x7D #x49 #x90 #x08) t x86)
 x86)

;; VPGATHERDD zmm1{k1}, [rsp + zmm0*4].
(acl2::assert!-stobj
 (evex-decoding-check
  (evex-decoding-code #x62 #xF2 #x7D #x49 #x90 #x0C #x84) nil x86)
 x86)
