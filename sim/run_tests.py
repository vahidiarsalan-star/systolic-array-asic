#!/usr/bin/env python3
"""Run the RTL regression with Icarus Verilog and Python's standard library."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import random
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "verification"


def source_hash():
    digest = hashlib.sha256()
    for folder in ("rtl", "tb", "sim"):
        for path in sorted((ROOT / folder).glob("*")):
            if path.suffix in (".v", ".sv", ".py"):
                digest.update(path.relative_to(ROOT).as_posix().encode() + b"\0")
                digest.update(path.read_bytes().replace(b"\r\n", b"\n") + b"\0")
    return digest.hexdigest()


def command(args, log_name, marker=None):
    try:
        run = subprocess.run([str(x) for x in args], cwd=OUT, text=True,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120)
    except subprocess.TimeoutExpired as exc:
        output = exc.stdout or b""
        if isinstance(output, bytes):
            output = output.decode(errors="replace")
        (OUT / (log_name + ".log")).write_text(output + "\nTIMEOUT\n", encoding="utf-8")
        raise RuntimeError(log_name + ": timeout") from exc
    output = run.stdout.replace(str(ROOT), "<repo>").replace(ROOT.as_posix(), "<repo>")
    (OUT / (log_name + ".log")).write_text(output, encoding="utf-8")
    if run.returncode != 0 or (marker and marker not in output):
        raise RuntimeError(f"{log_name}: exit={run.returncode}\n{output}")
    return output


def compile_tb(top, files, parameters=(), tag=None):
    name = tag or top
    binary = OUT / (name + ".vvp")
    command(["iverilog", "-g2012", "-s", top,
             *[f"-P{top}.{p}" for p in parameters], "-o", binary,
             *[ROOT / "rtl" / f for f in files], ROOT / "tb" / (top + ".sv")],
            "compile_" + name)
    return binary


def vectors(n, seed, path):
    rng = random.Random(seed)
    def rand_matrix():
        return [[rng.randrange(-128, 128) for _ in range(n)] for _ in range(n)]
    zeros = [[0]*n for _ in range(n)]
    identity = [[int(i == j) for j in range(n)] for i in range(n)]
    negative_identity = [[-int(i == j) for j in range(n)] for i in range(n)]
    minimum = [[-128]*n for _ in range(n)]
    maximum = [[127]*n for _ in range(n)]
    signature = [[i*n+j-32 for j in range(n)] for i in range(n)]
    # Cases 6 and 7 also abort partial work with reset and clear in the TB.
    cases = [(zeros, rand_matrix()), (identity, rand_matrix()),
             (rand_matrix(), negative_identity), (minimum, minimum),
             (minimum, maximum), (signature, identity),
             (rand_matrix(), rand_matrix()), (rand_matrix(), rand_matrix())]
    cases += [(rand_matrix(), rand_matrix()) for _ in range(64)]
    lines = []
    for a, b in cases:
        expected = [[sum(a[i][k]*b[k][j] for k in range(n)) for j in range(n)] for i in range(n)]
        for matrix in (a, b, expected):
            lines.extend(f"{value & 0xffffffff:08x}\n" for row in matrix for value in row)
    path.write_text("".join(lines), encoding="ascii")
    return len(cases)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    for tool in ("iverilog", "vvp"):
        if not shutil.which(tool):
            parser.error(f"{tool} must be on PATH")
    OUT.mkdir(parents=True, exist_ok=True)
    summary = {"generated_utc": datetime.now(timezone.utc).isoformat(),
               "source_sha256": source_hash(), "status": "RUNNING",
               "tools": {"python": sys.version.split()[0]}, "results": []}
    def run(name, binary, marker, extra=(), **metrics):
        command(["vvp", binary, *extra], name, marker)
        summary["results"].append({"test": name, "status": "PASS", **metrics})
        print("PASS " + name, flush=True)
    try:
        summary["tools"]["iverilog"] = command(["iverilog", "-V"], "iverilog_version").splitlines()[0]
        core = ["systolic_array.v"]
        for n in (4, 8):
            top = f"tb_systolic_array_{n}x{n}"
            binary = compile_tb(top, core + [f"systolic_array_{n}x{n}.v"])
            run(f"baseline_{n}x{n}", binary, f"PASS: signed INT8 {n}x{n}",
                matrix_products=1, scalar_results=n*n)
        board = core + ["systolic_array_8x8.v", "uart_rx_8n1.v", "uart_tx_8n1.v", "tang_primer_20k_top.v"]
        binary = compile_tb("tb_tang_primer_20k_top", board)
        run("uart_to_array", binary, "PASS: Tang Primer", matrix_products=1, scalar_results=64)
        for n in (4, 8):
            binary = compile_tb("tb_array_regression", core, [f"N={n}"], f"array_{n}x{n}")
            for seed in (1, 42, 2026):
                name = f"array_{n}x{n}_seed_{seed}"
                vector_file = OUT / (name + ".hex")
                count = vectors(n, seed, vector_file)
                run(name, binary, f"PASS: array regression N={n} cases={count}",
                    [f"+VECTORS={vector_file.name}"], seed=seed,
                    matrix_products=count, scalar_results=count*n*n)
        for divisor in (16, 234):
            name = f"uart_divisor_{divisor}"
            binary = compile_tb("tb_uart", ["uart_rx_8n1.v", "uart_tx_8n1.v"], [f"DIV={divisor}"], name)
            run(name, binary, f"PASS: UART divisor={divisor} bytes=256", byte_values=256)
        summary["status"] = "PASS"
    except (RuntimeError, OSError) as exc:
        summary["status"] = "FAIL"
        summary["error"] = str(exc)
        print(exc, file=sys.stderr)
    finally:
        summary["totals"] = {"suites_passed": len(summary["results"]),
                             **{key: sum(r.get(key, 0) for r in summary["results"])
                                for key in ("matrix_products", "scalar_results", "byte_values")}}
        (OUT / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    if summary["status"] != "PASS":
        return 1
    print(f"{len(summary['results'])} suites passed; "
          f"{summary['totals']['matrix_products']} matrix products; "
          f"{summary['totals']['scalar_results']} scalar results")
    return 0


if __name__ == "__main__":
    sys.exit(main())
