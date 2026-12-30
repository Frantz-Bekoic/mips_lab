"""Check mips_meta against the 101-160 programs using Icarus Verilog."""

import argparse
import csv
import json
import shutil
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
OUT = ROOT / 'meta_results'
MASK = 0xFFFFFFFF
NAMES = {0: '$zero', **{i + 8: f'$t{i}' for i in range(4)},
         **{i + 16: f'$s{i}' for i in range(8)}}


def signed(x: int) -> int:
    return x - 2**32 if x >> 31 else x


def decode(pc: int, word: int, rf: list[int]) -> tuple[str, int, int, int]:
    """Return assembly, next PC, destination (0 for no write), and write data."""
    op, fn = word >> 26, word & 63
    rs, rt, rd, sh = [(word >> n) & 31 for n in (21, 16, 11, 6)]
    a, b = rf[rs], rf[rt]
    s, t = NAMES[rs], NAMES[rt]
    imm = (word & 32767) - (word & 32768)
    nxt = pc + 4
    if op == 8:
        return f'addi {t},{s},{imm}', nxt, rt, (a + imm) & MASK
    if op in (4, 5):
        target = nxt + imm * 4
        name = 'beq' if op == 4 else 'bne'
        take = (a == b) if op == 4 else (a != b)
        return f'{name} {s},{t},0x{target:02x}', target if take else nxt, 0, 0
    if op == 2:
        target = (nxt & 0xF0000000) | ((word & 0x3FFFFFF) << 2)
        return f'j 0x{target:02x}', target, 0, 0
    if op == 0:
        name, result = {
            0: ('sll', b << sh), 2: ('srl', b >> sh), 32: ('add', a + b),
            36: ('and', a & b), 37: ('or', a | b), 38: ('xor', a ^ b),
            39: ('nor', ~(a | b)), 42: ('slt', int(signed(a) < signed(b))),
        }[fn]
        args = f'{t},{sh}' if fn in (0, 2) else f'{s},{t}'
        return f'{name} {NAMES[rd]},{args}', nxt, rd, result & MASK
    raise ValueError(f'Unsupported instruction {word:08x} at {pc:08x}')


def reference(words: list[int]) -> tuple[list, list[int], str]:
    # None of these 12 instructions accesses data memory, so PC and RF fully define state.
    rf = [0] * 32
    pc = 0
    seen = set()
    trace = []
    while pc != len(words) * 4:
        state = (pc, tuple(rf))
        if state in seen:
            return trace, rf, 'repeated_state'
        seen.add(state)
        word = words[pc // 4]
        asm, nxt, dst, data = decode(pc, word, rf)
        if dst:
            rf[dst] = data
        trace.append((pc, word, asm, nxt, dst, data, rf[23]))
        pc = nxt
    return trace, rf, 'end_of_program'


def save_json(path: Path, data: object) -> None:
    path.write_text(json.dumps(data, indent=2) + '\n')


def run_case(simulator: Path, case: int, detail: bool) -> dict:
    src = ROOT / f'test_source/{case}/IMM_mips_{case}.txt'
    words = [int(x, 16) for x in src.read_text().split()]
    trace, final_rf, reason = reference(words)
    steps = len(trace)
    folder = OUT / str(case)
    folder.mkdir(parents=True, exist_ok=True)
    # The current ROM opens test_meta.bat relative to vvp's working directory.
    work = simulator.parent
    image = work / 'test_meta.bat'
    image.write_text(''.join(f'{w:08x}\n' for w in words + [0] * (64 - len(words))))
    listing = 'PC  Code      Assembly (targets in bytes)\n' + ''.join(
        f'{4*i:02x}  {w:08x}  {decode(4*i, w, [0]*32)[0]}\n' for i, w in enumerate(words))
    (folder / 'disassembly.txt').write_text(listing)
    cmd = ['vvp', '-N', simulator, f'+steps={steps}']
    sim = subprocess.run(cmd, cwd=work, stdout=subprocess.PIPE, text=True)
    if sim.returncode:
        raise SystemExit(f'FAIL meta {case}\n{sim.stdout}')
    shutil.copyfile(image, folder / 'program.hex')
    shutil.copyfile(work / 'wave.vcd', folder / 'wave.vcd')
    rows = [line.split()[1:] for line in sim.stdout.splitlines() if line.startswith('STEP ')]
    regs = dict(line.split()[1:] for line in sim.stdout.splitlines() if line.startswith('REG '))
    memory = dict(line.split()[1:] for line in sim.stdout.splitlines() if line.startswith('MEM '))
    if len(rows) != steps:
        raise SystemExit(f'{case}: expected {steps} steps, got {len(rows)}')
    mismatches = []
    fields = 'PC Instr PCNext MemWrite RegWrite RegWrA RegWrD Branch Jump Zero SrcA SrcB ALUResult PC_after RF_dest_after s7_after'.split()
    records = []
    if detail:
        print(listing)
        print('\nStep Edge(ns) PC  Assembly             Next Write          $s7(after)')
    for i, (row, ref) in enumerate(zip(rows, trace), 1):
        pc, word, asm, nxt, dst, data, s7 = ref
        actual = dict(zip(fields, row, strict=True))
        expected = dict(PC=f'{pc:08x}', Instr=f'{word:08x}', PCNext=f'{nxt:08x}',
                        MemWrite='0', RegWrite=str(int(dst != 0)), PC_after=f'{nxt:08x}',
                        Branch=str(int(word >> 26 in (4, 5) and nxt != pc+4)),
                        Jump=str(int(word >> 26 == 2)), s7_after=f'{s7:08x}')
        write = '-'
        if dst:
            expected.update(RegWrA=str(dst), RegWrD=f'{data:08x}', RF_dest_after=f'{data:08x}')
            write = f'{NAMES[dst]}={data:08x}'
        errors = [f'{key}: expected {val}, got {actual[key]}' for key, val in expected.items()
                  if actual[key] != val]
        if errors:
            mismatches.append(f'step {i} PC={pc:02x} {asm}: ' + '; '.join(errors))
        records.append([i, i*10, asm, *row, write, f'{nxt:08x}', f'{s7:08x}', '; '.join(errors)])
        if detail:
            print(f'{i:4} {i*10:8} {pc:02x}  {asm:20} {nxt:02x}   {write:14} {actual["s7_after"]}')
    with (folder / 'trace.csv').open('w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['step', 'edge_ns', 'expected_asm', *fields, 'expected_write',
                         'expected_next', 'expected_s7', 'errors'])
        writer.writerows(records)
    expected_regs = {str(i): f'{value:08x}' for i, value in enumerate(final_rf)}
    for reg, value in expected_regs.items():
        if regs[reg] != value:
            mismatches.append(f'RF[{reg}]: expected {value}, got {regs[reg]}')
    if memory:
        mismatches.append(f'Expected zero data RAM, got {memory}')
    status = 'FAIL' if mismatches else 'PASS'
    result = dict(id=str(case), file=src.name, instructions=len(words), cycles=steps,
                  executed_instructions=len(rows), status=status, mismatches=mismatches,
                  stop_reason=reason, final_pc=actual['PC_after'], expected_final_pc=f'{nxt:08x}',
                  expected_registers=expected_regs, actual_registers=regs,
                  expected_nonzero_memory={}, actual_nonzero_memory=memory)
    save_json(folder / 'result.json', result)
    print(f'{status} meta {case}  steps={steps}  PC={result["final_pc"]}  $s7={regs["23"]}')
    if mismatches:
        print(mismatches[0])
    return result


