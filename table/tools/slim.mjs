// Makes a model lighter for a phone: fewer triangles, the same shape, seams, bones and moves.
//   npm install @gltf-transform/core @gltf-transform/functions meshoptimizer     (in a folder outside the repository)
//   copy this file there, then:
//   node slim.mjs <in.glb> <out.glb> <part that stays> <largest error, part of the size> [node to leave out ...]
// Characters: 0.35 0.007. Lands (art/table.glb): 0.4 0.001 deck_jade deck_rust. Always look at the result from near:
// too large an error eats small painted things such as writing and dice.
import { statSync } from 'node:fs';
import { NodeIO } from '@gltf-transform/core';
import { prune, simplify, weld } from '@gltf-transform/functions';
import { MeshoptSimplifier } from 'meshoptimizer';

const [source, target, part, error, ...unused] = process.argv.slice(2);
await MeshoptSimplifier.ready;
const doc = await new NodeIO().read(source);
const triangles = () => doc.getRoot().listMeshes().flatMap((m) => m.listPrimitives()).reduce((n, p) => n + p.getIndices().getCount() / 3, 0);
const before = triangles();
for (const node of doc.getRoot().listNodes()) if (unused.includes(node.getName())) node.dispose();
if (unused.length) await doc.transform(prune({ keepLeaves: true, keepAttributes: true, keepExtras: true }));
await doc.transform(weld(), simplify({ simplifier: MeshoptSimplifier, ratio: Number(part), error: Number(error) }));
await new NodeIO().write(target, doc);
const size = (file) => (statSync(file).size / 1e6).toFixed(2);
console.log(`${source}: ${before} -> ${triangles()} triangles, ${size(source)} -> ${size(target)} MB`);
