from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image, ImageSequence


def convert_gif(project_dir: Path, source: Path, output_root: Path) -> Path:
    relative_source = source.relative_to(project_dir)
    animation_dir = output_root / relative_source.parent / source.stem
    animation_dir.mkdir(parents=True, exist_ok=True)
    frames: list[dict[str, int | str]] = []

    with Image.open(source) as gif:
        for index, frame in enumerate(ImageSequence.Iterator(gif)):
            frame_path = animation_dir / f"frame_{index:03d}.png"
            frame.convert("RGBA").save(frame_path)
            duration = frame.info.get("duration", gif.info.get("duration", 100))
            frames.append({
                "path": frame_path.relative_to(project_dir).as_posix(),
                "duration_ms": max(10, int(duration or 100)),
            })

    manifest = {
        "source": relative_source.as_posix(),
        "frames": frames,
    }
    manifest_path = animation_dir / "animation.json"
    manifest_path.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return manifest_path


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Converte GIFs em quadros PNG utilizáveis pelo Godot."
    )
    parser.add_argument(
        "--project-dir",
        type=Path,
        default=Path(__file__).resolve().parents[1],
        help="Pasta raiz do projeto Godot.",
    )
    args = parser.parse_args()
    project_dir = args.project_dir.resolve()
    assets_dir = project_dir / "assets"
    if not assets_dir.is_dir():
        parser.error(f"Pasta de assets não encontrada: {assets_dir}")

    output_root = assets_dir / "animacoes_convertidas"
    sources = sorted(
        path for path in assets_dir.rglob("*.gif")
        if output_root not in path.parents
    )
    if not sources:
        parser.error(f"Nenhum GIF encontrado em {assets_dir}")

    for source in sources:
        manifest_path = convert_gif(project_dir, source, output_root)
        print(f"{source.relative_to(project_dir)} -> {manifest_path.relative_to(project_dir)}")
    print(f"{len(sources)} animações convertidas.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
