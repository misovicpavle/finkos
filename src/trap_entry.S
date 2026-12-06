# struct TrapFrame {
#                x0(zero - abi name) offset 0, x1(ra) offset 8...x31    
#     uint64_t regs[32]; registers of user-space, each slot 8B, offset 0 to 248
#     uint64_t sepc; offset 256
#     uint64_t sstatus; offset 264
# }
# riscv - ram grows downward - stack is what sp points to in ram
# sp-8 - a word of free space, sp+8 belongs to previous caller/process

# RISC-V Terminology: Byte-8 bits, Halfword: 16bits, word-32bits, doubleword-64bits(8B)

.section .text          # Put the following instructions in the executable code section
.globl trap_vector      # Export symbol so C++ (extern "C") can take &trap_vector
.align 2                # Align address to 2^2 = 4 bytes (required by RISC-V stvec)
trap_vector:            # Label marking the entry address

addi sp, sp, -272 # allocate 272B on the stack for the whole trapframe - START OF 272B GPR ARRAY OF THE PREVIOUS RUNNING PROCESS


#allocating on the stack moves down (addi sp, sp, -272)
#Reading and writing inside that block always steps up (+8, +16, ..., +264) in both assembly (8(sp)) and C++ (frame->regs[1]).


# LETS STORE THE GPRS ONE BY ONE INTO THIS 272B BLOCK OF RAM
sd ra, 8(sp) # store double-word - stores register value in cpp variable
sd sp,  16(sp)     # Write x2 (sp) (regs[2]) into ram
sd gp,  24(sp)    # x3:  Global pointer (points to global/static variables in .sdata)
sd tp,  32(sp)    # x4:  Thread pointer (points to thread-local storage / hart ID in OS)
sd t0,  40(sp)    # x5:  Temporary 0 (scratch register; caller-saved)
sd t1,  48(sp)    # x6:  Temporary 1 (scratch register; caller-saved)
sd t2,  56(sp)    # x7:  Temporary 2 (scratch register; caller-saved)

sd s0,  64(sp)    # x8:  Saved register 0 / Frame pointer (fp; callee-saved)
sd s1,  72(sp)    # x9:  Saved register 1 (callee-saved)

sd a0,  80(sp)    # x10: Function argument 0 / Return value 0
sd a1,  88(sp)    # x11: Function argument 1 / Return value 1
sd a2,  96(sp)    # x12: Function argument 2
sd a3,  104(sp)   # x13: Function argument 3
sd a4,  112(sp)   # x14: Function argument 4
sd a5,  120(sp)   # x15: Function argument 5
sd a6,  128(sp)   # x16: Function argument 6
sd a7,  136(sp)   # x17: Function argument 7 / Syscall number (ecall ID)

sd s2,  144(sp)   # x18: Saved register 2 (callee-saved)
sd s3,  152(sp)   # x19: Saved register 3 (callee-saved)
sd s4,  160(sp)   # x20: Saved register 4 (callee-saved)
sd s5,  168(sp)   # x21: Saved register 5 (callee-saved)
sd s6,  176(sp)   # x22: Saved register 6 (callee-saved)
sd s7,  184(sp)   # x23: Saved register 7 (callee-saved)
sd s8,  192(sp)   # x24: Saved register 8 (callee-saved)
sd s9,  200(sp)   # x25: Saved register 9 (callee-saved)
sd s10, 208(sp)   # x26: Saved register 10 (callee-saved)
sd s11, 216(sp)   # x27: Saved register 11 (callee-saved)

sd t3,  224(sp)   # x28: Temporary 3 (scratch register; caller-saved)
sd t4,  232(sp)   # x29: Temporary 4 (scratch register; caller-saved)
sd t5,  240(sp)   # x30: Temporary 5 (scratch register; caller-saved)
sd t6, 248(sp)    # Write x31 (t6 abi name for x31) ...

cssr t0, sepc # put sepc into register t0 - temporary
sd t0, 256(sp) # now write that into memory

csrr t0, sstatus
sd t0, 264(sp)

# extern "C" void handle_trap(TrapFrame* frame);
# Under the RISC-V calling convention, the first pointer argument to any C++ function is always passed inside register a0.
mv a0, sp #a0 = sp, pass end of the 272B block into cpp 

call handle_trap # call trap handler

# We had .cpp code execute, and fill these 30 GPRs with some other values
# Time to overwrite these garbage values from the trap handler WITH THE SAVED VALUES 
# OF THE SAVED REGISTERS

# 1. Restore CSRs first (using t0 as scratch BEFORE t0 is restored)
ld   t0, 256(sp)          # Read (possibly updated) sepc from RAM
csrw sepc, t0             # Write back into hardware sepc register

ld   t0, 264(sp)          # Read sstatus from RAM
csrw sstatus, t0          # Write back into hardware sstatus register

# 2. Restore all general-purpose registers (skip x0/zero and x2/sp)
ld   ra,  8(sp)           # x1
ld   gp,  24(sp)          # x3
ld   tp,  32(sp)          # x4
ld   t0,  40(sp)          # x5 (safe to overwrite t0 now that CSRs are done)
ld   t1,  48(sp)          # x6
ld   t2,  56(sp)          # x7
ld   s0,  64(sp)          # x8
ld   s1,  72(sp)          # x9
ld   a0,  80(sp)          # x10 (carries syscall return value if modified in C++)
ld   a1,  88(sp)          # x11
ld   a2,  96(sp)          # x12
ld   a3,  104(sp)         # x13
ld   a4,  112(sp)         # x14
ld   a5,  120(sp)         # x15
ld   a6,  128(sp)         # x16
ld   a7,  136(sp)         # x17
ld   s2,  144(sp)         # x18
ld   s3,  152(sp)         # x19
ld   s4,  160(sp)         # x20
ld   s5,  168(sp)         # x21
ld   s6,  176(sp)         # x22
ld   s7,  184(sp)         # x23
ld   s8,  192(sp)         # x24
ld   s9,  200(sp)         # x25
ld   s10, 208(sp)         # x26
ld   s11, 216(sp)         # x27
ld   t3,  224(sp)         # x28
ld   t4,  232(sp)         # x29
ld   t5,  240(sp)         # x30
ld   t6,  248(sp)         # x31

addi sp, sp, +272 # go back to the start of the 272B block, onto the first register
sret # Restore PC from sepc, restores privilege/interrupts from sstatus

# sepc (Supervisor Exception Program Counter): When a trap interrupts a program, 
# the CPU hardware automatically saves the memory address of the exact instruction 
# that was running into sepc. It is the bookmark telling the CPU where to jump back 
# when the trap is over.

# sstatus (Supervisor Status Register): Holds the CPU's control flags—most importantly:
# SPP (Supervisor Previous Privilege): Records whether the CPU was in User 
# mode (0) or Kernel/Supervisor mode (1) right before the trap happened.

# SPIE (Supervisor Previous Interrupt Enable): Records whether hardware 
# interrupts were turned on (1) or off (0) right before the trap.

