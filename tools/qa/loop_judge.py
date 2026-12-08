#!/usr/bin/env python3
"""my-survivors L0 judge: headless smoke + asset contract.

Exit code 0 = all checks pass. Writes tools/qa/judge-report.json.

Usage:
    python tools/qa/loop_judge.py            # full run
    python tools/qa/loop_judge.py --fast     # skip the 300-frame battle smoke
    python tools/qa/loop_judge.py --json     # print the report to stdout
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import shutil
import tempfile
import sys
import time
from pathlib import Path
from wave import Error as WaveError, open as open_wav

ROOT = Path(__file__).resolve().parents[2]
QA_DIR = ROOT / "tools" / "qa"
REPORT_PATH = QA_DIR / "judge-report.json"

GODOT = (os.environ.get("GODOT_BIN") or shutil.which("godot") or shutil.which("godot4")
         or "D:/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe")
TEST_ENV = dict(os.environ)
MANIFEST_PATH = ROOT / "assets" / "manifest.json"

# 编辑器插件的已知无害噪音（见 HANDOVER §3）
NOISE = re.compile(r"Out of bounds", re.IGNORECASE)
IMPORT_BAD = re.compile(r"Parse Error|Failed to load|non-existent", re.IGNORECASE)
RUNTIME_BAD = re.compile(r"SCRIPT ERROR|SHADER ERROR|no animation")

def asset_manifest():
    return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))["assets"]


def check_godot_test(name, marker, check_id, env=None):
    code, out, secs = run_godot(["--fixed-fps", "60", "--script", "res://" + name], env=env)
    bad = [line for line in out.splitlines() if RUNTIME_BAD.search(line)
           or ("ERROR:" in line and "Failed to read the root certificate store" not in line)]
    info = [line for line in out.splitlines() if marker in line]
    return {"id": check_id, "determinism": "assert", "pass": code == 0 and bool(info) and not bad,
            "bad_lines": bad[:10] or ([] if info else out.splitlines()[-10:]),
            "info": info, "seconds": round(secs, 1)}


def run_godot(args, timeout=100, env=None):
    cmd = [GODOT, "--headless", "--path", str(ROOT)] + args
    started = time.time()
    try:
        proc = subprocess.run(cmd, capture_output=True, timeout=timeout, env=env or TEST_ENV)
        out = (proc.stdout or b"").decode("utf-8", "replace") + (proc.stderr or b"").decode("utf-8", "replace")
        return proc.returncode, out, time.time() - started
    except subprocess.TimeoutExpired as exc:
        out = (exc.stdout or b"").decode("utf-8", "replace") if exc.stdout else ""
        return None, out, time.time() - started
    except FileNotFoundError:
        return "missing", "", time.time() - started


def check_import():
    code, out, secs = run_godot(["--import"])
    if code == "missing":
        return {"id": "headless-import", "determinism": "grep", "pass": False,
                "reason": "找不到 Godot 可执行文件，设置 GODOT_BIN 环境变量", "godot": GODOT}
    bad = [ln for ln in out.splitlines() if IMPORT_BAD.search(ln) and not NOISE.search(ln)]
    return {
        "id": "headless-import",
        "determinism": "grep",
        "pass": code == 0 and not bad,
        "exit_code": code,
        "bad_lines": bad[:10],
        "bad_count": len(bad),
        "seconds": round(secs, 1),
    }


def check_fx_entry():
    """震屏 / 定帧必须走 VFX 统一入口（VFX.shake / VFX.hitstop）。

    踩过：每只怪死亡都直接 Juice.shake(0.35) + Juice.hitstop(0.05)——
    trauma 制是累加的，连杀时被顶在 1.0（实测 51%~84% 的帧画面偏移 >4px = "一直在抖"），
    而 hitstop 让 6%~22% 的帧 time_scale 钉在 0（= "一直卡"）。
    统一入口才能统一强度（CAMERA_SHAKE_GAIN）与统一限流。
    """
    bad = []
    for path in sorted((ROOT / "scripts").rglob("*.gd")):
        if path.name == "VfxService.gd":
            continue
        for i, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            code = line.split("#", 1)[0]
            if "Juice.shake(" in code or "Juice.hitstop(" in code:
                bad.append("%s:%d" % (path.name, i))
    return {
        "id": "fx-entry",
        "determinism": "grep",
        "pass": not bad,
        "bad_count": len(bad),
        "bad_lines": ["绕开统一入口直接调 Juice：" + b for b in bad[:10]],
    }


def check_hero_columns():
    proc = subprocess.run([sys.executable, str(QA_DIR / "check_hero_columns.py")],
                          cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=20)
    output = proc.stdout.splitlines() + proc.stderr.splitlines()
    return {"id": "hero-columns", "determinism": "contract", "pass": proc.returncode == 0,
            "bad_lines": output if proc.returncode != 0 else [], "info": output if proc.returncode == 0 else []}


def check_font_coverage():
    """中文字体子集必须覆盖全仓用到的字符（漏字 = 界面出现豆腐块）。

    字体是子集化的（Web 首载瘦身），所以"改了中文文案忘了重新裁剪"必须被拦住。
    校验逻辑在 tools/subset_font.py --check（零依赖部分只有码位比对）。
    """
    script = ROOT / "tools" / "subset_font.py"
    if not script.exists():
        return {"id": "font-coverage", "determinism": "assert", "pass": True, "reason": "无子集脚本，跳过"}
    started = time.time()
    try:
        proc = subprocess.run([sys.executable, str(script), "--check"],
                              capture_output=True, cwd=str(ROOT), timeout=120)
        out = (proc.stdout or b"").decode("utf-8", "replace") + (proc.stderr or b"").decode("utf-8", "replace")
    except Exception as exc:  # noqa: BLE001
        return {"id": "font-coverage", "determinism": "assert", "pass": False,
                "reason": "跑不动 subset_font.py --check：%s" % exc}
    bad = [ln for ln in out.splitlines() if "SUBSET FAIL" in ln]
    return {
        "id": "font-coverage",
        "determinism": "assert",
        "pass": "SUBSET PASS" in out and not bad,
        "bad_count": len(bad),
        "bad_lines": bad[:5],
        "info": [ln.strip() for ln in out.splitlines() if "SUBSET PASS" in ln][:1],
        "seconds": round(time.time() - started, 1),
    }


def check_asset_contract():
    from PIL import Image
    problems = []
    checked = []
    manifest = asset_manifest()
    if len(manifest) != 75:
        problems.append("清单应含 75 项资源")
    for asset_id, asset in manifest.items():
        path = ROOT / "assets" / asset["path"]
        checked.append({"id": asset_id, "path": asset["path"]})
        try:
            if path.suffix == ".wav":
                with open_wav(str(path), "rb") as wav:
                    if wav.getnframes() <= 0 or wav.getframerate() <= 0:
                        problems.append(f"{asset_id}: 无音频帧")
                continue
            with Image.open(path) as img:
                if img.size != tuple(asset["size"]) or img.mode != asset["mode"]:
                    problems.append(f"{asset_id}: 原图尺寸或颜色模式与清单不符")
                if asset["category"] in {"hero", "mob"} and asset.get("grid"):
                    grid = asset["grid"]
                    alpha = img.getchannel("A")
                    width, height = grid["cell"]
                    for row in range(grid["rows"]):
                        for col in range(grid["cols"]):
                            box = (col * width, row * height, (col + 1) * width, (row + 1) * height)
                            if alpha.crop(box).getbbox() is None:
                                problems.append(f"{asset_id}: 第 {row + 1} 行第 {col + 1} 列为空")
            if asset_id.startswith("bg."):
                settings = path.with_suffix(".png.import").read_text(encoding="utf-8")
                if "compress/mode=1" not in settings or "compress/lossy_quality=0.88" not in settings:
                    problems.append(f"{asset_id}: 背景压缩参数已变化")
        except (OSError, ValueError, WaveError) as exc:
            problems.append(f"{asset_id}: {exc}")
    return {"id": "asset-source", "determinism": "contract", "pass": not problems,
            "checked": checked, "problems": problems}


def check_import_hygiene():
    sources = [p for p in ROOT.glob("assets/**/*") if p.suffix in {".png", ".wav"}]
    imports = list(ROOT.glob("assets/**/*.import"))
    orphans = [str(p.relative_to(ROOT)) for p in imports if not p.with_suffix("").exists()]
    missing = [str(p.relative_to(ROOT)) for p in sources if not Path(str(p) + ".import").exists()]
    return {
        "id": "import-hygiene",
        "determinism": "filesystem",
        "pass": not missing and not orphans,
        "asset_count": len(sources),
        "orphan_imports": orphans,
        "missing_imports": missing,
        "warnings": [f"孤儿 .import：{o}" for o in orphans],
    }


def check_boundaries():
    problems = []
    engine_bindings = re.compile(r"/root/Game|get_tree\(|get_node(?:_or_null)?\(|extends (?:Node|Area2D|CharacterBody2D)")
    for path in (ROOT / "scripts" / "core").glob("*.gd"):
        text = path.read_text(encoding="utf-8")
        if engine_bindings.search(text):
            problems.append(f"{path.name}: 核心层直接引用了场景树")
    for path in (ROOT / "scripts").rglob("*.gd"):
        if path.name == "AssetRegistry.gd":
            continue
        text = path.read_text(encoding="utf-8")
        if re.search(r'res://assets/(?!manifest\.json)', text):
            problems.append(f"{path.name}: 绕过 AssetRegistry 访问素材")
    return {"id": "layer-boundaries", "determinism": "filesystem",
            "pass": not problems, "problems": problems}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--fast", action="store_true", help="跳过 300 帧战斗冒烟")
    parser.add_argument("--json", action="store_true", help="把报告打到 stdout")
    args = parser.parse_args()

    with tempfile.TemporaryDirectory(prefix="no-retreat-qa-") as profile:
        # Settings and achievement regressions write records. Give them an isolated user://.
        TEST_ENV.update({"APPDATA": profile, "XDG_DATA_HOME": profile, "XDG_CONFIG_HOME": profile,
                         "NO_RETREAT_QA_SAVE": str(Path(profile) / "records.json")})
        checks = [
            check_import(),
            check_godot_test("tests/test_core_backend.gd", "CORE PASS", "core-backend"),
            check_godot_test("tests/test_asset_contract.gd", "ASSET PASS: 75/75", "asset-contract"),
        ]
        if not args.fast:
            checks.append(check_godot_test("tests/test_smoke_run.gd", "SMOKE PASS: 300", "battle-smoke"))
        for script, marker, key in [
            ("check_scripts", "SCRIPT_CHECK_LOADED=", "script-parse"),
            ("check_kill_credit", "KILLCHECK PASS", "kill-credit"),
            ("check_weapons", "WEAPONS PASS", "weapons-smoke"),
            ("check_skills", "SKILLS PASS", "skills-cast"),
            ("check_skill_slots", "SKILLSLOT PASS", "skill-slots"),
            ("check_characters", "CHARS PASS", "characters"),
            ("check_settings", "SETTINGS PASS", "settings-ui"),
            ("check_achievements", "ACHIEVE PASS", "achievements"),
            ("check_touch", "TOUCH PASS", "touch-controls"),
        ]:
            env = dict(TEST_ENV, MS_TOUCH="1") if key == "touch-controls" else TEST_ENV
            checks.append(check_godot_test(f"tools/qa/{script}.gd", marker, key, env))
        checks += [check_asset_contract(), check_hero_columns(), check_import_hygiene(), check_boundaries(),
                   check_fx_entry(), check_font_coverage()]

    failed = [c for c in checks if not c.get("pass")]
    warnings = [w for c in checks for w in c.get("warnings", [])]
    report = {
        "judge": "No Retreat Godot regression gate",
        "round_at": time.strftime("%Y-%m-%d %H:%M:%S"),
        "root": str(ROOT),
        "verdict": "pass" if not failed else "fail",
        "checks": checks,
        "warnings": warnings,
        "failed_checks": [c["id"] for c in failed],
        "next_action_for_build": None if not failed else "; ".join(
            f"{c['id']}: " + str(c.get("problems") or c.get("bad_lines") or c.get("missing")) for c in failed
        ),
    }

    QA_DIR.mkdir(parents=True, exist_ok=True)
    REPORT_PATH.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")

    for c in checks:
        mark = "PASS" if c.get("pass") else "FAIL"
        extra = ""
        if c["id"] == "kill-credit":
            extra = " (精确斩妖归属)"
        if c["id"] == "achievements":
            extra = " (13 项成就: 统计/解锁/不重复/成就页)"
        if c["id"] == "settings-ui":
            extra = " (设置菜单 3 滑杆 + 身份选择器)"
        if c["id"] == "skill-slots":
            extra = " (法宝替换原位 / 技能槽不错位)"
        if c["id"] == "characters":
            extra = " (4 身份的签名法宝、属性与外观)"
        if c["id"] == "skills-cast":
            extra = " (14 个神通逐个施放 + 融合门槛)"
        if c["id"] == "weapons-smoke":
            extra = " (6 把法宝被动/技能/进化/归属)"
            for line in c.get("info", [])[:2]:
                print(f"       {line}")
        if c["id"] == "fx-entry":
            extra = " (震屏/定帧统一入口)"
        if c["id"] == "touch-controls":
            extra = " (触屏摇杆/神通按钮)"
        if c["id"] == "font-coverage":
            extra = " (中文字体子集覆盖全仓文案)"
            for line in c.get("info", [])[:1]:
                print(f"       {line}")
        if c["id"] == "asset-source":
            extra = f" ({len(c.get('checked', []))} 项)"
        if c["id"] == "import-hygiene":
            extra = f" (资源={c.get('asset_count')}, 孤儿={len(c.get('orphan_imports', []))})"
        if c["id"] == "sprite-refs":
            extra = f" (引用 {c.get('ref_count', 0)} 个)"
        print(f"[{mark}] {c['id']}{extra}")
        for line in c.get("bad_lines", [])[:5]:
            print(f"       {line}")
        for p in c.get("problems", [])[:5]:
            print(f"       - {p}")
        for w in c.get("warnings", [])[:5]:
            print(f"       ! {w}")
    print(f"verdict={report['verdict']}  报告={REPORT_PATH}")

    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0 if report["verdict"] == "pass" else 1


if __name__ == "__main__":
    sys.exit(main())
