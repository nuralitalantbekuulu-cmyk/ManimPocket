"""Strict AST security validator and voiceover extractor for ManimPocket.

Runs on the backend BEFORE any code enters the air-gapped Docker renderer.
"""

from __future__ import annotations

import ast
from dataclasses import dataclass, field


ALLOWED_IMPORTS: frozenset[str] = frozenset(
    {
        "manim",
        "manim_voiceover",
        "numpy",
        "math",
        "random",
        "itertools",
        "functools",
        "typing",
    }
)

FORBIDDEN_IMPORTS: frozenset[str] = frozenset(
    {
        "os",
        "sys",
        "subprocess",
        "socket",
        "shutil",
        "pathlib",
        "urllib",
        "http",
        "requests",
        "httpx",
        "ctypes",
        "pickle",
        "marshal",
        "importlib",
        "builtins",
        "multiprocessing",
        "threading",
        "asyncio",
        "signal",
        "tempfile",
        "glob",
    }
)

FORBIDDEN_CALL_NAMES: frozenset[str] = frozenset(
    {
        "open",
        "__import__",
        "eval",
        "exec",
        "compile",
        "globals",
        "locals",
        "vars",
        "getattr",
        "setattr",
        "delattr",
        "input",
        "breakpoint",
    }
)

FORBIDDEN_DUNDER_ATTRS: frozenset[str] = frozenset(
    {
        "__class__",
        "__base__",
        "__bases__",
        "__subclasses__",
        "__mro__",
        "__globals__",
        "__builtins__",
        "__code__",
        "__closure__",
        "__dict__",
    }
)


@dataclass(frozen=True)
class VoiceoverSegmentSpec:
    index: int
    text: str
    lineno: int


@dataclass(frozen=True)
class ValidationResult:
    is_safe: bool
    errors: list[str] = field(default_factory=list)
    scene_classes: list[str] = field(default_factory=list)
    voiceover_segments: list[VoiceoverSegmentSpec] = field(default_factory=list)


class _ManimSecurityVisitor(ast.NodeVisitor):
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.scene_classes: list[str] = []
        self.voiceover_segments: list[VoiceoverSegmentSpec] = []

    def visit_Import(self, node: ast.Import) -> None:
        for alias in node.names:
            root = alias.name.split(".")[0]
            if root in FORBIDDEN_IMPORTS or root not in ALLOWED_IMPORTS:
                self.errors.append(
                    f"Line {node.lineno}: запрещённый импорт '{alias.name}'."
                )
        self.generic_visit(node)

    def visit_ImportFrom(self, node: ast.ImportFrom) -> None:
        if node.level and node.level > 0:
            self.errors.append(
                f"Line {node.lineno}: относительные импорты запрещены."
            )
            return
        module = node.module or ""
        root = module.split(".")[0]
        if root in FORBIDDEN_IMPORTS or root not in ALLOWED_IMPORTS:
            self.errors.append(
                f"Line {node.lineno}: запрещённый импорт из '{module}'."
            )
        self.generic_visit(node)

    def visit_Call(self, node: ast.Call) -> None:
        if isinstance(node.func, ast.Name) and node.func.id in FORBIDDEN_CALL_NAMES:
            self.errors.append(
                f"Line {node.lineno}: запрещённый вызов '{node.func.id}()'."
            )
        if isinstance(node.func, ast.Attribute) and node.func.attr == "voiceover":
            text_value = self._extract_voiceover_text(node)
            if text_value is not None:
                self.voiceover_segments.append(
                    VoiceoverSegmentSpec(
                        index=len(self.voiceover_segments),
                        text=text_value,
                        lineno=node.lineno,
                    )
                )
        self.generic_visit(node)

    def visit_Attribute(self, node: ast.Attribute) -> None:
        if node.attr in FORBIDDEN_DUNDER_ATTRS:
            self.errors.append(
                f"Line {node.lineno}: доступ к служебному атрибуту '{node.attr}' запрещён."
            )
        self.generic_visit(node)

    def visit_ClassDef(self, node: ast.ClassDef) -> None:
        base_names = []
        for base in node.bases:
            if isinstance(base, ast.Name):
                base_names.append(base.id)
            elif isinstance(base, ast.Attribute):
                base_names.append(base.attr)
        if any(
            name in {"Scene", "VoiceoverScene", "ThreeDScene", "MovingCameraScene"}
            for name in base_names
        ):
            self.scene_classes.append(node.name)
        self.generic_visit(node)

    @staticmethod
    def _extract_voiceover_text(node: ast.Call) -> str | None:
        for kw in node.keywords:
            if kw.arg == "text" and isinstance(kw.value, ast.Constant) and isinstance(
                kw.value.value, str
            ):
                return kw.value.value.strip()
        if (
            node.args
            and isinstance(node.args[0], ast.Constant)
            and isinstance(node.args[0].value, str)
        ):
            return node.args[0].value.strip()
        return None


def validate_manim_source(source: str, *, max_length: int = 24_000) -> ValidationResult:
    """Parse and validate user Manim Python code without executing it."""
    if not source or not source.strip():
        return ValidationResult(is_safe=False, errors=["Код сцены пуст."])
    if len(source) > max_length:
        return ValidationResult(
            is_safe=False,
            errors=[f"Превышен лимит длины кода ({max_length} символов)."],
        )

    try:
        tree = ast.parse(source)
    except SyntaxError as exc:
        return ValidationResult(
            is_safe=False,
            errors=[f"SyntaxError на строке {exc.lineno}: {exc.msg}"],
        )

    visitor = _ManimSecurityVisitor()
    visitor.visit(tree)

    if not visitor.scene_classes:
        visitor.errors.append(
            "Не найден класс сцены (наследник Scene, VoiceoverScene или ThreeDScene)."
        )

    return ValidationResult(
        is_safe=len(visitor.errors) == 0,
        errors=visitor.errors,
        scene_classes=visitor.scene_classes,
        voiceover_segments=visitor.voiceover_segments,
    )
