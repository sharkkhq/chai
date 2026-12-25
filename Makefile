# Chai — Freestanding Dual-Arch Python 3 Runtime in Hydro & Portable Sapphire Assembly

SAPPHIRE  ?= $(HOME)/projects/sapphire/sapphire
HYDRO     ?= $(HOME)/projects/sapphire/hydro
SAPPHIRE_OPT ?= max
BUILD_DIR ?= build
QEMU_X64  ?= qemu-x86_64
QEMU_A64  ?= qemu-aarch64

UNAME_S := $(shell uname -s)
UNAME_M := $(shell uname -m)
ifeq ($(UNAME_S),Darwin)
  HOST_ABI := darwin_a64
  CODESIGN = codesign -s - -f $@
else ifeq ($(UNAME_M),aarch64)
  HOST_ABI := aapcs64
  CODESIGN = @true
else ifeq ($(UNAME_M),arm64)
  HOST_ABI := aapcs64
  CODESIGN = @true
else
  HOST_ABI := sysv_x64
  CODESIGN = @true
endif

CHAI_HYDRO_ASM := \
	chai/core.asm \
	chai/bigint.asm \
	chai/lexer.asm \
	chai/parser.asm \
	chai/comp.asm \
	chai/cbc.asm \
	chai/vm.asm \
	chai/re_vm.asm \
	chai/stdlib.asm \
	chai/cpyapi.asm \
	chai/jit_a64.asm \
	chai/jit_x64.asm

CHAI_DEPS := chai/lib.asm chai/layout.asm chai/rt.asm chai/jit_rt.asm $(CHAI_HYDRO_ASM)

.PHONY: all hydro cli check test test-m0-a64 test-m0-x64 test-conformance-a64 test-conformance-x64 bench exe clean

all: hydro check cli test exe

$(BUILD_DIR):
	@mkdir -p $(BUILD_DIR)

hydro: $(CHAI_HYDRO_ASM) tests/m0_core_test.asm

chai/core.asm: src/core.hydro chai/rt.asm
	$(HYDRO) compile -t portable $< -o $@

chai/bigint.asm: src/bigint.hydro chai/core.asm chai/rt.asm
	$(HYDRO) compile -t portable $< -o $@

chai/lexer.asm: src/lexer.hydro chai/core.asm chai/bigint.asm chai/rt.asm
	$(HYDRO) compile -t portable $< -o $@

chai/parser.asm: src/parser.hydro chai/core.asm chai/lexer.asm
	$(HYDRO) compile -t portable $< -o $@

chai/comp.asm: src/comp.hydro chai/core.asm chai/bigint.asm chai/parser.asm
	$(HYDRO) compile -t portable $< -o $@

chai/cbc.asm: src/cbc.hydro chai/core.asm chai/bigint.asm chai/comp.asm
	$(HYDRO) compile -t portable $< -o $@

chai/vm.asm: src/vm.hydro chai/core.asm chai/bigint.asm chai/rt.asm chai/jit_rt.asm chai/lexer.asm chai/comp.asm chai/cbc.asm
	$(HYDRO) compile -t portable $< -o $@

chai/re_vm.asm: src/re_vm.hydro chai/core.asm chai/rt.asm
	$(HYDRO) compile -t portable $< -o $@

chai/stdlib.asm: src/stdlib.hydro chai/core.asm chai/bigint.asm chai/rt.asm chai/comp.asm chai/cbc.asm chai/vm.asm chai/re_vm.asm
	$(HYDRO) compile -t portable $< -o $@

chai/cpyapi.asm: src/cpyapi.hydro chai/core.asm chai/bigint.asm chai/rt.asm chai/vm.asm
	$(HYDRO) compile -t portable $< -o $@

chai/jit_a64.asm: src/jit_a64.hydro chai/core.asm chai/comp.asm chai/jit_rt.asm
	$(HYDRO) compile -t portable $< -o $@

chai/jit_x64.asm: src/jit_x64.hydro chai/core.asm chai/comp.asm chai/jit_rt.asm
	$(HYDRO) compile -t portable $< -o $@

tests/m0_core_test.asm: tests/m0_core_test.hydro chai/core.asm chai/rt.asm
	$(HYDRO) compile -t portable $< -o $@

# Standalone cross-OS CLI binaries (static zero-libc + dynamic ctypes/abi3)
cli: $(BUILD_DIR)/chai_a64 $(BUILD_DIR)/chai_x64 $(BUILD_DIR)/chai_dyn_a64 $(BUILD_DIR)/chai_dyn_x64

WINDOWS_HOST := cli/windows_host.asm cli/windows_start.asm cli/windows_os.asm cli/windows_process.asm cli/windows_mapping.asm
.PHONY: windows
windows: $(BUILD_DIR)/chai_a64.exe $(BUILD_DIR)/chai_x64.exe

$(BUILD_DIR)/chai_a64.exe: cli/chai.asm chai/tls_host.asm $(CHAI_DEPS) $(WINDOWS_HOST) | $(BUILD_DIR)
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) -t win64_a64 -o $@ $<

