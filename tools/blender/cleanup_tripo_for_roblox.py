"""
cleanup_tripo_for_roblox.py
Membersihkan model 3D hasil Tripo AI (.glb, .gltf, .fbx) dan mengekspornya ke .fbx siap impor ke Roblox Studio.

CARA PAKAI (terminal Windows, dari folder proyek)
  Jika `blender` belum ada di PATH, ganti dengan path lengkapnya. Di PowerShell awali dengan `&`:
    & "C:\\Program Files\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python ...

  Satu file, tinggi disamakan dengan NPC lain (5,6 stud):
    blender --background --python tools/blender/cleanup_tripo_for_roblox.py -- --input "C:/Tripo/Toma.glb" --output assets/fbx --preset npc --target-height 5.6

  Satu folder sekaligus (subfolder tidak ikut):
    blender --background --python tools/blender/cleanup_tripo_for_roblox.py -- --input "C:/Tripo/monster" --output assets/fbx --preset monster

ARGUMEN (ditulis setelah `--`)
  --input          File atau folder sumber. File sumber tidak pernah diubah.
  --output         Folder tujuan. File .fbx dengan nama yang sama akan ditimpa.
  --preset         npc (5.000 tris), pet / monster (3.000), prop (2.000), building (8.000). Batas ini untuk seluruh model.
  --target-height  Opsional. Tinggi akhir dalam stud, misalnya 5.6.
  --texture-size   Opsional. Ukuran tekstur hasil dalam piksel (1024 atau 2048). Bawaannya sama dengan tekstur sumber.
                   Pakai 2048 untuk bangunan: bagiannya banyak, jadi 1024 terlihat buram.
  --rotate-z       Opsional. Putar model pada sumbu tegak (derajat), misalnya 180 jika menghadap ke belakang.

HASIL
  <nama>.fbx        Mesh bersih dengan tekstur tertanam. 1 unit Blender = 1 stud.
  <nama>_textures/  Tekstur color, normal, roughness, dan metalness (.png). Jika ada yang tidak terbawa setelah
                    impor, pasang dari sini lewat SurfaceAppearance.
  Model bertekstur mendapat UV baru dan teksturnya di-bake ulang dari model asli, karena UV lama rusak setelah jumlah
  segitiganya diturunkan. Transparansi dan tekstur menyala (emission) tidak ikut.

SAAT IMPOR DI ROBLOX STUDIO: biarkan pengaturan bawaan, yaitu Scale Unit = Stud, World Forward = Front,
World Up = Top, dan Set Pivot to Scene Origin = aktif (ini yang menaruh pivot di telapak kaki).

Model yang punya rig (armature) ditolak, karena membersihkannya dengan cara ini akan merusak animasinya.
"""

import argparse
import math
import re
import sys
import traceback
from pathlib import Path

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector

MAX_TRIS = {"npc": 5000, "pet": 3000, "monster": 3000, "prop": 2000, "building": 8000}
EXTENSIONS = {".glb", ".gltf", ".fbx"}
WELD_RATIO = 1e-5  # jarak penyatuan vertex, relatif terhadap ukuran model
MAX_DECIMATE_PASSES = 8
MAX_TEXTURE_SIZE = 2048
UV_GAP = 8  # jarak antar pulau UV, dalam piksel
BAKE_MARGIN = 16  # warna tiap pulau UV diteruskan sejauh ini (piksel) ke luar tepinya
UNWRAP_ANGLES = (66, 60, 55, 50, 45)  # sudut lebih kecil memecah UV lebih banyak, tetapi lebih aman dari tumpang tindih
MAX_UV_OVERLAP = 0.002  # bagian area UV yang masih boleh tumpang tindih
BAKE_CAGE = 0.003  # jarak pencarian permukaan asli saat bake (relatif ukuran model); terlalu besar akan mengenai lapisan lain


# ===== ARGUMEN DAN FILE =====


