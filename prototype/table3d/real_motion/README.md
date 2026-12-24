# The elf with real movement

The 3D elf twice on the card table: with the moves posed by hand (`../hyper_elf/acts.py`) and with real ones from the Universal Animation Library (`art_src/units/goblin_warrior/input/UAL1_Standard.glb`, `UAL2.glb`).

- `real.py` reads the clips, blends and layers them on the library's own skeleton, and puts the result on the elf's (`Real.wear`): bones by their turn or direction, feet by place, bow and string from where the two hands are.
- `plays.py` cuts the moves: idle, walk, guard, ready, atk1 (one arrow), atk2 (two arrows), hit, fall. Hand-made in it: the hand's way to the quiver at her hip, the straighter back, the swaying of the idle, the steps of `ready`, and a deeper bend in `hit`.
- `build_real.py rig.blend out_dir` needs `pip install bpy` (Python 3.13), the rigged elf (`엘프_뼈대.blend`) and `/tmp/work/elf/{mesh.npz,fclass.npy}` for `../hyper_elf/canon.py`. It writes `elf_real.glb` and `real.js`, 60 frames a second.
- The page: `index.html`, `real.js`. Beside it go `model.js`, `fx.js`, `tex/`, and `unit/` with the pictures of the elf, `elf_moves.glb`, `moves.js`, `elf_real.glb` and `real.js`. None of these copies is in this public repository.