# The PE host embeds this position-independent core with a source-relative incbin.
build/chai_windows_core.bin: cli/chai.asm chai/tls_host.asm cli/windows_bridge.asm $(CHAI_DEPS)
	@mkdir -p $(@D)
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) -t sysv_x64 -D CHAI_WINDOWS_CORE -o $@ $<

$(BUILD_DIR)/chai_x64.exe: cli/windows_x64.asm build/chai_windows_core.bin $(WINDOWS_HOST) | $(BUILD_DIR)
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) -t win64_x64 -o $@ $<

$(BUILD_DIR)/chai_a64: cli/chai.asm chai/tls_host.asm $(CHAI_DEPS) | $(BUILD_DIR)
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) --target aapcs64 -o $@ cli/chai.asm
	@chmod +x $@

$(BUILD_DIR)/chai_x64: cli/chai.asm chai/tls_host.asm $(CHAI_DEPS) | $(BUILD_DIR)
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) --target sysv_x64 -o $@ cli/chai.asm
	@chmod +x $@

$(BUILD_DIR)/chai_dyn_a64: cli/chai_dyn.asm $(CHAI_DEPS) | $(BUILD_DIR)
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) --target aapcs64 -o $@ cli/chai_dyn.asm
	@chmod +x $@

$(BUILD_DIR)/chai_dyn_x64: cli/chai_dyn.asm $(CHAI_DEPS) | $(BUILD_DIR)
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) --target sysv_x64 -o $@ cli/chai_dyn.asm
	@chmod +x $@

$(BUILD_DIR)/smoke_test_a64: tests/smoke_test.asm $(CHAI_DEPS) tests/m0_core_test.asm | $(BUILD_DIR)
	$(SAPPHIRE) build --target aapcs64 -o $@ tests/smoke_test.asm
	@chmod +x $@

$(BUILD_DIR)/smoke_test_x64: tests/smoke_test.asm $(CHAI_DEPS) tests/m0_core_test.asm | $(BUILD_DIR)
	$(SAPPHIRE) build --target sysv_x64 -o $@ tests/smoke_test.asm
	@chmod +x $@

test-m0-a64: $(BUILD_DIR)/smoke_test_a64
	./$(BUILD_DIR)/smoke_test_a64

test-m0-x64: $(BUILD_DIR)/smoke_test_x64
	$(QEMU_X64) ./$(BUILD_DIR)/smoke_test_x64

test-conformance-a64: $(BUILD_DIR)/chai_a64
	python3 tests/run_conformance.py --bin ./$(BUILD_DIR)/chai_a64

test-conformance-x64: $(BUILD_DIR)/chai_x64
	python3 tests/run_conformance.py --bin ./$(BUILD_DIR)/chai_x64 --qemu $(QEMU_X64)

test-dyn-a64: $(BUILD_DIR)/chai_dyn_a64
	python3 tests/test_dyn_abi3.py ./$(BUILD_DIR)/chai_dyn_a64

ifeq ($(HOST_ABI),aapcs64)
test: test-m0-a64 test-m0-x64 test-conformance-a64 test-conformance-x64 test-dyn-a64
else
test: test-m0-x64 test-conformance-x64
endif

# Cross-runtime benchmark suite vs host CPython 3
$(BUILD_DIR)/bench_measure: bench/measure.asm | $(BUILD_DIR)
	$(SAPPHIRE) build --target $(HOST_ABI) -o $@ bench/measure.asm
	@chmod +x $@

bench: $(BUILD_DIR)/chai_a64 $(BUILD_DIR)/bench_measure
	python3 bench/run_bench.py --bin ./$(BUILD_DIR)/chai_a64 --measure ./$(BUILD_DIR)/bench_measure

# Dual-arch freestanding strict-W^X EXE1 smoke binaries
exe: $(CHAI_DEPS) tests/exe_smoke.asm | $(BUILD_DIR)
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) --emit exe --target aapcs64 --prune -o $(BUILD_DIR)/chai_smoke_a64.exe tests/exe_smoke.asm
	$(SAPPHIRE) build --opt $(SAPPHIRE_OPT) --emit exe --target sysv_x64 --prune -o $(BUILD_DIR)/chai_smoke_x64.exe tests/exe_smoke.asm

# Static multi-ABI Sapphire contract proofs
check: hydro
	$(SAPPHIRE) check --check-unemitted --failures-only --target sysv_x64,win64_x64,darwin_x64,aapcs64,win64_a64,darwin_a64 --contracts chai/rt.asm
	$(SAPPHIRE) check --check-unemitted --failures-only --target sysv_x64,win64_x64,darwin_x64,aapcs64,win64_a64,darwin_a64 --contracts chai/jit_rt.asm
	$(SAPPHIRE) check --emit exe --prune --failures-only --target sysv_x64,aapcs64,darwin_a64 --contracts tests/exe_smoke.asm
	$(SAPPHIRE) check --failures-only --target sysv_x64,aapcs64,darwin_a64 --contracts cli/chai.asm

clean:
	rm -rf $(BUILD_DIR)