def parse_args():
    # Semua argumen sebelum `--` milik Blender
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(prog="cleanup_tripo_for_roblox.py")
    parser.add_argument("--input", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--preset", required=True, choices=sorted(MAX_TRIS))
    parser.add_argument("--target-height", type=float)
    parser.add_argument("--texture-size", type=int, choices=(1024, 2048))
    parser.add_argument("--rotate-z", type=float, default=0.0)
    args = parser.parse_args(argv)
    if args.target_height is not None and not (math.isfinite(args.target_height) and args.target_height > 0):
        parser.error("--target-height harus lebih besar dari 0")
    if not args.input.exists():
        parser.error(f"--input tidak ditemukan: {args.input}")
    if args.output.exists() and not args.output.is_dir():
        parser.error(f"--output harus berupa folder: {args.output}")
    return args


def find_sources(path):
    if path.is_file():
        return [path] if path.suffix.lower() in EXTENSIONS else []
    return sorted(p for p in path.iterdir() if p.is_file() and p.suffix.lower() in EXTENSIONS)


def plan_outputs(sources, output_dir):
    """Pasangkan sumber dengan nama hasil. Toma.glb dan Toma.fbx dalam satu folder tidak saling menimpa."""
    stems = [s.stem.lower() for s in sources]
    jobs = []
    for source in sources:
        name = source.stem
        if stems.count(name.lower()) > 1:
            name = f"{name}_{source.suffix[1:].lower()}"
        jobs.append((source, output_dir / f"{name}.fbx"))
    return jobs


def safe_name(name):
    return re.sub(r"[^\w\-]+", "_", name).strip("_") or "Model"


# ===== IMPOR =====


def import_model(path):
    # Scene kosong untuk tiap file, supaya tidak ada sisa dari file sebelumnya
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.suffix.lower() == ".fbx":
        if "fbx_import" in dir(bpy.ops.wm):  # importer bawaan di Blender baru
            bpy.ops.wm.fbx_import(filepath=str(path))
        else:
            bpy.ops.import_scene.fbx(filepath=str(path))
    else:
        bpy.ops.import_scene.gltf(filepath=str(path))
    bpy.context.view_layer.update()
    if any(o.type == "ARMATURE" for o in bpy.data.objects):
        raise RuntimeError("model punya rig (armature); skrip ini hanya untuk model tanpa rig")


def merge_meshes(name):
    """Apply semua transform, buang objek selain mesh (kamera, lampu, empty), lalu gabungkan menjadi satu mesh."""
    scene = bpy.context.scene
    originals = list(bpy.data.objects)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    baked = []
    for obj in originals:
        if obj.type != "MESH":
            continue
        mesh = bpy.data.meshes.new_from_object(
            obj.evaluated_get(depsgraph), preserve_all_data_layers=True, depsgraph=depsgraph
        )
        mesh.transform(obj.matrix_world)
        if not mesh.polygons:
            continue
        # UV yang tampil harus bernama sama, supaya menyatu di satu layer saat digabung. Roblox hanya memakai satu UV.
        active_uv = next((uv.name for uv in mesh.uv_layers if uv.active_render), None)
        for uv_name in [uv.name for uv in mesh.uv_layers if uv.name != active_uv]:
            mesh.uv_layers.remove(mesh.uv_layers[uv_name])
        if active_uv:
            mesh.uv_layers[0].name = "UVMap"
        baked.append(bpy.data.objects.new(name, mesh))
    for obj in originals:
        bpy.data.objects.remove(obj, do_unlink=True)
    if not baked:
        raise RuntimeError("tidak ada mesh di file ini")

    for obj in baked:
        scene.collection.objects.link(obj)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = baked[0]
    if len(baked) > 1:
        bpy.ops.object.join()
    merged = bpy.context.view_layer.objects.active
    merged.vertex_groups.clear()
    return merged


# ===== GEOMETRI =====


def count_tris(mesh):
    return sum(len(p.vertices) - 2 for p in mesh.polygons)


def bounds(objects):
    points = [v.co for o in objects for v in o.data.vertices]
    low = Vector(min(p[i] for p in points) for i in range(3))
    high = Vector(max(p[i] for p in points) for i in range(3))
    return low, high


def clean_mesh(obj):
    low, high = bounds([obj])
    weld_distance = max((high - low).length * WELD_RATIO, 1e-9)
    # Normal bawaan GLB dikunci per sudut. Harus dihapus, kalau tidak hasil hitung ulang tidak terpakai.
    bpy.ops.mesh.customdata_custom_splitnormals_clear()

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # GLB memecah vertex di tiap sambungan UV. Tanpa disatukan, Decimate akan merobek mesh di sana. UV tetap utuh.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=weld_distance)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=weld_distance)
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    if not obj.data.polygons:
        raise RuntimeError("mesh kosong setelah dibersihkan")


def decimate(obj, max_tris):
    """Turunkan segitiga sampai tidak melebihi batas. Model yang sudah di bawah batas tidak disentuh."""
    before = count_tris(obj.data)
    if before <= max_tris:
        return
    source = obj.data
    modifier = obj.modifiers.new("Decimate", "DECIMATE")
    modifier.decimate_type = "COLLAPSE"
    modifier.use_collapse_triangulate = True
    ratio = max_tris / before
    result = None
    # Hasil Decimate tidak selalu tepat, jadi rasionya diturunkan sedikit sampai masuk batas. Selalu dari mesh asli.
    for _ in range(MAX_DECIMATE_PASSES):
        modifier.ratio = ratio
        depsgraph = bpy.context.evaluated_depsgraph_get()
        if result:
            bpy.data.meshes.remove(result)
        result = bpy.data.meshes.new_from_object(
            obj.evaluated_get(depsgraph), preserve_all_data_layers=True, depsgraph=depsgraph
        )
        tris = count_tris(result)
        if tris <= max_tris:
            break
        ratio *= max_tris / tris * 0.995
    obj.modifiers.clear()
    obj.data = result
    result.validate()

    bm = bmesh.new()
    bm.from_mesh(result)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(result)
    bm.free()
    bpy.data.meshes.remove(source)


def smooth_shading(obj):
    """Haluskan bayangan supaya segitiganya tidak terlihat sebagai kotak-kotak di wajah dan badan.

    Normal dibobot menurut luas permukaan, karena hasilnya lebih dekat ke bentuk asli daripada Shade Smooth biasa.
    Harus dijalankan sebelum bake, supaya normal map dihitung dari bayangan yang sama.
    """
    mesh = obj.data
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier="WeightedNormal")


