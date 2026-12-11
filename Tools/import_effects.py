"""Convert a locally supplied set of Creator Built-In packages for Open Lightform."""
import argparse
from contextlib import ExitStack
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import uuid
from zipfile import ZipFile, BadZipFile

LIBRARY = Path.home() / "Library/Application Support/Open Lightform/Originals"
TYPES = {"float": "float", "bool": "bool", "long": "int", "point2D": "vec2",
         "point3D": "vec3", "color": "vec4"}
HEADER = Path(__file__).with_name("compat.glsl").read_text()
ENTRY = """
void main() {
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    if (any(greaterThanEqual(p, imageSize(resultImage)))) return;
    olPixel = vec4(vec2(p) + 0.5, 0, 1);
    olColor = vec4(0);
    originalMain();
    imageStore(resultImage, p, olColor);
}
"""


def cli_text(de, en):
    language = (os.getenv("OPEN_LIGHTFORM_LANGUAGE") or os.getenv("LC_ALL")
                or os.getenv("LC_MESSAGES") or os.getenv("LANG") or "de")
    return en if language.lower().startswith("en") else de


def discover(folder, stack):
    packs, effects, textures = {}, {}, {}
    for version in range(1, 5):
        key = f"Lightform-Built_In-{version}_0_0"
        path = folder / (key + ".zip")
        if not path.is_file():
            raise ValueError(cli_text("Im gewählten Ordner fehlt ", "Selected folder is missing ") + path.name)
        archive = stack.enter_context(ZipFile(path))
        packs[key] = archive
        for name in archive.namelist():
            if re.fullmatch(r"effects/[a-zA-Z0-9_-]+/[^/]+\.fs", name):
                effects[name.split("/")[1]] = archive, name
            if name.startswith("effects/") and name.endswith((".png", ".jpg")):
                textures[Path(name).name] = archive, name

    # Newest library entries sometimes point to a specific older revision.
    latest = "Lightform-Built_In-4_0_0"
    for ref in packs[latest].namelist():
        if not ref.endswith(".liteffect.reference"):
            continue
        key, path = latest, ref[:-10]
        visited = set()
        while path not in packs[key].namelist():
            if path + ".reference" not in packs[key].namelist():
                # Some legacy aliases have no source. Keep the directly discovered file.
                break
            if (key, path) in visited:
                raise ValueError(cli_text("Zyklischer Verweis in ", "Cyclic reference in ") + ref)
            visited.add((key, path))
            link = json.loads(read_asset(packs[key], path + ".reference"))
            key, path = link["assetLibrary"], link["assetPath"]
        else:
            effects[ref.split("/")[1]] = packs[key], path[:-10] + ".fs"
    signature = hashlib.sha256("\n".join(sorted(effects)).encode()).hexdigest()
    if signature != "4b734f111811881608345eabe2beb9af2c674adda3fdb328869465960abb4651":
        raise ValueError(cli_text("Unbekannter Katalog. Die 77 Effekt-IDs lassen sich nicht sicher zuordnen.", "Unrecognized catalog. Cannot reliably match the 77 effect IDs."))
    return effects, textures


def read_asset(archive, path):
    if archive.getinfo(path).file_size > 20 * 1024 * 1024:
        raise ValueError(cli_text("Unerwartet große Ressource: ", "Unexpectedly large asset: ") + path)
    return archive.read(path)


def numbers(value):
    values = value if isinstance(value, list) else [value]
    return [float({"true": 1, "false": 0}.get(str(v).lower(), v)) for v in values]


