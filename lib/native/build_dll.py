import os
import shutil
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT_DIR: Path = Path(__file__).resolve().parents[2]


@dataclass(frozen=True)
class BuildTarget:
	name: str
	source: Path
	output: Path


TARGETS: list[BuildTarget] = [
	BuildTarget(
		name="screen_detect",
		source=ROOT_DIR / "lib" / "native" / "screen_detect.cpp",
		output=ROOT_DIR / "scripts" / "bin" / "screen_detect.dll",
	),
]


class DllBuilder:
	def __init__(self, targets: list[BuildTarget]) -> None:
		self.targets: list[BuildTarget] = targets
		self.compiler_kind, self.compiler_path = self._detect_compiler()
		self.vcvars_path = self._find_vcvars() if self.compiler_kind == "cl" else None

	def _detect_compiler(self) -> tuple[str, str]:
		cl_path = shutil.which("cl")
		if cl_path:
			return "cl", cl_path

		msvc_glob_roots: list[Path] = [
			Path(os.environ.get("ProgramFiles", r"C:\Program Files"))
			/ "Microsoft Visual Studio",
			Path(os.environ.get("ProgramFiles(x86)", r"C:\Program Files (x86)"))
			/ "Microsoft Visual Studio",
		]
		for root in msvc_glob_roots:
			if not root.exists():
				continue
			for cl_path in root.glob("*/*/VC/Tools/MSVC/*/bin/Hostx64/x64/cl.exe"):
				return "cl", str(cl_path)

		for exe in ("g++", "clang++", "zig"):
			found: str | None = shutil.which(exe)
			if found:
				return exe, found

		zig_root: Path = Path(os.environ.get("LOCALAPPDATA", "")) / "Programs" / "zig"
		if zig_root.exists():
			for zig_exe in zig_root.rglob("zig.exe"):
				return "zig", str(zig_exe)

		return "", ""

	def _find_vcvars(self) -> Path | None:
		for parent in Path(self.compiler_path).parents:
			candidate = parent / "Auxiliary" / "Build" / "vcvars64.bat"
			if candidate.exists():
				return candidate
		return None

	def _build_command(self, target: BuildTarget, out_path: Path) -> list[str]:
		src: str = str(target.source)
		out: str = str(out_path)
		return [
			self.compiler_path,
			"/nologo",
			"/O2",
			"/std:c++17",
			"/EHsc",
			"/LD",
			f"/Fo{out_path.with_suffix('.obj')}",
			src,
			"/link",
			f"/IMPLIB:{out_path.with_suffix('.lib')}",
			f"/OUT:{out}",
		]

	@staticmethod
	def _remove_build_intermediates(tmp_out: Path) -> None:
		for suffix in (".dll", ".lib", ".exp", ".obj"):
			path = tmp_out.with_suffix(suffix)
			if path.exists():
				try:
					path.unlink()
				except OSError:
					pass

	def compile_target(self, target: BuildTarget) -> bool:
		if not target.source.exists():
			print(f"[ERROR] Source not found: {target.source}")
			return False

		target.output.parent.mkdir(parents=True, exist_ok=True)
		tmp_out: Path = target.output.with_suffix(".tmp.dll")
		self._remove_build_intermediates(tmp_out)
		cmd: list[str] = self._build_command(target, tmp_out)
		print(f"[BUILD] {target.name} ({self.compiler_kind}) -> {target.output.name}")

		try:
			if self.vcvars_path:
				command = (
					f'call "{self.vcvars_path}" >nul && {subprocess.list2cmdline(cmd)}'
				)
				result = subprocess.run(
					command,
					cwd=str(ROOT_DIR),
					check=False,
					shell=True,
				)
			else:
				result = subprocess.run(cmd, cwd=str(ROOT_DIR), check=False)
			if result.returncode != 0:
				print(f"[FAIL] {target.name} exited with code {result.returncode}")
				return False
			os.replace(tmp_out, target.output)
		except Exception as exc:
			print(f"[ERROR] Failed to build {target.name}: {exc}")
			return False
		finally:
			self._remove_build_intermediates(tmp_out)

		print(f"[OK] Built {target.output}")
		return True

	def run(self, filter_names: list[str]) -> int:
		if not self.compiler_kind:
			print("[ERROR] Visual Studio C++ Build Tools (cl.exe) were not found.")
			return 1
		if self.compiler_kind != "cl":
			print("[ERROR] Native DLLs must be built with the MSVC compiler.")
			return 1
		if not self.vcvars_path and not shutil.which("cl"):
			print(
				"[ERROR] Visual Studio environment setup script (vcvars64.bat) was not found."
			)
			return 1

		selected: list[BuildTarget] = [
			t for t in self.targets if not filter_names or t.name in filter_names
		]
		if not selected:
			print(f"[ERROR] No matching targets for: {', '.join(filter_names)}")
			return 1

		all_ok: bool = True
		for target in selected:
			if not self.compile_target(target):
				all_ok = False

		return 0 if all_ok else 1


def main() -> int:
	builder = DllBuilder(TARGETS)
	return builder.run(sys.argv[1:])


if __name__ == "__main__":
	sys.exit(main())