def place_on_ground(obj, target_height, rotate_z):
    """Titik tengah alas menjadi (0, 0, 0). Semuanya ditulis ke vertex, jadi transform objek tetap nol dan skalanya 1."""
    mesh = obj.data
    if rotate_z:
        mesh.transform(Matrix.Rotation(math.radians(rotate_z), 4, "Z"))
    low, high = bounds([obj])
    if target_height:
        height = high.z - low.z
        if height <= 0:
            raise RuntimeError("tinggi model 0, --target-height tidak bisa dipakai")
        mesh.transform(Matrix.Scale(target_height / height, 4))
        low, high = bounds([obj])
    mesh.transform(Matrix.Translation((-(low.x + high.x) / 2, -(low.y + high.y) / 2, -low.z)))
    mesh.update()


def split_by_material(obj, name):
    """Satu MeshPart hanya bisa memakai satu material, jadi bagian dengan material berbeda dijadikan objek terpisah."""
    if len({p.material_index for p in obj.data.polygons}) > 1:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.separate(type="MATERIAL")
        bpy.ops.object.mode_set(mode="OBJECT")
    parts = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for i, part in enumerate(parts, 1):
        mesh = part.data
        material = mesh.materials[mesh.polygons[0].material_index] if mesh.materials else None
        mesh.materials.clear()
        if material:
            mesh.materials.append(material)
        part.name = mesh.name = name if len(parts) == 1 else f"{name}_{i:02d}"
    return parts


# ===== TEKSTUR DAN EKSPOR =====