def convert(name, index, archive, path):
    raw = read_asset(archive, path).decode("utf-8-sig")
    metadata = read_asset(archive, path[:-3] + ".liteffect").decode("utf-8-sig")
    meta = json.loads(re.sub(r",\s*([}\]])", r"\1", metadata))
    fields, inputs, images, presets = [], [], [], []
    for item in meta["INPUTS"]:
        key, kind = item["NAME"], item["TYPE"]
        default = item.get("DEFAULT", 0)
        if kind == "image":
            images.append((key, default))
            continue
        value = numbers(default)
        low = numbers(item.get("MIN", min([0] + value)))
        high = numbers(item.get("MAX", max([1] + value + item.get("VALUES", []))))
        fields.append(f"layout(offset={32 + 16 * len(inputs)}) {TYPES[kind]} {key};")
        inputs.append(dict(name=key, type=kind, value=value, lo=low, hi=high))
    for key, spec in meta.get("IMPORTED", {}).items():
        images.append((key, spec["PATH"]))
    for preset in meta.get("PRESETS", []):
        values = {}
        for field in inputs:
            key = field["name"]
            try:
                value = numbers(preset.get("VALUES", {})[key])
            except (KeyError, ValueError, TypeError):
                continue
            if len(value) == len(field["value"]):
                values[key] = value
        if values:
            presets.append(dict(name=preset["NAME"], values=values))
    program = HEADER.replace("// INPUT_FIELDS", "\n".join(fields) + "\n")
    for slot, (key, _) in enumerate(images, start=2):
        program += f"layout(binding={slot}) uniform sampler2D {key};\n"
    program += re.sub(r"void\s+main\s*\(", "void originalMain(", raw) + ENTRY
    if re.search(r"^\s*#\s*include", program, re.M):
        raise ValueError(cli_text("Externe Shader-Dateien werden nicht unterstützt.", "External shader files are not supported."))
    definition = dict(id=1000 + index, name=name, inputs=inputs, presets=presets,
                      images=[v for _, v in images], credit=meta.get("CREDIT", ""),
                      description=meta.get("DESCRIPTION", ""))
    return definition, program


def compile_shader(name, program, work, output):
    spv = work / "effect.spv"
    metal = output / (name + ".msl")
    subprocess.run(["glslc", "-fshader-stage=compute", "-", "-o", spv],
                   input=program.encode(), check=True)
    subprocess.run(["spirv-cross", spv, "--msl", "--msl-version", "20100",
                    "--msl-decoration-binding", "--rename-entry-point", "main",
                    "lfKernel", "comp", "--output", metal], check=True)
    subprocess.run(["xcrun", "-sdk", "macosx", "metal", "-x", "metal", "-c",
                    metal, "-o", work / "check.air"], check=True)


def install(folder, library):
    library.mkdir(parents=True, exist_ok=True)
    with ExitStack() as stack:
        effects, textures = discover(folder, stack)
        work = Path(stack.enter_context(tempfile.TemporaryDirectory(dir=library)))
        output = work / "converted"
        output.mkdir()
        catalog = []
        for index, name in enumerate(sorted(effects)):
            print(f"{index+1}/{len(effects)}  {name}", flush=True)
            entry, program = convert(name, index, *effects[name])
            compile_shader(name, program, work, output)
            for image in entry["images"]:
                if image.startswith("lightform:"):
                    continue
                if not re.fullmatch(r"[a-zA-Z0-9_-]+\.(png|jpg)", image):
                    raise ValueError(cli_text("Ungültiger Texturpfad: ", "Invalid texture path: ") + image)
                if not (output / image).exists():
                    (output / image).write_bytes(read_asset(*textures[image]))
            catalog.append(entry)
        (output / "catalog.json").write_text(json.dumps(catalog, allow_nan=False))
        # Switch only after every shader passed. Running apps retain their original path.
        version = str(uuid.uuid4())
        output.rename(library / version)
        pointer = work / "current.txt"
        pointer.write_text(version)
        pointer.replace(library / "current.txt")
        print(cli_text("Import fertig. Open Lightform vollständig beenden und neu starten.",
                       "Import complete. Quit Open Lightform and reopen it."))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=cli_text(
        "Eigene Creator-Effektpakete für Open Lightform importieren.",
        "Import your own Creator effect packs for Open Lightform."))
    parser.add_argument("folder", type=Path, help=cli_text(
        "Ordner mit den vier Built-In-ZIPs.", "Folder containing the four Built-In ZIPs."))
    try:
        install(parser.parse_args().folder, LIBRARY)
    except (OSError, BadZipFile, KeyError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(cli_text("Import abgebrochen. Bisherige Auswahl bleibt aktiv. Details: ",
                                  "Import stopped. The previous library is still active. Details: ") + str(error))
