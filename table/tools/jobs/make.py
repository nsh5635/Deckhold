#!/usr/bin/env python3
"""Writes the jobs for ComfyUI on the PC that draw and shape a new unit. All models are free and run on the PC.
  shape <name> <front.png> <back.png> [right.png]   pictures (black background, 1024x1024) -> 3d/dh_<name>_00001_.glb, by Pixal3D
ComfyUI takes them by address (raw.githubusercontent.com), so a job need not be typed again after a crash."""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))


def shape(name, views, up=0, remesh=512, faces=120000, tex=1024): # up=1024 (the least it takes) makes ComfyUI crash on a big body with 16 GB of memory
    n = {}
    def a(i, t, **k): n[str(i)] = {"class_type": t, "inputs": k}
    r = lambda i, s=0: [str(i), s]
    a(319, "UNETLoader", unet_name="pixal3d_multiview_int8_convrot.safetensors", weight_dtype="default")
    a(15, "CLIPVisionLoader", clip_name="dino_v3_L_naf_fp32.safetensors")
    a(117, "VAELoader", vae_name="trellis_2_shape_vae_bf16.safetensors")
    a(118, "VAELoader", vae_name="trellis_2_texture_vae_bf16.safetensors")
    given = {}
    for i, (side, file) in enumerate(views.items()):
        a(400 + i, "LoadImage", image=file)
        given[side] = r(400 + i)
    a(324, "Pixal3DMultiViewConditioning", clip_vision_model=r(15), fov=20, **given)
    a(87, "EmptyTrellis2LatentStructure", batch_size=1)
    a(199, "CFGOverride", model=r(319), cfg=1, start_percent=.667, end_percent=1)
    a(125, "RescaleCFG", model=r(199), multiplier=.7)
    a(108, "ModelSamplingSD3", model=r(125), shift=5)
    a(279, "CFGOverride", model=r(319), cfg=1, start_percent=.769, end_percent=1)
    a(126, "RescaleCFG", model=r(279), multiplier=.5)
    k = lambda i, m, c, l, seed, steps, cfg, sch="normal": a(i, "KSampler", model=r(m), positive=r(c), negative=r(c, 1), latent_image=l, seed=seed, steps=steps, cfg=cfg, sampler_name="euler", scheduler=sch, denoise=1)
    k(3, 108, 324, r(87), 56, 12, 7.5)
    a(119, "VaeDecodeStructureTrellis2", samples=r(3), vae=r(117), resolution="32")
    a(91, "Trellis2ShapeStage", positive=r(324), negative=r(324, 1), voxel=r(119))
    k(18, 126, 91, r(91, 2), 42, 20, 7.5)
    fine, base = (23, 94) if up else (18, 91)
    if up:
        a(94, "Trellis2UpsampleStage", positive=r(91), negative=r(91, 1), shape_latent=r(18), vae=r(117), target_resolution=up)
        k(23, 126, 94, r(94, 2), 42, 12, 7.5, "simple")
    a(98, "Trellis2TextureStage", positive=r(base), negative=r(base, 1), shape_latent=r(fine))
    k(12, 319, 98, r(98, 2), 43, 12, 1)
    a(92, "VaeDecodeShapeTrellis", samples=r(fine), vae=r(117))
    a(93, "VaeDecodeTextureTrellis", samples=r(12), vae=r(118), shape_subdivides=r(92, 1))
    n["241"] = {"class_type": "RemeshMesh", "inputs": {"mesh": r(92), "resolution": remesh, "sign_mode": "solid", "sign_mode.fill": 20, "sign_mode.qef": False, "band": 1, "project_back": 0, "fix_poles": False, "smooth_iters": 3, "drop_small_components": .01, "precluster_max_verts": 20000000}}
    a(186, "DecimateMesh", mesh=r(241), target_face_count=faces, placement_mode="midpoint")
    a(238, "MeshSmoothNormals", mesh=r(186), crease_angle=180)
    a(196, "UnwrapMesh", mesh=r(238), segmenter="pec", resolution=2048, padding=2, weld_distance=.0002)
    a(147, "BakeTextureFromVoxel", mesh=r(196), voxel_colors=r(93), reference_mesh=r(92), texture_size=tex)
    a(210, "ApplyTextureToMesh", mesh=r(196), base_color=r(147), metallic=r(147, 1), roughness=r(147, 2))
    a(260, "MeshSmoothNormals", mesh=r(210), crease_angle=180)
    a(372, "SaveGLB", mesh=r(260), filename_prefix="3d/dh_" + name)
    return n


def write(file, job):
    with open(f"{HERE}/{file}.json", "w") as f:
        json.dump(job, f, separators=(",", ":"))


if __name__ == "__main__":
    name, front, back, *right = sys.argv[2:]
    write("shape_" + name, shape(name, {"front": front, **({"right": right[0]} if right else {}), "back": back}))
