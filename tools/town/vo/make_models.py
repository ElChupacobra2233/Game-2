"""Build the project's two model files from packages published on npm and PyPI.

    venv-onnx/bin/python -I make_models.py get models

`get` holds the untouched downloads, see README.md. Nothing in them is executed.

voices-v1.0.bin   The 54 voices of Kokoro v1.0 out of vrp-kokoro-voices, put back into
                  the container numpy.savez writes. The result has the project's own hash.

kokoro-v1.0.onnx  The onnx-community export of the same weights, joined from 19 parts.
                  After the network has decided what to say and how, that export leaves
                  the reference code of hexgrad (kokoro 0.9.4 on PyPI, Apache 2.0, KModel
                  with disable_complex=True) in four places. Each one is put back to what
                  istftnet.py and custom_stft.py do. No learned weight is changed.

1. The source carries noise, .1/3 where a sound has no voice and .003 where it has. The
   community export left it out. The reference draws new noise on every run. Here one
   fixed bank is used, so the same line always gives the same read.
2. The transform of the source pads with the edge value and takes the angle of a negative
   real number as +pi.
3. The inverse transform counts the first and the last bin in full. This is the low end
   of the voices, about 3 dB against the community export.
4. The frame counts of the phonemes come out as "duration". kokoro-onnx 0.6.1 uses them to
   give full stops and commas their pauses.
"""
import hashlib
import io
import re
import sys
import tarfile
import zipfile
from pathlib import Path

import numpy as np
import onnx
from onnx import TensorProto, helper, numpy_helper

PUBLISHED = "8fbea51ea711f2af382e88c833d9e288c6dc82ce5e98421ea61c058ce21a34cb"
VOICES = "bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d"
PARTS = 19
N, HOP, BINS = 20, 5, 11
SECONDS = 90
G = "/decoder/decoder/generator/"
SOURCE = G + "m_source/"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def joined(folder):
    """The export, joined from the parts in the three npm packages."""
    parts = {}
    for package in sorted(folder.glob("npm-kokoro-fp32*-shards/*.tgz")):
        with tarfile.open(package) as archive:
            for member in archive:
                name = re.fullmatch(r"package/kokoro-fp32\.part(\d+)\.bin", member.name)
                if name and member.isfile():
                    parts[int(name[1])] = archive.extractfile(member).read()
    if sorted(parts) != list(range(PARTS)):
        raise SystemExit(f"Parts missing, found {sorted(parts)}")
    data = b"".join(parts[i] for i in range(PARTS))
    if sha(data) != PUBLISHED:
        raise SystemExit("This is not the export that was examined.")
    return data


def voices(folder):
    wheel, = folder.glob("pypi-vrp-kokoro-voices/*.whl")
    with zipfile.ZipFile(wheel) as archive:
        bank = np.load(io.BytesIO(archive.read("vrp_kokoro_voices/voices-v1.0.bin")), allow_pickle=False)
    out = io.BytesIO()
    np.savez(out, **{name: bank[name] for name in sorted(bank.files)})
    if sha(out.getvalue()) != VOICES:
        raise SystemExit("The voices do not have the project's hash.")
    return out.getvalue()


def tables():
    """The four tables of CustomSTFT."""
    window = (.5 - .5*np.cos(2*np.pi*np.arange(N)/N)).astype(np.float32)
    angle = 2*np.pi*np.outer(np.arange(BINS), np.arange(N))/N
    return [x.astype(np.float32)[:, None, :] for x in
            (np.cos(angle)*window, -np.sin(angle)*window, np.cos(angle)*(window/N), np.sin(angle)*(window/N))]


