#!/usr/bin/env python3
"""Portable Chinese GUI for the Win7 AMD APU patch generator."""

from __future__ import annotations

import contextlib
import hashlib
import io
from pathlib import Path
import sys

import patch_driver


APP_TITLE = "Win7 AMD APU 补丁生成器"
EXPECTED_SOURCE = patch_driver.SUPPORTED_SOURCE_SHA256


def resource_path(name: str) -> Path:
    root = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parent))
    return root / name


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest().upper()


def build(source: Path, output: Path) -> str:
    source = source.resolve()
    output = output.resolve()
    if source == output:
        raise RuntimeError("输出文件不能覆盖原版驱动，请换一个保存位置。")
    if not source.is_file():
        raise RuntimeError("没有找到所选的原版 amdkmdag.sys。")

    actual = sha256(source)
    if actual != EXPECTED_SOURCE:
        raise RuntimeError(
            "原版驱动版本不匹配，已安全停止。\n\n"
            f"实际 SHA-256：\n{actual}\n\n"
            f"需要 SHA-256：\n{EXPECTED_SOURCE}\n\n"
            "请选择 Radeon iCafe 21.11.1 Win7 x64 APU 包中的原版 amdkmdag.sys。"
        )

    hook = resource_path("aero_local_segment_hooks.bin")
    if not hook.is_file():
        raise RuntimeError("程序内置的补丁数据缺失，请重新下载完整压缩包。")

    old_argv = sys.argv[:]
    captured = io.StringIO()
    try:
        sys.argv = ["patch_driver.py", str(source), str(hook), str(output)]
        with contextlib.redirect_stdout(captured):
            patch_driver.main()
    finally:
        sys.argv = old_argv

    return captured.getvalue().strip()


def run_gui() -> int:
    import tkinter as tk
    from tkinter import filedialog, messagebox, ttk

    root = tk.Tk()
    root.title(APP_TITLE)
    root.geometry("720x430")
    root.minsize(680, 410)

    source_var = tk.StringVar()
    output_var = tk.StringVar()
    status_var = tk.StringVar(value="请选择原版 amdkmdag.sys。")

    frame = ttk.Frame(root, padding=22)
    frame.pack(fill="both", expand=True)

    ttk.Label(frame, text=APP_TITLE, font=("Microsoft YaHei UI", 17, "bold")).pack(
        anchor="w"
    )
    ttk.Label(
        frame,
        text=(
            "适用于指定 Radeon iCafe 21.11.1 Win7 x64 APU 驱动。\n"
            "程序会先校验原文件，版本不对就停止，不会修改原文件。"
        ),
        font=("Microsoft YaHei UI", 10),
        justify="left",
    ).pack(anchor="w", pady=(8, 18))

    source_row = ttk.Frame(frame)
    source_row.pack(fill="x")
    ttk.Label(source_row, text="1. 原版驱动", width=13).pack(side="left")
    ttk.Entry(source_row, textvariable=source_var).pack(
        side="left", fill="x", expand=True, padx=(0, 8)
    )

    def choose_source() -> None:
        selected = filedialog.askopenfilename(
            title="选择原版 amdkmdag.sys",
            filetypes=(("AMD 显示驱动", "amdkmdag.sys"), ("SYS 文件", "*.sys")),
        )
        if not selected:
            return
        source_var.set(selected)
        source = Path(selected)
        output_var.set(str(source.with_name("amdkmdag-patched-unsigned.sys")))
        status_var.set("已选择原版驱动，可以生成补丁。")

    ttk.Button(source_row, text="选择…", command=choose_source).pack(side="right")

    output_row = ttk.Frame(frame)
    output_row.pack(fill="x", pady=(13, 0))
    ttk.Label(output_row, text="2. 输出文件", width=13).pack(side="left")
    ttk.Entry(output_row, textvariable=output_var).pack(
        side="left", fill="x", expand=True, padx=(0, 8)
    )

    def choose_output() -> None:
        initial = output_var.get() or "amdkmdag-patched-unsigned.sys"
        selected = filedialog.asksaveasfilename(
            title="保存未签名补丁驱动",
            initialfile=Path(initial).name,
            defaultextension=".sys",
            filetypes=(("SYS 文件", "*.sys"),),
        )
        if selected:
            output_var.set(selected)

    ttk.Button(output_row, text="另存为…", command=choose_output).pack(side="right")

    ttk.Separator(frame).pack(fill="x", pady=20)

    def generate() -> None:
        if not source_var.get().strip():
            messagebox.showwarning(APP_TITLE, "请先选择原版 amdkmdag.sys。")
            return
        if not output_var.get().strip():
            messagebox.showwarning(APP_TITLE, "请选择输出文件的位置。")
            return
        try:
            status_var.set("正在校验并生成，请稍候……")
            root.update_idletasks()
            output = Path(output_var.get())
            build(Path(source_var.get()), output)
            digest = sha256(output)
        except Exception as exc:
            status_var.set("生成失败，原文件没有被修改。")
            messagebox.showerror(APP_TITLE, str(exc))
            return

        status_var.set("生成成功。下一步请选择一种有效的 Win7 驱动加载方式。")
        messagebox.showinfo(
            APP_TITLE,
            "补丁驱动已生成：\n\n"
            f"{output.resolve()}\n\n"
            f"SHA-256：\n{digest}\n\n"
            "注意：这是未签名驱动，不能直接安装。补丁不限制测试模式；"
            "请按压缩包里的《普通用户使用说明》选择测试签名、正式签名或"
            "仅当次启动的 F8 临时方式，并完成离线替换和恢复准备。",
        )

    ttk.Button(frame, text="3. 生成补丁驱动", command=generate).pack(
        anchor="center", ipadx=28, ipady=8
    )
    ttk.Label(
        frame,
        textvariable=status_var,
        font=("Microsoft YaHei UI", 10),
        foreground="#1f5f99",
        wraplength=650,
        justify="center",
    ).pack(fill="x", pady=(18, 8))
    ttk.Label(
        frame,
        text=(
            "本工具不包含 AMD 驱动，也不绕过签名。只在可恢复的 Win7 克隆、VHD 或备用系统测试。"
        ),
        font=("Microsoft YaHei UI", 9),
        foreground="#666666",
        wraplength=650,
        justify="center",
    ).pack(fill="x", side="bottom")

    root.mainloop()
    return 0


def command_line() -> int:
    """Hidden deterministic path used to verify the packaged executable."""
    if len(sys.argv) not in (4, 6) or sys.argv[1] != "--patch":
        return run_gui()
    source = Path(sys.argv[2])
    output = Path(sys.argv[3])
    status_file = None
    if len(sys.argv) == 6:
        if sys.argv[4] != "--status-file":
            raise RuntimeError("unknown packaged-test option")
        status_file = Path(sys.argv[5])
    try:
        details = build(source, output)
        status = f"OK\n{details}\n"
        code = 0
    except Exception as exc:
        status = f"ERROR\n{exc}\n"
        code = 1
    if status_file:
        status_file.write_text(status, encoding="utf-8")
    return code


if __name__ == "__main__":
    raise SystemExit(command_line())