def find_shader(material):
    tree = material.node_tree if material else None
    return next((n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if tree else None


def source_images(mesh):
    """Gambar yang dipakai material mesh ini, dipisah menjadi yang bisa dibaca dan yang filenya hilang."""
    images = {
        node.image
        for material in mesh.materials
        if material and material.node_tree
        for node in material.node_tree.nodes
        if node.type == "TEX_IMAGE" and node.image
    }
    usable = [image for image in images if image.size[0] > 0]  # size memaksa Blender memuat gambarnya
    return usable, sorted(image.name for image in images if image not in usable)


def emit_input(material, input_name):
    """Tampilkan satu input shader (warna, roughness, atau metalness) sebagai cahaya, supaya nilainya bisa di-bake."""
    tree = material.node_tree
    shader = find_shader(material)
    emission = tree.nodes.get("BakeEmission") or tree.nodes.new("ShaderNodeEmission")
    emission.name = "BakeEmission"
    color = emission.inputs["Color"]
    for link in list(color.links):
        tree.links.remove(link)
    source = shader.inputs[input_name]
    if source.is_linked:
        tree.links.new(source.links[0].from_socket, color)
    elif source.type == "RGBA":
        color.default_value = source.default_value
    else:
        color.default_value = (source.default_value,) * 3 + (1,)
    output = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output)
    tree.links.new(emission.outputs["Emission"], output.inputs["Surface"])


def uv_overlap(mesh, grid=1024):
    """Bagian area UV yang dipakai lebih dari satu segitiga. Di sana dua permukaan berebut piksel yang sama."""
    used = numpy.zeros((grid, grid), dtype=numpy.int32)
    uvs = mesh.uv_layers.active.data
    mesh.calc_loop_triangles()
    for triangle in mesh.loop_triangles:
        (ax, ay), (bx, by), (cx, cy) = (uvs[i].uv * grid for i in triangle.loops)
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(area) < 1e-9:
            continue
        x0, x1 = max(math.floor(min(ax, bx, cx)), 0), min(math.ceil(max(ax, bx, cx)), grid)
        y0, y1 = max(math.floor(min(ay, by, cy)), 0), min(math.ceil(max(ay, by, cy)), grid)
        x, y = numpy.meshgrid(numpy.arange(x0, x1) + 0.5, numpy.arange(y0, y1) + 0.5)
        u = ((bx - x) * (cy - y) - (cx - x) * (by - y)) / area
        v = ((cx - x) * (ay - y) - (ax - x) * (cy - y)) / area
        used[y0:y1, x0:x1] += (u > 0) & (v > 0) & (u + v < 1)
    return float((used > 1).sum() / max((used > 0).sum(), 1))


def unwrap(mesh, margin):
    """Buat UV baru. Kain berlapis bisa menumpuk di UV, jadi sudutnya dikecilkan sampai tumpang tindihnya hilang."""
    while mesh.uv_layers:
        mesh.uv_layers.remove(mesh.uv_layers[0])
    mesh.uv_layers.new(name="UVMap")
    for angle in UNWRAP_ANGLES:
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin)
        bpy.ops.object.mode_set(mode="OBJECT")
        if uv_overlap(mesh) <= MAX_UV_OVERLAP:
            break