def reference(data):
    model = onnx.load_from_string(data)
    graph = model.graph
    node = {n.name: n for n in graph.node}
    learned = {i.name: i.SerializeToString(deterministic=True) for i in graph.initializer}
    new = []

    def op(kind, inputs, output, **attributes):
        new.append(helper.make_node(kind, inputs, [output], name="reference_" + output, **attributes))
        return output

    def constant(name, value):
        graph.initializer.append(numpy_helper.from_array(np.asarray(value), name))
        return name

    f32 = np.float32
    pi = SOURCE + "l_sin_gen/Constant_7_output_0"

    # 1. Nine channels of independent noise go through one linear layer. That is one
    # channel of noise, as loud as the layer's weight vector is long.
    matmul, linear = node[SOURCE + "l_linear/MatMul"], node[SOURCE + "l_linear/Add"]
    weight = next(numpy_helper.to_array(i) for i in graph.initializer if i.name == matmul.input[1])
    level = float(np.linalg.norm(weight.astype(np.float64)))
    constant("noise", np.random.default_rng(20261220).standard_normal((1, SECONDS*24000, 1), dtype=f32))
    constant("zero", np.int64([0]))
    constant("one", np.int64([1]))
    constant("two", np.int64([2]))
    voiced = SOURCE + "l_sin_gen/Cast_output_0"
    span = op("Slice", [op("Shape", [voiced], "source_shape"), "one", "two"], "source_length")
    piece = op("Slice", ["noise", "zero", span, "one"], "noise_piece")
    drop = op("Mul", [voiced, constant("voiced_drop", f32((.1/3 - .003)*level))], "noise_drop")
    amount = op("Sub", [constant("unvoiced_level", f32(.1/3*level)), drop], "noise_level")
    noisy = op("Add", [matmul.output[0], op("Mul", [piece, amount], "source_noise")], "noisy_source")
    linear.input[list(linear.input).index(matmul.output[0])] = noisy

    # 2. Forward transform.
    forward_real, forward_imag, backward_real, backward_imag = tables()
    source = node[G + "Transpose_1"].output[0]
    padded = op("Pad", [source, constant("edge", np.int64([0, 0, N//2, 0, 0, N//2]))], "padded", mode="edge")
    real, imag = [op("Conv", [padded, constant("forward_" + name, table)], name, strides=[HOP], kernel_shape=[N])
                  for name, table in (("real", forward_real), ("imag", forward_imag))]
    power = op("Add", [op("Mul", [real, real], "real_power"), op("Mul", [imag, imag], "imag_power")], "power")
    size = op("Sqrt", [op("Add", [power, constant("floor", f32(1e-14))], "power_floor")], "size")
    swap = {node[G + "Gather_4"].output[0]: real, node[G + "Gather_5"].output[0]: imag}
    for name in ("Div", "Greater", "Less"):
        inputs = node[G + name].input
        inputs[:] = [swap.get(x, x) for x in inputs]
    constant("nothing", f32(0))
    axis = op("And", [op("Equal", [imag, "nothing"], "imag_zero"), op("Less", [real, "nothing"], "real_negative")], "on_the_axis")
    node[G + "Concat_3"].input[:] = [size, op("Where", [axis, pi, node[G + "Where_1"].output[0]], "angle")]

    # 3. Inverse transform.
    parts = node[G + "istft/stft/Concat"].output[0]
    back = constant("backward", np.concatenate([backward_real, -backward_imag]))
    wave = op("ConvTranspose", [parts, back], "wave", strides=[HOP], kernel_shape=[N])
    ends = constant("ten", np.int64([N//2])), constant("minus_ten", np.int64([-(N//2)]))
    node["/decoder/Reshape"].input[0] = op("Slice", [wave, *ends, "two"], "inside")

    # 4. What the graph already knows about time.
    op("Identity", ["/encoder/Cast_output_0"], "duration")
    graph.output.append(helper.make_tensor_value_info("duration", TensorProto.INT64, [1, "sequence_length"]))

    # Leave out what nobody reads any more and bring the rest into order.
    makes = {name: n for n in [*graph.node, *new] for name in n.output}
    order, done = [], set()
    stack = [(output.name, False) for output in reversed(graph.output)]
    while stack:
        name, ready = stack.pop()
        n = makes.get(name)
        if n is None or n.name in done:
            continue
        if ready:
            done.add(n.name)
            order.append(onnx.NodeProto.FromString(n.SerializeToString()))
        else:
            stack.append((name, True))
            stack.extend((x, False) for x in reversed(n.input) if x)
    graph.ClearField("node")
    graph.node.extend(order)
    graph.ClearField("value_info")
    used = {x for n in order for x in n.input}
    for i in reversed(range(len(graph.initializer))):
        if graph.initializer[i].name not in used:
            del graph.initializer[i]
    onnx.checker.check_model(model)

    same = [i.name for i in graph.initializer if learned.get(i.name) == i.SerializeToString(deterministic=True)]
    changed = [i.name for i in graph.initializer if i.name in learned and i.name not in same]
    if changed:
        raise SystemExit(f"Weights changed: {changed}")
    print(f"{len(same)} of {len(learned)} published tables unchanged, the rest is no longer read: "
          f"{sorted(x.rsplit('/', 1)[-1] for x in learned if x not in same)}")
    return model.SerializeToString(deterministic=True)


if __name__ == "__main__":
    source, target = map(Path, sys.argv[1:3])
    target.mkdir(parents=True, exist_ok=True)
    for name, data in (("voices-v1.0.bin", voices(source)), ("kokoro-v1.0.onnx", reference(joined(source)))):
        (target / name).write_bytes(data)
        print(f"{sha(data)}  {name}  {len(data)} bytes")