def summarize(results: list[dict]) -> None:
    save_json(OUT / 'results.json', results)
    count = sum(r['status'] == 'PASS' for r in results)
    total = sum(r['cycles'] for r in results)
    title = f'meta: {count}/{len(results)} PASS, {total} cycles'
    print(title)
    lines = [f'# {title}', '', '[操作指南](README.md) · [完整结果](results.json) · [表格](summary.csv)', '',
             '每行链接到该用例。PC 和 $s7 均为最后一次有效上升沿后的十六进制值。', '',
             '|编号|机器码行数|执行拍数|最后上升沿 (ns)|PC|$s7|状态|资料|',
             '|---|---:|---:|---:|---|---|---|---|']
    with (OUT / 'summary.csv').open('w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['id','instructions','cycles','edge_ns','final_pc','s7','status','mismatches'])
        for r in results:
            k = r['id']
            vals = [r['instructions'], r['cycles'], r['cycles']*10, r['final_pc'],
                    r['actual_registers']['23'], r['status']]
            writer.writerow([k, *vals, len(r['mismatches'])])
            lines.append(f'|[{k}]({k}/result.json)|' + '|'.join(map(str, vals)) +
                         f'|[反汇编]({k}/disassembly.txt) · [逐拍]({k}/trace.csv) · [波形]({k}/wave.vcd)|')
    (OUT / 'summary.md').write_text('\n'.join(lines) + '\n')


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('case', type=int, nargs='?', help='101-160; omit to check all')
    args = parser.parse_args()
    cases = range(101, 161)
    if args.case is not None:
        if args.case not in cases:
            parser.error('case must be 101-160')
        cases = [args.case]
    with TemporaryDirectory() as tmp:
        simulator = Path(tmp) / 'sim'
        subprocess.run(['iverilog', '-g2012', '-s', 'tb_source', '-o', simulator,
                        'mips_meta.v', HERE / 'tb_source.v'], cwd=ROOT / 'meta', check=True)
        results = [run_case(simulator, case, args.case is not None) for case in cases]
    if args.case is None:
        summarize(results)
    if any(r['status'] == 'FAIL' for r in results):
        raise SystemExit(1)


if __name__ == '__main__':
    main()
