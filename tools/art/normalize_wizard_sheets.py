"""Convert generated wizard grids into Godot-ready transparent sprite sheets.

The image generator may return a baked light checkerboard and arbitrary canvas
dimensions.  This tool removes only the edge-connected checkerboard, preserves
enclosed pale pixels such as the beard, and normalizes every frame without
animation drift.
"""

from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path

from PIL import Image


CELL_SIZE = 314
FEET_BASELINE = 252
TARGET_STANDING_HEIGHT = 185


def _is_light_neutral(pixel: tuple[int, int, int, int]) -> bool:
    red, green, blue, _alpha = pixel
    return min(red, green, blue) >= 220 and max(red, green, blue) - min(red, green, blue) <= 7


def remove_edge_checkerboard(source: Image.Image) -> Image.Image:
    image = source.convert("RGBA")
    width, height = image.size
    pixels = image.load()
    visited = bytearray(width * height)
    queue: deque[tuple[int, int]] = deque()

    def enqueue(x: int, y: int) -> None:
        index = y * width + x
        if visited[index] or not _is_light_neutral(pixels[x, y]):
            return
        visited[index] = 1
        queue.append((x, y))

    for x in range(width):
        enqueue(x, 0)
        enqueue(x, height - 1)
    for y in range(height):
        enqueue(0, y)
        enqueue(width - 1, y)

    while queue:
        x, y = queue.popleft()
        pixels[x, y] = (0, 0, 0, 0)
        if x > 0:
            enqueue(x - 1, y)
        if x + 1 < width:
            enqueue(x + 1, y)
        if y > 0:
            enqueue(x, y - 1)
        if y + 1 < height:
            enqueue(x, y + 1)
    return image


def split_frames(image: Image.Image, columns: int, rows: int) -> list[Image.Image]:
    frames: list[Image.Image] = []
    width, height = image.size
    for row in range(rows):
        top = round(row * height / rows)
        bottom = round((row + 1) * height / rows)
        for column in range(columns):
            left = round(column * width / columns)
            right = round((column + 1) * width / columns)
            frames.append(image.crop((left, top, right, bottom)))
    return frames


def content_box(frame: Image.Image) -> tuple[int, int, int, int]:
    box = frame.getchannel("A").getbbox()
    if box is None:
        raise ValueError("A generated sprite frame is empty")
    return box


def compose_sheet(
    frames: list[Image.Image],
    columns: int,
    rows: int,
    scale: float,
) -> Image.Image:
    sheet = Image.new("RGBA", (columns * CELL_SIZE, rows * CELL_SIZE), (0, 0, 0, 0))
    for index, frame in enumerate(frames):
        cropped = frame.crop(content_box(frame))
        resized = cropped.resize(
            (max(1, round(cropped.width * scale)), max(1, round(cropped.height * scale))),
            Image.Resampling.NEAREST,
        )
        column = index % columns
        row = index // columns
        x = column * CELL_SIZE + (CELL_SIZE - resized.width) // 2
        y = row * CELL_SIZE + FEET_BASELINE - resized.height
        sheet.alpha_composite(resized, (x, y))
    return sheet


def normalize_body(source_path: Path, output_path: Path) -> None:
    source = remove_edge_checkerboard(Image.open(source_path))
    frames = split_frames(source, 4, 4)
    idle_heights = [content_box(frame)[3] - content_box(frame)[1] for frame in frames[:4]]
    scale = TARGET_STANDING_HEIGHT / max(idle_heights)
    compose_sheet(frames, 4, 4, scale).save(output_path)


def normalize_cast(source_path: Path, output_path: Path) -> None:
    source = remove_edge_checkerboard(Image.open(source_path))
    frames = split_frames(source, 8, 1)
    neutral_indices = (0, 7)
    neutral_height = max(content_box(frames[index])[3] - content_box(frames[index])[1] for index in neutral_indices)
    scale = TARGET_STANDING_HEIGHT / neutral_height
    compose_sheet(frames, 8, 1, scale).save(output_path)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--body-source", type=Path, required=True)
    parser.add_argument("--cast-source", type=Path, required=True)
    parser.add_argument("--body-output", type=Path, required=True)
    parser.add_argument("--cast-output", type=Path, required=True)
    args = parser.parse_args()
    args.body_output.parent.mkdir(parents=True, exist_ok=True)
    args.cast_output.parent.mkdir(parents=True, exist_ok=True)
    normalize_body(args.body_source, args.body_output)
    normalize_cast(args.cast_source, args.cast_output)


if __name__ == "__main__":
    main()
