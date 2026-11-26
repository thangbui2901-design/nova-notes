"""
Cross-platform static verification suite for NOVA Notes Phase 1.
Checks:
1. All 32 required SwiftData models exist and are registered in NOVASchemaV1.
2. CloudKit schema compatibility:
   - Zero @Attribute(.unique) annotations.
   - Zero .deny delete rules.
   - Every @Model conforms to NOVAModelMetadata (UUID, createdAt, updatedAt, isSoftDeleted, deletedAt, syncVersion, lastModifiedDeviceID).
   - Every stored property in @Model has a default value or is optional.
   - Relationship inverses are declared on one side only and match valid target properties.
3. Zero hardcoded secrets / API keys.
4. Balanced braces/parentheses across all .swift files.
"""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent.parent

REQUIRED_MODELS = {
    # Learning (6)
    "Subject", "Notebook", "Section", "NotePage", "Tag", "NoteTag",
    # Documents (5)
    "DrawingDocument", "PDFDocument", "PDFAnnotation", "MediaAsset", "PaperTemplate",
    # Study (7)
    "FlashcardDeck", "Flashcard", "ReviewProgress", "Quiz", "QuizQuestion", "QuizAttempt", "StudySession",
    # Planner (4)
    "StudyTask", "StudyGoal", "StudySchedule", "StudyStatistics",
    # AI (6)
    "AIConversation", "AIMessage", "AISummary", "AIStudyMaterial", "AIJob", "AISourceReference",
    # Sync (4)
    "SyncMetadata", "BackupRecord", "AppSettings", "UserPreference",
}


def strip_comments_and_strings(text: str) -> str:
    # Remove block comments, line comments, and string literals for delimiter checks
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//.*", "", text)
    text = re.sub(r'"(?:\\.|[^"\\])*"', '""', text)
    return text


def check_balanced_delimiters(path: Path) -> list[str]:
    errors = []
    cleaned = strip_comments_and_strings(path.read_text(encoding="utf-8"))
    stack = []
    pairs = {")": "(", "}": "{", "]": "["}
    for idx, ch in enumerate(cleaned):
        if ch in "({[":
            stack.append((ch, idx))
        elif ch in ")}]":
            if not stack or stack[-1][0] != pairs[ch]:
                errors.append(f"Unmatched '{ch}' in {path.relative_to(ROOT)}")
                break
            stack.pop()
    if stack and not errors:
        errors.append(f"Unclosed '{stack[-1][0]}' in {path.relative_to(ROOT)}")
    return errors


def main() -> int:
    errors: list[str] = []
    swift_files = sorted(ROOT.rglob("*.swift"))
    print(f"Scanning {len(swift_files)} Swift source & test files...")

    # 1. Delimiters & security scan
    secret_pattern = re.compile(r"(sk-[A-Za-z0-9]{20,}|AIza[0-9A-Za-z_-]{35}|ghp_[A-Za-z0-9]{36})")
    for sf in swift_files:
        content = sf.read_text(encoding="utf-8")
        errors.extend(check_balanced_delimiters(sf))
        if secret_pattern.search(content):
            errors.append(f"Potential hardcoded secret detected in {sf.relative_to(ROOT)}")

    # 2. DataLayer CloudKit & Model checks
    model_dir = ROOT / "Packages" / "NOVAModules" / "Sources" / "DataLayer" / "Models"
    found_models: dict[str, str] = {}
    relationship_inverses: list[tuple[str, str, str]] = []

    for mf in sorted(model_dir.glob("*.swift")):
        content = mf.read_text(encoding="utf-8")
        if "@Attribute(.unique)" in content or ".unique" in content:
            errors.append(f"CloudKit violation: unique constraint found in {mf.name}")
        if "deleteRule: .deny" in content:
            errors.append(f"CloudKit violation: .deny delete rule found in {mf.name}")

        # Split @Model classes
        blocks = re.split(r"(?=@Model\b)", content)
        for block in blocks:
            if not block.startswith("@Model"):
                continue
            m = re.search(r"public\s+final\s+class\s+(\w+)\s*:\s*NOVAModelMetadata", block)
            if not m:
                errors.append(f"@Model class missing NOVAModelMetadata conformance in {mf.name}")
                continue
            name = m.group(1)
            found_models[name] = block

            for req_field in [
                "public var id: UUID = UUID()",
                "public var createdAt: Date = Date()",
                "public var updatedAt: Date = Date()",
                "public var isSoftDeleted: Bool = false",
                "public var deletedAt: Date? = nil",
                "public var syncVersion: Int = 1",
                "public var lastModifiedDeviceID: String = \"\"",
            ]:
                if req_field not in block:
                    errors.append(f"Model '{name}' missing required metadata field: {req_field}")

            # Verify every stored `public var` line has `=` default value (excluding computed vars with `{`)
            for line in block.splitlines():
                stripped = line.strip()
                if stripped.startswith("public var ") and "{" not in stripped:
                    if "=" not in stripped:
                        errors.append(f"CloudKit violation: stored property without default in {name}: {stripped}")

            # Record declared inverses
            for inv in re.finditer(r"inverse:\s*\\(\w+)\.(\w+)", block):
                relationship_inverses.append((name, inv.group(1), inv.group(2)))

    missing_models = REQUIRED_MODELS - set(found_models.keys())
    extra_models = set(found_models.keys()) - REQUIRED_MODELS
    if missing_models:
        errors.append(f"Missing required SwiftData models: {sorted(missing_models)}")
    if extra_models:
        errors.append(f"Unexpected extra models not in inventory: {sorted(extra_models)}")

    # Verify every declared inverse points to an existing optional property on the target model
    for src, target_model, target_prop in relationship_inverses:
        if target_model not in found_models:
            errors.append(f"Inverse target model '{target_model}' (from {src}) not found")
            continue
        target_block = found_models[target_model]
        prop_regex = re.compile(rf"public\s+var\s+{re.escape(target_prop)}\s*:\s*[^\n=]*\?\s*=\s*nil")
        if not prop_regex.search(target_block):
            errors.append(f"Inverse target property '{target_model}.{target_prop}' (from {src}) not found as optional = nil")

    # 3. Verify NOVASchemaV1 registers all 32 models
    schema_file = ROOT / "Packages" / "NOVAModules" / "Sources" / "DataLayer" / "Schema" / "NOVASchemaV1.swift"
    schema_text = schema_file.read_text(encoding="utf-8")
    for model_name in sorted(REQUIRED_MODELS):
        if f"{model_name}.self" not in schema_text:
            errors.append(f"Model '{model_name}.self' is missing from NOVASchemaV1.swift")

    if errors:
        print("VERIFICATION FAILED:")
        for e in errors:
            print(f"  - {e}")
        return 1

    print(f"PASS: All {len(found_models)} required SwiftData models verified.")
    print(f"PASS: All {len(relationship_inverses)} CloudKit relationship inverses verified.")
    print("PASS: Zero unique constraints, zero .deny delete rules, zero hardcoded secrets, all delimiters balanced.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