def bake_textures(source, obj, images, folder, name, texture_size=None):
    """Buat UV baru untuk mesh hasil, lalu pindahkan tekstur model asli ke sana.

    UV lama tidak bisa dipakai setelah Decimate: segitiga yang melewati sambungan UV mengambil bagian tekstur yang salah
    dan tampak sebagai bercak. Semua material sekaligus menyatu menjadi satu, jadi hasilnya satu MeshPart.
    """
    scene = bpy.context.scene
    size = texture_size or min(max(max(image.size) for image in images), MAX_TEXTURE_SIZE)
    mesh = obj.data
    unwrap(mesh, UV_GAP / size)

    material = bpy.data.materials.new(name)
    material.use_nodes = True
    tree = material.node_tree
    shader = find_shader(material)
    mesh.materials.clear()
    mesh.materials.append(material)
    mesh.polygons.foreach_set("material_index", [0] * len(mesh.polygons))

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    scene.cycles.use_denoising = False
    source.select_set(True)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    low, high = bounds([source])
    diagonal = (high - low).length
    folder.mkdir(parents=True, exist_ok=True)

    nodes = {}
    # Normal lebih dulu, karena emit_input mengganti shader asli di material sumber
    for suffix, input_name in (("normal", None), ("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
        if input_name:
            for source_material in {m for m in source.data.materials if find_shader(m)}:
                emit_input(source_material, input_name)
        image = bpy.data.images.new(f"{name}_{suffix}", size, size)
        image.colorspace_settings.name = "sRGB" if suffix == "color" else "Non-Color"
        node = nodes[suffix] = tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        tree.nodes.active = node  # bake selalu menulis ke node gambar yang aktif
        bpy.ops.object.bake(
            type="EMIT" if input_name else "NORMAL",
            use_selected_to_active=True,
            cage_extrusion=diagonal * BAKE_CAGE,
            max_ray_distance=diagonal * BAKE_CAGE * 2,
            margin=BAKE_MARGIN,
            margin_type="EXTEND",
        )
        path = folder / f"{name}_{suffix}.png"
        image.file_format = "PNG"
        image.save(filepath=str(path))
        node.image = bpy.data.images.load(str(path))
        node.image.colorspace_settings.name = image.colorspace_settings.name
        bpy.data.images.remove(image)

    for suffix, input_name in (("color", "Base Color"), ("roughness", "Roughness"), ("metalness", "Metallic")):
        tree.links.new(nodes[suffix].outputs["Color"], shader.inputs[input_name])
    normal_map = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(nodes["normal"].outputs["Color"], normal_map.inputs["Color"])
    tree.links.new(normal_map.outputs["Normal"], shader.inputs["Normal"])
    return len(nodes)


def purge_orphans():
    bpy.data.orphans_purge(do_local_ids=True, do_linked_ids=True, do_recursive=True)


def export_fbx(path):
    bpy.ops.export_scene.fbx(
        filepath=str(path),
        object_types={"MESH"},  # kamera, lampu, dan empty tidak ikut
        axis_forward="-Z",
        axis_up="Y",
        bake_space_transform=True,  # "Apply Transform": tidak ada sisa rotasi -90 derajat
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_UNITS",  # anjuran Roblox; pengaturan bawaan membuat model 100x terlalu besar
        mesh_smooth_type="FACE",
        add_leaf_bones=False,
        bake_anim=False,
        path_mode="COPY",
        embed_textures=True,
    )


# ===== PROSES =====


def process(source, target, args):
    if target.resolve() == source.resolve():
        raise RuntimeError("hasil akan menimpa file sumber; pilih --output lain")
    name = safe_name(target.stem)
    import_model(source)
    obj = merge_meshes(name)
    before = count_tris(obj.data)
    clean_mesh(obj)
    images, missing = source_images(obj.data)
    original = bpy.data.objects.new(f"{name}_asli", obj.data.copy())
    bpy.context.scene.collection.objects.link(original)
    decimate(obj, MAX_TRIS[args.preset])
    smooth_shading(obj)
    texture_dir = target.with_name(f"{target.stem}_textures")
    texture_count = bake_textures(original, obj, images, texture_dir, name, args.texture_size) if images else 0
    bpy.data.objects.remove(original, do_unlink=True)
    place_on_ground(obj, args.target_height, args.rotate_z)
    parts = split_by_material(obj, name)
    purge_orphans()
    export_fbx(target)

    after = sum(count_tris(p.data) for p in parts)
    low, high = bounds(parts)
    size = high - low
    warnings = []
    if after > MAX_TRIS[args.preset]:
        warnings.append(f"masih di atas batas {MAX_TRIS[args.preset]:,} tris")
    if missing:
        warnings.append("tekstur tidak ditemukan: " + ", ".join(missing))

    print(f"  Tris     : {before:,} -> {after:,} (batas {args.preset}: {MAX_TRIS[args.preset]:,})")
    # Di Roblox: X = lebar, Y = tinggi, Z = tebal
    print(f"  Dimensi  : {size.x:.2f} x {size.z:.2f} x {size.y:.2f} stud (lebar x tinggi x tebal)")
    print(f"  Mesh     : {len(parts)}")
    print(f"  Tekstur  : {texture_count} file" + (f" di {texture_dir}" if texture_count else ""))
    for warning in warnings:
        print(f"  PERINGATAN: {warning}")
    print(f"  Hasil    : {target}")


def main():
    args = parse_args()
    args.input = args.input.resolve()
    args.output = args.output.resolve()
    sources = find_sources(args.input)
    if not sources:
        print(f"Tidak ada file {', '.join(sorted(EXTENSIONS))} di {args.input}")
        return 1
    args.output.mkdir(parents=True, exist_ok=True)

    failed = []
    for i, (source, target) in enumerate(plan_outputs(sources, args.output), 1):
        print(f"\n[{i}/{len(sources)}] {source.name}")
        try:
            process(source, target, args)
        except Exception as error:  # satu file gagal tidak menghentikan file lainnya
            failed.append(source.name)
            print(f"  GAGAL    : {error}")
            if not isinstance(error, RuntimeError):
                traceback.print_exc()
    print(f"\nSelesai: {len(sources) - len(failed)} berhasil, {len(failed)} gagal" + (f" ({', '.join(failed)})" if failed else ""))
    return 1 if failed else 0


if __name__ == "__main__":
    try:
        code = main()
    except Exception:
        traceback.print_exc()
        code = 1
    sys.stdout.flush()
    sys.exit(code)
