"""The models, by folder of assets/. Each is a function that draws into a Kit (tools/blender/kit.py), once per detail level.

    @model("props", "bench", 3)          # assets/props/bench.glb, bench_2.glb, bench_3.glb
    def bench(k, n): ...                 # n = which variant, from 0
"""
ALL = []                                 # (folder, id, variant, function, options)


def model(folder, name, count=1, **options):
    def take(fn):
        if any(a[:3] == (folder, name, 0) for a in ALL):
            raise ValueError("two models called %s/%s" % (folder, name))
        for n in range(count):
            ALL.append((folder, name, n, fn, options))
        return fn
    return take


def file_of(name, n):
    return name if n == 0 else "%s_%d" % (name, n + 1)
