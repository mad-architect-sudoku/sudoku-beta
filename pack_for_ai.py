import os
import re
import struct

OUTPUT_PREFIX = "AI_PROJECT_CONTEXT_part"
MAX_CHARS_PER_FILE = 150000

ALLOWED_EXTENSIONS = [
    '.gd', '.tscn', '.tres', '.theme', '.godot', '.cfg',
    '.json', '.txt', '.md', '.csv', '.po', '.pot', '.gdshader', '.shader'
]
IGNORE_DIRS = [
    '.godot', '.git', '.import', '.vscode', '.orca', '.ziva', 'addons', 'variants'
]
SKIP_FILES = [
    'pack_for_ai.py', 'files_list.txt', 'project_map.md', 'project_status.md'
]

def get_png_size(path):
    try:
        with open(path, 'rb') as f:
            data = f.read(24)
            if len(data) >= 24 and data[:8] == b'\x89PNG\r\n\x1a\n' and data[12:16] == b'IHDR':
                w, h = struct.unpack('>LL', data[16:24])
                return f"{w}x{h}"
    except Exception:
        pass
    return ""

def priority(rel):
    name = os.path.basename(rel).lower()
    ext = os.path.splitext(name)[1]
    if name == 'project.godot':
        return (0, rel)
    if name == 'export_presets.cfg':
        return (1, rel)
    if ext == '.gd':
        return (2, rel)
    if ext == '.tscn':
        return (3, rel)
    if ext == '.json':
        return (4, rel)
    if ext in ('.tres', '.theme'):
        return (5, rel)
    return (6, rel)

def clean_tscn(content):
    content = re.sub(
        r'(Packed(?:Float32|Float64|Int32|Int64|Vector2|Vector3|Color|Byte)Array\()[^)]{300,}(\))',
        r'\1...TRUNCATED_ARRAY...\2',
        content
    )
    return content

def build_tree(manifest):
    lines = ["=== PROJECT DIRECTORY TREE ==="]
    seen_dirs = set()
    for rel, _, _, _ in manifest:
        parts = rel.split('/')
        for i in range(1, len(parts)):
            d = '/'.join(parts[:i])
            if d not in seen_dirs:
                seen_dirs.add(d)
                indent = "  " * (i - 1)
                lines.append(f"{indent}📁 {parts[i - 1]}/")
        indent = "  " * (len(parts) - 1)
        lines.append(f"{indent}📄 {parts[-1]}")
    lines.append("  📁 variants/ [1200+ pregenerated sudoku variants skipped]")
    return "\n".join(lines) + "\n\n"

def collect():
    text_files, manifest = [], []
    sample_variant_added = False

    for root, dirs, files in os.walk('.'):
        # Если зашли в data/variants — берём ровно 1 файл как образец формата и пропускаем остальные 1199
        norm_root = root.replace('\\', '/')
        if norm_root.endswith('/variants') or norm_root == './data/variants':
            dirs[:] = []
            for f in sorted(files):
                if f.endswith('.json') and not sample_variant_added:
                    full_path = os.path.join(root, f)
                    rel = os.path.relpath(full_path, '.').replace('\\', '/')
                    manifest.append((rel, os.path.getsize(full_path), True, ""))
                    text_files.append(rel)
                    sample_variant_added = True
                    break
            continue

        dirs[:] = [d for d in dirs if d not in IGNORE_DIRS]
        for f in sorted(files):
            if f in SKIP_FILES or f.startswith(OUTPUT_PREFIX):
                continue
            full_path = os.path.join(root, f)
            rel = os.path.relpath(full_path, '.').replace('\\', '/')
            ext = os.path.splitext(f)[1].lower()
            size = os.path.getsize(full_path)
            is_text = ext in ALLOWED_EXTENSIONS
            extra = get_png_size(full_path) if ext == '.png' else ""
            manifest.append((rel, size, is_text, extra))
            if is_text:
                text_files.append(rel)

    text_files.sort(key=priority)
    manifest.sort(key=lambda t: t[0])
    return text_files, manifest

def pack_project():
    for f in os.listdir('.'):
        if f.startswith(OUTPUT_PREFIX) and f.endswith('.txt'):
            os.remove(f)

    text_files, manifest = collect()
    part_num, files_processed = 1, 0
    outfile = open(f"{OUTPUT_PREFIX}_{part_num}.txt", 'w', encoding='utf-8')

    header = (
        "=== GODOT 4 PROJECT CONTEXT FOR AI ===\n"
        "ИНСТРУКЦИЯ ДЛЯ ИИ: Изучи структуру проекта, скрипты (.gd), сцены (.tscn) и образцы данных. "
        "При правках выдавай полный код изменяемых файлов или точные инструкции по узлам.\n\n"
    )
    outfile.write(header)
    outfile.write(build_tree(manifest))
    outfile.write("=== FILE MANIFEST (path | bytes | type | resolution) ===\n")
    for rel, size, is_text, extra in manifest:
        tag = 'TEXT' if is_text else 'BIN'
        res_str = f" | {extra}" if extra else ""
        outfile.write(f"{rel} | {size} | {tag}{res_str}\n")
    outfile.write("\n")

    current_size = outfile.tell()

    for rel in text_files:
        try:
            with open(rel, 'r', encoding='utf-8') as infile:
                content = infile.read()
        except Exception as e:
            print(f"Ошибка чтения {rel}: {e}")
            continue

        if rel.endswith('.tscn'):
            content = clean_tscn(content)

        block = f"\n{'=' * 50}\nFILE: {rel}\n{'=' * 50}\n{content}\n"

        if current_size + len(block) > MAX_CHARS_PER_FILE and current_size > 0:
            outfile.close()
            print(f"Создан {OUTPUT_PREFIX}_{part_num}.txt (~{current_size} симв.)")
            part_num += 1
            outfile = open(f"{OUTPUT_PREFIX}_{part_num}.txt", 'w', encoding='utf-8')
            outfile.write(f"=== GODOT 4 PROJECT CONTEXT (PART {part_num}) ===\n\n")
            current_size = outfile.tell()

        outfile.write(block)
        current_size += len(block)
        files_processed += 1

    outfile.close()
    print(f"Создан {OUTPUT_PREFIX}_{part_num}.txt (~{current_size} симв.)")
    print(f"\n✅ Упаковано файлов: {files_processed}, частей: {part_num}.")

if __name__ == "__main__":
    pack_project()
