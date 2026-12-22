"""A plain look at a drape under the hall's own light, before it goes into the game."""
import mitsuba as mi
import numpy as np
mi.set_variant('llvm_ad_rgb')
from PIL import Image
CAMS = {'still': ((.022, 1.07, 3.62), (-.72, 1.12, 5.78), 34), 'front': ((.30, 1.30, 5.78), (-.78, 1.10, 5.78), 54),
        'close': ((-.10, 1.45, 5.50), (-.76, 1.42, 5.78), 46), 'door': ((-.05, 1.45, 6.95), (-.76, 1.12, 5.82), 48),
        'art': ((.022, 1.07, 3.62), (-.735, 1.125, 5.78), 28)}


def mesh(name, V, F, N=None):
    m = mi.Mesh(name, len(V), len(F), has_vertex_normals=N is not None)
    p = mi.traverse(m)
    p['vertex_positions'] = np.ravel(V).astype('f4')
    p['faces'] = np.ravel(F).astype('u4')
    if N is not None:
        p['vertex_normals'] = np.ravel(N).astype('f4')
    p.update()
    return m


def normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    o = np.zeros_like(V)
    for i in range(3):
        np.add.at(o, F[:, i], n)
    return o / np.maximum(np.linalg.norm(o, axis=1), 1e-12)[:, None]


def shot(parts, path, cams=('still', 'front', 'close'), h=900, spp=48, rough=.28, wall=True):
    import tempfile
    d = tempfile.mkdtemp()
    scene = {'type': 'scene', 'integrator': {'type': 'path', 'max_depth': 4}}
    for i, (V, F, col) in enumerate(parts):
        fn = f'{d}/{i}.ply'
        mesh(f'm{i}', V, F, normals(V, F)).write_ply(fn)
        scene[f'm{i}'] = {'type': 'ply', 'filename': fn,
                'bsdf': {'type': 'twosided', 'inner': {'type': 'roughplastic', 'distribution': 'ggx',
                'alpha': rough ** 2 * 1.6, 'int_ior': 1.5,
                'diffuse_reflectance': {'type': 'rgb', 'value': list(col)}}}}
    T = mi.ScalarTransform4f
    if wall:
        scene['wall'] = {'type': 'rectangle', 'to_world': T().translate([-.89, 1.4, 5.7]).rotate([0, 1, 0],
                90).scale([2.4, 1.5, 1]), 'bsdf': {'type': 'diffuse',
                'reflectance': {'type': 'rgb', 'value': [.11, .13, .10]}}}
        scene['rail'] = {'type': 'cube', 'to_world': T().translate([-.871, 1.663, 6.05]).scale([.019, .061, .815]),
                'bsdf': {'type': 'diffuse', 'reflectance': {'type': 'rgb', 'value': [.08, .03, .02]}}}
    if wall:
        scene['cap'] = {'type': 'cube', 'to_world': T().translate([-.87, .97, 5.9]).scale([.02, .03, 1.2]),
                'bsdf': {'type': 'diffuse', 'reflectance': {'type': 'rgb', 'value': [.08, .04, .025]}}}
    scene['key'] = {'type': 'rectangle', 'to_world': T().look_at(origin=[.6, 2.2, 3.2], target=[-.75, 1.4, 5.7],
            up=[0, 1, 0]).scale([.5, .35, 1]), 'emitter': {'type': 'area',
            'radiance': {'type': 'rgb', 'value': [9, 8, 6.5]}}}
    scene['win'] = {'type': 'rectangle', 'to_world': T().look_at(origin=[0, 1.6, 7.95], target=[-.6, 1.5, 5.7],
            up=[0, 1, 0]).scale([.4, .4, 1]), 'emitter': {'type': 'area',
            'radiance': {'type': 'rgb', 'value': [2.2, 3.6, 5.6]}}}
    scene['env'] = {'type': 'constant', 'radiance': {'type': 'rgb', 'value': [.30, .31, .33]}}
    sc = mi.load_dict(scene)
    ims = []
    for k in cams:
        o, t, fov = CAMS[k] if isinstance(k, str) else k
        cam = mi.load_dict({'type': 'perspective', 'fov': fov, 'fov_axis': 'y',
                'to_world': T().look_at(origin=list(o), target=list(t), up=[0, 1, 0]),
                'film': {'type': 'hdrfilm', 'width': int(h * .62), 'height': h, 'rfilter': {'type': 'gaussian'}},
                'sampler': {'type': 'independent'}})
        im = np.array(mi.render(sc, sensor=cam, spp=spp))
        im = np.clip(im * 1.0, 0, None)
        im = im / (1 + im * .35)
        im = np.clip(im, 0, 1) ** (1 / 2.2)
        ims.append((im * 255).astype('uint8'))
    Image.fromarray(np.concatenate(ims, 1)).save(path)
